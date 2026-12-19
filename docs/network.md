# Network and DNS

## Physical

Gigabit fiber → GL.iNet Flint 2 (OpenWrt-based) → the server and my desktop on wired ports; everything else on Wi-Fi. LAN `192.168.1.0/24`, router at `.1`, DHCP pool `.100–.249`, homelab guests on fixed addresses `.10–.30`.

Router hardening: strong admin password, current firmware, no port forwards, UPnP off, vendor cloud management off, settings exported to a backup.

## Names and certificates

| Piece | Where | Job |
| --- | --- | --- |
| Domain | Cloudflare Registrar | Only used for the ACME DNS-01 challenge. No public DNS records point at the house. |
| Caddy (main) | Docker VM, `.20:443` | One wildcard certificate for `*.<domain>`; reverse-proxies about 20 admin UIs by name |
| Caddy (family gateway) | CT 106, `.27:443` | Its own wildcard certificate; serves only the shared apps |
| AdGuard Home | CT 104, `.24` | DNS rewrites: `*.<domain>` → `.20`, plus exact names for the shared apps → `.27` (exact names win over the wildcard) |
| AdGuard Home on the router | `.1` | Same blocklists and rewrites; the fallback when CT 104 is down |

Only the wildcard appears in certificate-transparency logs, not each app's name. Each Caddy checks the challenge record with `resolvers 1.1.1.1`, because AdGuard's wildcard rewrite would otherwise answer for the TXT lookup.

The Cloudflare token is a user token limited to one zone with Zone Read and DNS Edit only. Both Caddys use it; on the gateway it sits in a root/caddy-only env file loaded by a systemd drop-in.

## Remote access: Tailscale

- The Docker VM is a **subnet router** for `192.168.1.0/24` (route approved, key expiry off). It runs with `--accept-dns=false`, so the VM and its containers use the LAN's DNS rather than the tailnet's.
- Tailnet DNS points at AdGuard Home (`.24`) with Override on, so the lab's names work from anywhere, and phones get ad filtering away from home.
- [Access rules](../tailscale/policy.example.hujson) use grants: the owner reaches every tailnet device and the whole subnet; `group:family` reaches only `.27` on TCP 443/80 and `.24` on port 53.
- Family are **invited users**, not shared devices, because a shared device doesn't carry subnet routes.

## Guests on Wi-Fi

The router's guest network is its own firewall zone with no LAN access. One traffic rule allows `guest → 192.168.1.27` on TCP 80/443, and the router's own DNS answers the seven shared names with `.27`. Guests get internet plus the shared apps, and nothing else.

## Known weak spot: the house depended on the server for DNS

A full shutdown showed that with the homelab off, devices either lost DNS or waited for `.24` to time out on every lookup. See [the incident](incidents/2026-12-11-house-dns-depended-on-homelab.md). The fix in progress makes the router the only DNS server handed out by DHCP, with CT 104 as the place blocklists and rewrites are managed and `adguardhome-sync` copying them to the router.
