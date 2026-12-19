# Docker VM stack

Everything that runs in Docker on the Docker VM (VM 100, `192.168.1.20`, Debian 13), as one compose file managed with [Dockge](https://github.com/louislam/dockge). Jellyfin, AdGuard Home, Uptime Kuma and ntfy run in their own Proxmox containers instead (see [the architecture](../docs/architecture.md)).

## Files

| File | What it is |
| --- | --- |
| `compose.yaml` | The apps: ebooks, audiobooks, music, Vaultwarden, RomM + MariaDB, Mealie, Homepage, UpSnap, Diun, and Caddy for HTTPS names |
| `.env.example` | Settings and secrets for the stack (copy to `.env`) |
| `caddy/Caddyfile` | Which name goes to which app (copied to `/opt/appdata/caddy/conf/`) |
| `homepage.env.example` | API keys for Homepage's widgets; only the Homepage container reads it |
| `homepage/` | Starter Homepage config: every service, grouped, with widgets |
| `prepare-folders.sh` | Creates the app folders on the VM, the media folders on TrueNAS, and copies the stack into place |

## Layout on the VM

| Path | Holds | Backed up by |
| --- | --- | --- |
| `/opt/stacks/homelab/` | `compose.yaml`, `.env`, `homepage.env` | Nightly Proxmox backup of VM 100 |
| `/opt/appdata/<app>/` | Each app's settings and SQLite/MariaDB databases, on the VM's local disk | Nightly Proxmox backup of VM 100 |
| `/data/` | TrueNAS `tank/data` over NFS (`_netdev,nofail,hard` in `/etc/fstab`) | ZFS snapshots, replication to `repl` |

Databases stay on local disk on purpose: SQLite and MariaDB over NFS risk corruption from unreliable file locking. Media libraries are on TrueNAS, read over one NFS mount (`/data`); Navidrome mounts its folder read-only.

## Setup order

1. Install Docker and Tailscale on the VM. Tailscale runs as a subnet router: `sudo tailscale set --advertise-routes=192.168.1.0/24 --accept-dns=false`, then approve the route in the admin console. `--accept-dns=false` keeps the VM (and every container created on it) on the LAN's DNS rather than the tailnet's.
2. Mount TrueNAS's `tank/data` share at `/data` in `/etc/fstab`:
   `192.168.1.22:/mnt/tank/data  /data  nfs  _netdev,nofail,hard  0 0`
3. `sudo bash prepare-folders.sh`
4. Fill in `/opt/stacks/homelab/.env`. Make the RomM secrets with `openssl rand -hex 32`.
5. Install Dockge (its own compose file, stacks folder `/opt/stacks`) and start the `homelab` stack.
6. Domain and HTTPS names (below), then each app's login (below), then copy API keys into `homepage.env` and recreate Homepage.

**Start services by name** (`docker compose up -d <service>`) rather than a bare `docker compose up -d`, and never before `/data` is mounted: with `nofail`, a container that starts early writes quietly into an empty `/data` on the VM's own disk.

## Logins

Anyone on the home LAN can reach every app's port, and Tailscale's rules only cover traffic that comes through Tailscale. So every app keeps its own login, and the two without one are only reachable through Caddy with a password.

| App | How its login is set up |
| --- | --- |
| Calibre-Web Automated, Mealie | Ship with default admin credentials: change them at once. |
| Audiobookshelf, Navidrome, RomM, UpSnap, Dockge | First visitor creates the admin, so open each right after it starts. |
| Vaultwarden | Port published to `127.0.0.1` only, so it's never served over plain HTTP on the LAN. No `ADMIN_TOKEN`, so no admin page. Sign-ups off after the first account; two-step login on. |
| Homepage | **None of its own.** Port published to `127.0.0.1` only; Caddy's `basic_auth` guards `homepage.<LAB_DOMAIN>`. |
| dockerproxy, Diun | No web page and no published port. |

## Domain and HTTPS names

Every web UI gets a name like `https://vault.home.example.com` with a real Let's Encrypt certificate, at home and over Tailscale, with nothing open to the internet.

1. Use a domain whose DNS is on Cloudflare. Create a **user** API token (My Profile → API Tokens) with Zone → Zone → Read and Zone → DNS → Edit, limited to that one zone. Add no DNS records for the lab.
2. In `.env`: `LAB_DOMAIN` and `CF_API_TOKEN`.
3. AdGuard Home → Filters → DNS rewrites: `*.home.example.com` → `192.168.1.20`. The tailnet's DNS is AdGuard Home too, so the names work away from home.
4. `docker compose up -d caddy`; `docker logs caddy` shows the wildcard certificate arriving.

The Caddyfile sets `resolvers 1.1.1.1` for the DNS challenge, because AdGuard Home's wildcard rewrite would otherwise answer the lookup for the challenge's TXT record.

Names served here: `vault` · `homepage` · `upsnap` · `dockge` · `pve` · `truenas` · `adguard` · `uptime` · `ntfy` · `router`. The apps shared with family and guests are served by the [family gateway](../family-gateway/) instead.

## Docker gotchas worth knowing

- **Recreate, don't restart, after changing `.env`.** `docker compose restart` keeps the old environment; `docker compose up -d <service>` recreates the container with the new one.
- **`.env` only fills `${...}` placeholders.** A variable that's in `.env` but not referenced in `compose.yaml` never reaches the container. Check with `docker compose config <service>`.
- **Containers keep the DNS they were created with.** After changing the VM's resolvers, recreate containers. See [the incident](../docs/incidents/2026-12-10-stale-container-dns.md).
