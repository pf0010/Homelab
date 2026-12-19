# 0004: A separate gateway for the apps shared with family and guests

**Date:** 2026-12-04 · **Status:** accepted, running

## Context

Family should reach a handful of apps (Jellyfin, books, audiobooks, music, games, recipes) over Tailscale, and visitors the same from the guest Wi-Fi. They must not reach admin tools, the hypervisor or the NAS.

## The problem

Tailscale's access rules filter by **address and port**. The main Caddy serves every app on one address and port (`192.168.1.20:443`). And traffic arriving through the subnet router reaches Caddy with the router's own LAN address as its source, so Caddy can't tell family from the owner either. Allowing family to `.20:443` would allow everything behind it.

## Options considered

1. **Filter by client address in the main Caddy.** Needs source NAT turned off on the subnet router plus a return route on the home router, and breaks whenever family add a device. Rejected.
2. **Put the reverse proxy inside the Jellyfin container.** Mixes roles; grows awkward as more apps are shared. Rejected.
3. **A second Caddy on its own address with only the shared names.** Then the access rule is simply "family → `.27:443`".

## Decision

Option 3: CT 106 (`.27`), an unprivileged Debian LXC running only Caddy. Family's Tailscale grant is `.27` on TCP 443/80 plus AdGuard Home on port 53. The guest Wi-Fi gets one firewall rule to the same address. AdGuard Home and the router both answer the shared names with `.27`; exact rewrites win over the `*.<domain>` → `.20` wildcard. Anything else sent to the gateway is refused with `abort`.

## Consequences

- Sharing another app = one Caddyfile block, one DNS rewrite on each resolver, one name removed from the main Caddy. The Tailscale rules and the firewall rule don't change.
- Family and guests get the same set of apps; different sets would need another gateway.
- Each shared app still needs its own per-person accounts without admin, upload or delete rights; the gateway limits *which* apps, not what people can do in them.
- Tailscale's rules don't cover the home LAN itself, which is why visitors go on the guest Wi-Fi.
