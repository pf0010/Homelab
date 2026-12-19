# 2026-12-11: With the homelab off, the house lost its internet

**Impact:** during the first planned full shutdown, the desktop had no working internet at all; other devices could browse, but every new page was slow.
**Status:** desktop fixed; network-wide fix in progress.

## What happened

I shut down every guest and the Proxmox host for maintenance. Then:

1. **The desktop couldn't reach anything.** Its Tailscale client accepted the homelab's subnet route (`192.168.1.0/24`) and the tailnet's DNS (`192.168.1.24`). With the subnet router (the Docker VM) off, LAN traffic and all DNS queries were sent into the tunnel toward a router that wasn't there.
2. **Everything else was slow.** DHCP handed out two DNS servers: AdGuard Home on CT 104 first, the router second. Clients tried `.24`, waited for it to time out, then asked the router, on every new lookup.

## Root causes

- A client **on the home LAN** accepting a subnet route **for the home LAN** sends local traffic through Tailscale. It looked fine while the subnet router was up, because the traffic came straight back.
- "Secondary DNS" isn't failover. Clients don't remember that the first server is down; each lookup pays the timeout.
- The real design flaw: DNS for the whole house depended on a server I want to be able to switch off.

## Fixes

- **Done:** the desktop, which never leaves home, runs `tailscale set --accept-routes=false --accept-dns=false`. It's still reachable over Tailscale from away; it only loses MagicDNS names.
- **In progress:** DHCP hands out only the router. AdGuard Home on CT 104 stays the place where blocklists and rewrites are managed, and `adguardhome-sync` copies them to the router's AdGuard Home. If the homelab is off, the router keeps its last copy and filtering continues.
- **In progress:** add a public resolver next to `.24` in the tailnet's DNS, so phones away from home keep working when the Docker VM is down.
- **Then:** a test with CT 104 and the Docker VM both stopped, checking browsing speed, ad blocking, and that the lab's names still resolve, on every kind of device.

## Lessons

- Test the off state on purpose. A shutdown is the cheapest way to find hidden dependencies.
- Anything that runs on the homelab is optional to the rest of the house: if it's not, move it (or a copy of it) to the router.
