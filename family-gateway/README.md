# Family gateway (CT 106)

A second, small Caddy on its own address (`192.168.1.27`) that serves only the apps shared with family and guests, plus a start page that links to them. Family reach it over Tailscale; visitors reach it from the guest Wi-Fi. Nothing else on the network is open to either. Why it exists: [ADR 0004](../docs/decisions/0004-family-gateway.md).

| Name | App |
| --- | --- |
| `start` | Static start page (`start/index.html`), with a guest Wi-Fi QR code |
| `jellyfin` | Movies and TV (CT 101) |
| `books` | Calibre-Web Automated |
| `audiobooks` | Audiobookshelf |
| `navidrome` | Music |
| `romm` | Retro games (Viewer role for guests) |
| `recipes` | Mealie |

Every other name is refused (`abort`). Admin tools (Proxmox, TrueNAS, Dockge, Homepage) never go here.

## Install

1. Unprivileged Debian 13 LXC: 1 core, 256 MB RAM, 4 GB disk, fixed IP `192.168.1.27/24`, start at boot.
2. Copy this folder in (`pct push`) and, as root: `bash install.sh home.example.com`. It installs Caddy from Caddy's Debian repository, adds the Cloudflare DNS module, holds the package (so `apt` can't replace it with a build that lacks the module), and asks for the Cloudflare token without echoing it. The token goes in `/etc/caddy/caddy.env` (`root:caddy`, mode 0640), loaded by a systemd drop-in.
3. `bash make-wifi-qr.sh` writes the guest Wi-Fi QR code the start page shows.
4. DNS: exact rewrites for the seven names → `192.168.1.27` in AdGuard Home (they win over the `*.<domain>` → `.20` wildcard), and the same seven under LuCI → DHCP and DNS → Hostnames on the router, for the guest Wi-Fi.
5. Tailscale: [`policy.example.hujson`](../tailscale/policy.example.hujson), pasted in **before** the first invite.

## Guest Wi-Fi (GL.iNet Flint 2)

The guest network is its own firewall zone with no LAN access. One traffic rule opens the gateway and nothing else: source zone `guest`, destination zone `lan`, destination `192.168.1.27`, TCP 80 and 443, accept.

Test from a phone on the guest Wi-Fi: `https://jellyfin.<domain>` opens; `http://192.168.1.21:8096` and `https://truenas.<domain>` don't.

## Upkeep

- `caddy upgrade && systemctl restart caddy` now and then (the package is held, so `apt` won't do it). `unattended-upgrades` covers the rest of the container.
- Uptime Kuma watches `https://start.<domain>` with certificate-expiry alerts, since this Caddy has its own certificate.

## Limits

- Tailscale's rules only apply to traffic through Tailscale. Anyone on the home Wi-Fi can reach every app's port directly, protected by each app's login. That's why visitors go on the guest Wi-Fi.
- Guests and family get the same set of apps. Different sets would need a second gateway.
