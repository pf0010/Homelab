# Architecture

One physical server runs Proxmox VE. Storage, apps and network services are split into guests so each can be rebuilt, backed up or restarted on its own.

## Guests

| ID | Name | Type | Address | vCPU / RAM | Disk | Notes |
| --- | --- | --- | --- | --- | --- | --- |
| — | Proxmox host | host | .10 | — | NVMe (ext4/LVM) | No ZFS on the host: TrueNAS owns the pools |
| 102 | TrueNAS | VM (q35, OVMF) | .22 | 2 / 8 GB, no ballooning | 32 GB boot + passed-through SATA controller | Starts first, 120 s before the rest |
| 100 | Docker | VM (q35, OVMF), Debian 13 | .20 | 4 / 16 GB | 40 GB | Compose stack, Caddy, Tailscale subnet router |
| 101 | Jellyfin | unprivileged LXC | .21 | 2 / 2 GB | 16 GB | `/dev/dri/renderD128` passed in for Quick Sync |
| 104 | AdGuard Home | unprivileged LXC | .24 | 1 / 256 MB | 4 GB | Starts first with TrueNAS |
| 105 | Monitor | unprivileged LXC, Debian 13 | .25 | 1 / 512 MB | 8 GB | Uptime Kuma (PM2) + ntfy |
| 106 | Family gateway | unprivileged LXC, Debian 13 | .27 | 1 / 256 MB | 4 GB | Caddy only |

Fixed addresses sit below the router's DHCP pool (.100–.249).

## Why this split

- **Docker in a VM, not in LXC.** Proxmox staff recommend it; Docker inside an unprivileged LXC needs nesting and has broken across kernel and AppArmor updates. A VM is one backup unit with its own kernel. ([ADR 0002](decisions/0002-docker-vm-and-lxcs.md))
- **DNS and alerting in their own LXCs.** They have to keep working while the Docker VM is down or being rebuilt, and both install natively with no Docker.
- **Jellyfin in an LXC.** An LXC can share the iGPU's render node with the host, so transcoding gets Quick Sync without giving the whole GPU to one VM.
- **TrueNAS in a VM.** The whole onboard SATA controller is passed through, so TrueNAS manages real disks (ZFS, SMART, scrubs) while Proxmox stays the hypervisor. ([ADR 0001](decisions/0001-truenas-in-a-vm.md))

## Data flow

```mermaid
flowchart LR
    subgraph truenas["TrueNAS · tank"]
        data["tank/data<br/>media, books, games"]
        imp["tank/important<br/>copies=2"]
        admin["tank/admin<br/>scripts"]
    end
    docker["Docker VM<br/>/data (NFS)"] <--> data
    jelly["Jellyfin CT<br/>/media (read-only)"] --> data
    pve["Proxmox host"] -- "read-only NFS (planned rsync)" --> imp
    pve -- "vzdump nightly" --> usb[("usb-backup")]
    truenas -- "snapshot replication" --> repl[("repl pool<br/>cold drive")]
```

- One dataset (`tank/data`) holds the media, ebook and game libraries, shared over one NFS export. Apps that only read (Navidrome, Jellyfin) mount their folders read-only.
- Every app runs as UID/GID 1000, which owns `tank/data`. Media is world-readable so the unprivileged Jellyfin container can read it.
- App settings and databases live on each guest's local disk (`/opt/appdata`), never on NFS, and are covered by the nightly guest backups.
- Jellyfin's media is mounted as Proxmox **storage** (`pvesm add nfs`) rather than an `fstab` entry, so the host retries until TrueNAS is up after a reboot, then bind-mounted read-only into the container.

## Start order after a power cut

1. TrueNAS (VM 102) and AdGuard Home (CT 104), then a 120-second delay.
2. Everything else. The Docker VM mounts `/data` with `_netdev,nofail,hard`, so it boots even if the share is late, and NFS operations wait instead of failing.
