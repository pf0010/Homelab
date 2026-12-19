# 0003: No open ports; private HTTPS names through DNS-01

**Date:** 2026-12-04 · **Status:** accepted, running

## Context

I want real HTTPS names (`https://vault.<domain>`) at home and away, mostly because Vaultwarden's clients require HTTPS and browser warnings train bad habits. Nothing should be reachable from the internet.

## Options

1. **Tailscale's own HTTPS names** (`*.ts.net`). Free and simple, but one name per machine, not per app, and tailnet-only.
2. **Port-forward 443 to a reverse proxy.** Every app's login page becomes an internet attack surface.
3. **Own domain, wildcard certificate through ACME DNS-01, names resolved only inside.** Caddy proves domain ownership by writing a TXT record through the Cloudflare API; no inbound connection is ever needed.

## Decision

Option 3: a domain at Cloudflare Registrar (at-cost pricing; Caddy's Cloudflare DNS module is the most used), Caddy built with that module, one wildcard certificate, and AdGuard Home answering `*.<domain>` with the Docker VM's address. Remote access is Tailscale only, with the tailnet's DNS pointed at AdGuard Home.

## Consequences

- No public DNS records point at the house; certificate-transparency logs show only `*.<domain>`.
- The names depend on AdGuard Home and the Docker VM; IP:port addresses keep working as a fallback.
- The Cloudflare API token can edit the zone's DNS, so it's scoped to one zone and two permissions, and the account has two-factor login.
- Caddy's DNS-01 propagation check needs `resolvers 1.1.1.1`, because the internal wildcard rewrite would otherwise answer the TXT lookup.
