# 0002: Apps in one Docker VM; infrastructure services in their own LXCs

**Date:** 2026-11-26 · **Status:** accepted, running

## Context

About 25 containerized apps, plus a handful of services the rest of the network depends on (DNS filtering, alerting, media transcoding).

## Decision

- **One Debian VM runs Docker** with a single compose file, managed through Dockge. Not Docker inside LXC: Proxmox's own guidance recommends a VM, and Docker in an unprivileged LXC depends on nesting and AppArmor behaviour that has broken across updates.
- **Services others depend on get their own small LXCs:** AdGuard Home (CT 104), Uptime Kuma + ntfy (CT 105), the family gateway (CT 106). They must keep working while the Docker VM is rebooted, rebuilt or broken, and each installs natively in a few hundred MB.
- **Jellyfin gets an LXC** (CT 101) so it can share the iGPU's render node for Quick Sync. Passing the iGPU to a VM would give it to that VM alone.

## Consequences

- The Docker VM is a single failure domain for about 25 apps; acceptable for media and tools. Things that must not share its fate are moving out: Vaultwarden to its own VM, and a second Tailscale subnet router (see the [roadmap](../roadmap.md)).
- Native LXC services aren't covered by Diun's image alerts, so they're on a monthly manual update routine.
