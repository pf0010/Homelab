# 2026-12-10: An app's container kept DNS settings the VM no longer used

**Impact:** one of the web apps returned HTTP 500 on every page that needed data from the internet, for about a day. Its connections to other services on the LAN kept working, which hid the cause.
**Status:** fixed.

## Symptoms

The app's log showed every outside lookup failing with `getaddrinfo EAI_AGAIN`: its update check, a file it downloads every few minutes, and remote images. Lookups of other containers by name, and connections by IP, worked.

## Root cause

- On 2026-12-09 the Docker VM's Tailscale was set to `--accept-dns=false`, so the VM itself stopped using Tailscale's resolver (`100.100.100.100`) and went back to the LAN's (AdGuard Home, then the router).
- Docker builds each container's DNS configuration when the container is **created**, from the host's resolvers at that moment. This container had been created earlier, so its embedded DNS still forwarded to `100.100.100.100`, which the VM no longer routed.
- Names of other containers kept working because Docker's embedded DNS answers those itself; only outside names were forwarded upstream.

## Fix

```sh
docker compose up -d --force-recreate <app>
docker exec <app> cat /etc/resolv.conf | grep ExtServers   # now the LAN's resolvers
docker exec <app> nslookup example.com
```

To find other containers still carrying the old resolver:

```sh
for c in $(docker ps --format '{{.Names}}'); do
  echo "$c: $(docker exec "$c" cat /etc/resolv.conf 2>/dev/null | grep ExtServers)"
done
```

## Lessons

- After changing a Docker host's DNS, recreate its containers, one at a time at a quiet moment. A `restart` isn't enough.
- "Some lookups work, some don't" inside a container usually means internal names (answered by Docker) versus external names (forwarded upstream).
