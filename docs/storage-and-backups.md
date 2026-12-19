# Storage and backups

## Pools and datasets (TrueNAS)

| Pool / dataset | Disk | Settings | Holds |
| --- | --- | --- | --- |
| `tank` | WD Ultrastar HC520 12 TB, internal SATA (single disk) | Daily recursive snapshots at 1:00, kept 2 weeks; monthly scrub | — |
| `tank/data` | | recordsize 1M, atime off, owner UID 1000 | Media, ebook library, game library |
| `tank/important` | | `copies=2` | Documents, exports, configs: anything irreplaceable |
| `tank/admin` | | root-owned | Scripts run by TrueNAS cron jobs |
| `repl` | Toshiba MG07 14 TB in a USB dock | Built; automation pending | Replicated copy of all of `tank` |

`tank` is a single disk on purpose: the case has one usable 3.5" position. That gives up self-repair and uptime when the disk dies, not data, as long as the copies below exist. ZFS still detects corruption on scrubs, and `copies=2` lets it repair `tank/important` by itself. ([ADR 0005](decisions/0005-single-drive-plus-cold-replica.md))

Before any refurbished drive went into service: baseline SMART (reallocated, pending, offline-uncorrectable and CRC counts all zero), then a full long self-test. The HC520 passed at about 48,500 power-on hours, the MG07 at about 55,700.

## Layers of protection

| Layer | Covers | Status |
| --- | --- | --- |
| ZFS snapshots | Accidental deletes and app bugs on `tank` | Running |
| Nightly Proxmox backups (`vzdump`, snapshot mode, zstd) to a USB disk on the host | Every guest's disk, so app settings and databases; retention 7 daily, 4 weekly, 2 monthly | Running |
| Replication of `tank` to `repl` on a drive that's powered off between runs | Loss of the main disk; ransomware or a bad app between runs (a drive that's off can't be reached) | Pool built; nightly script and smart plug pending |
| Nightly rsync of `tank/important` to the USB backup disk | A second local copy of irreplaceable files, readable without TrueNAS | Planned |
| Backblaze B2 Cloud Sync of `tank/important` | Fire, theft, the whole box | Planned |

Backups live on the Proxmox host, not TrueNAS, so they stay usable when the TrueNAS VM is down. The USB backup disk is mounted by UUID with `nofail`, and the Proxmox storage is marked `is_mountpoint`, so a missing disk fails the job (and alerts) instead of filling the NVMe.

## The cold replication drive (planned automation)

A TrueNAS cron job at about 2:00 will:

1. Switch a Shelly smart plug on through its local API (no cloud), powering the USB dock.
2. Wait for the drive to appear by serial number.
3. Import `repl` through the TrueNAS middleware API (`midclt`), not `zpool import`, so TrueNAS stays in sync.
4. Run the replication task and wait for it.
5. Export `repl`.
6. Switch the plug off **only if** `repl` is no longer imported; otherwise leave it on and alert.
7. Report to ntfy, plus an Uptime Kuma push monitor that alerts after two days without a success.

The plug's power-on default is Off, so a power cut can't wake the drive. Encrypted datasets replicate raw, so they stay encrypted on the copy. Both USB docks report the same bridge serial and USB ID, so the replication dock is passed to TrueNAS by **USB port**, never by device ID.

## Restore drills

- [ ] Restore a Proxmox backup to a new guest ID.
- [ ] Restore one dataset from `repl`.
- [ ] Rebuild a single-disk pool into a mirror in a test VM.
