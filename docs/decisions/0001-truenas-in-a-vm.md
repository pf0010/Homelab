# 0001: TrueNAS in a VM with the SATA controller passed through

**Date:** 2026-11-26 · **Status:** accepted, running

## Context

One box has to be both a hypervisor (to learn Proxmox and run test VMs) and a NAS (ZFS, SMB/NFS shares, snapshots, replication, drive-health alerts).

## Options

1. **Proxmox runs ZFS itself**, with a small file-sharing container. Simple, fewest layers, but shares, snapshot schedules, replication and alerting are all hand-built on the CLI.
2. **TrueNAS in a VM, given virtual disks.** Easy, but ZFS then sits on top of virtual disks: no real SMART data, and two layers of caching.
3. **TrueNAS in a VM with the whole onboard SATA controller passed through (PCIe/VFIO).** TrueNAS sees real disks and does all storage work; Proxmox stays the hypervisor.

## Decision

Option 3, if the SATA controller is alone in its IOMMU group; otherwise fall back to option 1.

## How it went

- The IOMMU check passed: the Intel Cannon Lake PCH SATA controller (`00:17.0`) was isolated. Added to VM 102 as a raw PCI-Express device; it worked first time.
- The optical drive went with the controller (it's on the same controller); harmless.
- The Proxmox host is installed on the NVMe with ext4/LVM, so the host runs no ZFS of its own and never competes with TrueNAS for the disks.
- The installer was blocked by Secure Boot: Proxmox's OVMF EFI disk pre-enrolls Microsoft keys by default. Fixed by recreating the EFI disk with "Pre-Enroll keys" unticked.

## Consequences

- Every SATA disk belongs to TrueNAS. Anything the **host** must own (the backup disk) has to be USB.
- A VM with a passed-through device can't use memory ballooning: its 8 GB is pinned.
- Storage is down whenever VM 102 is. TrueNAS starts first, with a 120 s delay before the guests that mount its shares.
