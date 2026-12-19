# 0005: One main drive plus a cold replication drive, instead of a mirror

**Date:** 2026-11-30 (replication added 2026-12-02) · **Status:** accepted; pool built, automation in progress

## Context

The original plan was a two-disk ZFS mirror. The refurbished tower turned out to have one usable 3.5" position (its 3.5" carrier had been removed before resale), so the main drive went in the 5.25" bay with an adapter and there was no room for a second internal disk.

## Options

1. **Mirror with a USB member.** USB dropouts cause errors and constant resilvers. Rejected.
2. **Single disk, only irreplaceable files backed up.** Cheap, but losing the disk means rebuilding the whole media library by hand.
3. **Single disk plus a larger second disk in a USB dock that's powered off except for a nightly replication run.**

## Decision

Option 3. The replica (14 TB) is larger than the main disk (12 TB), so it always holds a full copy. The two drives are different makes, so they're unlikely to fail together.

Why a cold replica beats an always-on mirror here:

- A mirror copies deletions and ransomware instantly; replicated snapshots keep history (2 weeks on `tank`, about 2 months on `repl`).
- A powered-off drive can't be reached by a bad app, an intruder or a power surge between runs, and doesn't wear or use power.
- No reliance on USB being stable 24/7, only for one run a night.

## Consequences

- If the main disk dies, storage is offline until a new disk is in and restored from `repl` (most of a day over USB). Acceptable for a home server.
- No self-healing on `tank`: scrubs detect corruption, and affected files are restored from the replica or snapshots. `copies=2` on the small `tank/important` dataset lets ZFS repair those by itself.
- The automation has to be careful: import and export through TrueNAS's API, and cut power only after confirming the pool is exported. The plug defaults to Off after a power cut.
- A mirror can still be added later by attaching a second disk to `tank` (a replacement 3.5" carrier, an eSATA bracket, or an HBA).
