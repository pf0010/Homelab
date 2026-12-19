# Monitoring and alerts

Everything ends up as a push notification on my phone through a self-hosted [ntfy](https://ntfy.sh) server (CT 105).

## ntfy

- `auth-default-access: deny-all`. An admin user for the phone app; a separate `homelab` user with **write-only** access to `homelab-*` topics and an access token. Every sender uses that token, so a leaked token can post alerts but not read them.
- `upstream-base-url: https://ntfy.sh`, so iOS gets instant delivery: only a message ID goes through ntfy.sh, and the text stays on the server.
- Topics: `homelab-alerts` (infrastructure), `homelab-updates` (new image versions).

## Senders

| Source | How it reaches ntfy |
| --- | --- |
| Uptime Kuma | ntfy notification type, to `http://127.0.0.1` (not `localhost`: Node tries IPv6 first and fails) |
| Proxmox | Webhook target: `POST /homelab-alerts`, header `Authorization: Bearer <token>`, `Title: {{ title }}`, body `{{ message }}`. Backup-job failures included. |
| TrueNAS | No ntfy alert type, so a **Slack** alert service pointed at ntfy's template endpoint: `/homelab-alerts?tpl=yes&m=%7B%7B.text%7D%7D&auth=<base64("Bearer <token>")>`. The braces are percent-encoded because TrueNAS rejects them in URLs; `auth` carries the token as a query parameter because the Slack type can't send headers. |
| Diun | Native ntfy notifier with the token. Watches every image every 6 hours through the read-only socket proxy. |
| SMART | TrueNAS cron jobs: short test weekly, long test monthly (newer TrueNAS releases have no SMART test UI); failures arrive as TrueNAS alerts |

## What Uptime Kuma checks

- Proxmox, TrueNAS, Jellyfin, AdGuard Home, both Caddys (by name, with certificate-expiry alerts) and each shared app.
- DNS monitors against both `.24` and `.1`, resolving a normal public domain.

## Not yet

- Prometheus + Grafana (host, ZFS and SMART metrics, alerts to ntfy) in their own LXC, so recording continues when the Docker VM is down.
- An outside dead-man's switch (e.g. Healthchecks.io) for when the whole server is down and nothing on it can alert.
