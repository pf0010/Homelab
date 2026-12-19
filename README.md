# Homelab

[![validate](../../actions/workflows/validate.yml/badge.svg)](../../actions/workflows/validate.yml)

A single-box home server built from a refurbished Dell OptiPlex: Proxmox VE hosting TrueNAS (with the SATA controller passed through), a Docker VM for the apps, and small LXCs for DNS, monitoring and a family-facing reverse proxy. It serves media, books, music, games, recipes and passwords to my household, family and guests. **Nothing is open to the internet:** remote access goes through Tailscale, and every web UI gets a real HTTPS name through a private wildcard certificate.

This repo holds the configuration that runs it, plus the [design decisions](docs/decisions/) and [incident write-ups](docs/incidents/) from building it.

## Architecture

```mermaid
flowchart TB
    internet(("Internet<br/>gigabit fiber"))
    ts["Tailscale<br/>(owner + invited family)"]
    cf["Cloudflare DNS<br/>(ACME DNS-01 only)"]

    subgraph lan["Home LAN (one flat subnet)"]
        router["GL.iNet Flint 2<br/>DHCP, guest Wi-Fi, fallback AdGuard"]
        guest["Guest Wi-Fi<br/>(isolated zone)"]

        subgraph pve["Proxmox VE host · i7-8700, 48 GB"]
            truenas["VM 102 TrueNAS<br/>SATA controller passthrough<br/>pools: tank (12 TB), repl (14 TB, USB)"]
            docker["VM 100 Docker<br/>app containers · Caddy · Tailscale subnet router"]
            jelly["CT 101 Jellyfin<br/>iGPU Quick Sync"]
            adguard["CT 104 AdGuard Home<br/>DNS filter + *.domain rewrites"]
            monitor["CT 105 Uptime Kuma + ntfy"]
            gw["CT 106 Family gateway<br/>Caddy, 7 shared names only"]
            usb[("usb-backup 2 TB<br/>nightly vzdump")]
        end
    end

    internet --- router
    router --- pve
    guest -- "TCP 80/443 to the gateway only" --> gw
    ts -- "owner: whole subnet" --> docker
    ts -- "family: gateway + DNS only" --> gw
    docker -- "NFS /data" --> truenas
    jelly -- "NFS, read-only" --> truenas
    gw --> jelly
    gw --> docker
    docker -. "wildcard cert" .-> cf
    gw -. "wildcard cert" .-> cf
    truenas -- "alerts" --> monitor
    docker -- "alerts" --> monitor
```

More detail: [architecture](docs/architecture.md) · [network and DNS](docs/network.md) · [storage and backups](docs/storage-and-backups.md) · [monitoring](docs/monitoring.md) · [Wake-on-LAN](docs/wake-on-lan.md)

## Network layout

| Zone | What's in it | Can reach |
| --- | --- | --- |
| **Home LAN** (one /24) | Router, the Proxmox host and every guest on fixed addresses below the DHCP pool, household devices | Everything on the LAN; each app still has its own login |
| **Guest Wi-Fi** (its own firewall zone) | Visitors' phones and laptops | The internet, plus the family gateway on TCP 80/443 (one firewall rule). Nothing else on the LAN |
| **Tailscale: owner** | My devices, away from home | The whole LAN, through the Docker VM acting as subnet router |
| **Tailscale: family** (invited users) | Family members' devices | The family gateway on TCP 80/443 and AdGuard Home for DNS. Nothing else |
| **Internet, inbound** | | Nothing: no port forwards, UPnP off, no public DNS records for the house |

Traffic to the web UIs goes through one of two Caddy reverse proxies, each with its own wildcard certificate:

- **Main Caddy** (Docker VM) serves the admin and personal tools: Proxmox, TrueNAS, AdGuard Home, Uptime Kuma, ntfy, Vaultwarden, Homepage, Dockge, UpSnap and the router. Only the owner can reach it.
- **Family gateway** (CT 106) serves only the shared apps: Jellyfin, books, audiobooks, music, retro games, recipes and a start page. It has its own address, so one Tailscale grant and one firewall rule can open it without opening anything else ([ADR 0004](docs/decisions/0004-family-gateway.md)).

AdGuard Home answers `*.<domain>` with the main Caddy and the shared names with the gateway, so the same names work at home, on the guest Wi-Fi and over Tailscale. Exact addresses live in the config files ([compose stack](docker-vm/), [Caddyfiles](docker-vm/caddy/Caddyfile), [Tailscale policy](tailscale/policy.example.hujson)).

## Hardware

| Part | What | Notes |
| --- | --- | --- |
| Server | Dell OptiPlex 7060 MT, i7-8700 (6C/12T), 48 GB DDR4-2666, 256 GB NVMe | Refurbished. Intel UHD 630 handles video transcoding |
| Main storage | WD Ultrastar HC520 12 TB, internal (5.25" bay with adapter) | Refurbished, long SMART test passed before use |
| Replication | Toshiba MG07 14 TB in a USB dock | Holds a full copy of the main pool; meant to be powered off between nightly runs |
| Backups | 2 TB HDD in a USB dock, on the Proxmox host | Nightly guest backups |
| Router | GL.iNet Flint 2 (OpenWrt) | Guest Wi-Fi zone, DHCP, fallback DNS filter |

## What runs where

| Guest | Runs |
| --- | --- |
| **Proxmox host** | Hypervisor; nightly `vzdump` of every guest to `usb-backup` |
| **VM 102 TrueNAS** | ZFS pool `tank` (datasets for media, important files and admin scripts), pool `repl`, NFS and SMB shares, snapshots, scrubs, SMART tests |
| **VM 100 Docker** | [The compose stack](docker-vm/): Calibre-Web Automated, Audiobookshelf, Navidrome, RomM + MariaDB, Mealie, Vaultwarden, Homepage, UpSnap, Diun, a read-only Docker socket proxy, Caddy; Tailscale subnet router |
| **CT 101 Jellyfin** | Media server with Intel Quick Sync (iGPU passed into an unprivileged LXC) |
| **CT 104 AdGuard Home** | Network-wide DNS filtering; split-horizon names for the lab |
| **CT 105 Monitor** | Uptime Kuma checks and ntfy push alerts to my phone |
| **CT 106 Family gateway** | [Second Caddy](family-gateway/) serving only the apps shared with family and guests |

## Highlights

- **No open ports.** Caddy gets a wildcard certificate through a Cloudflare DNS-01 challenge; AdGuard Home answers the names on the LAN and over Tailscale; the router has no port forwards and UPnP is off. ([ADR 0003](docs/decisions/0003-no-open-ports.md))
- **Least-privilege sharing.** Tailscale's access rules work on addresses and ports, so a separate gateway on its own address carries only the shared apps. Family get that one address plus DNS; guests on the Wi-Fi get the same through one firewall rule. ([ADR 0004](docs/decisions/0004-family-gateway.md))
- **Storage virtualized properly.** TrueNAS owns its disks through PCIe passthrough of the onboard SATA controller (checked to be alone in its IOMMU group first), so ZFS sees real drives and SMART data. ([ADR 0001](docs/decisions/0001-truenas-in-a-vm.md))
- **Docker socket never exposed directly.** Homepage and Diun read container and image data through a read-only socket proxy; no container mounts the socket itself. ([ADR 0006](docs/decisions/0006-docker-socket-proxies.md))
- **Alerts reach a phone.** TrueNAS, Proxmox, Uptime Kuma and Diun all post to a self-hosted ntfy with a write-only token, including TrueNAS through a percent-encoded Slack-webhook template, since it has no ntfy integration. ([monitoring](docs/monitoring.md))
- **A remote-shutdown key that can't do anything else.** The desktop is woken by magic packet and shut down over SSH with a key locked to one command (`command=` plus `restrict` in `authorized_keys`, and a one-line sudoers rule). ([Wake-on-LAN](docs/wake-on-lan.md))

## Status

**Running:** everything in "What runs where", the guest Wi-Fi isolation, nightly guest backups, ZFS snapshots and SMART schedules, ntfy alerting, Wake-on-LAN for my desktop.

**In progress / planned** ([roadmap](docs/roadmap.md)): scripted nightly replication to the cold drive (pool built, smart-plug automation not yet), Backblaze B2 off-site copies of irreplaceable files, router-first DNS so the house never depends on the server, Vaultwarden in its own VM, a backup Tailscale subnet router, Forgejo, Immich, Prometheus + Grafana, and Ansible for the LXCs.

## Repo layout

```
docker-vm/          compose stack for VM 100, Caddyfile, Homepage config
family-gateway/     Caddyfile, installer and start page for CT 106
tailscale/          access-policy template
docs/
  decisions/        why things are the way they are (ADRs)
  incidents/        what broke, why, and what changed
.github/workflows/  CI: compose, Caddyfile, shell, YAML, policy and secret checks
```

Secrets live only in `.env` files on the hosts; the repo has `*.example` templates. CI runs [gitleaks](https://github.com/gitleaks/gitleaks) on every push.

## License

[MIT](LICENSE)
