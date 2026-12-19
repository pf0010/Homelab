# Roadmap

## Resilience first

- [ ] **Router-first DNS.** DHCP hands out only the router (`.1`); CT 104 stays where blocklists and rewrites are managed, and `adguardhome-sync` copies them to the router. A public fallback resolver in the tailnet's DNS. Then a test with CT 104 and the Docker VM both off. ([incident](incidents/2026-12-11-house-dns-depended-on-homelab.md))
- [ ] **Backup Tailscale subnet router** (CT 109) advertising the same route, so remote access survives the Docker VM going down. Tailscale fails over by itself.
- [ ] **Vaultwarden in its own VM** (VM 108) with its own Caddy, so the password vault doesn't share a VM (and its failures) with a dozen other apps.
- [ ] **Nightly cold replication** to `repl`, switched by a smart plug (design in [storage and backups](storage-and-backups.md)).
- [ ] **Off-site:** Backblaze B2 for `tank/important`; nightly rsync of it to the USB backup disk.
- [ ] Restore drills (see storage and backups).
- [ ] SSH keys only on every host, with keys backed up off the homelab.

## Then

1. **Forgejo** as the private source of truth for this config, push-mirroring the public parts here.
2. **Immich** in its own VM, with photos on `tank/important`.
3. **Prometheus + Grafana** in their own LXC: `prometheus-pve-exporter`, `node_exporter`, ZFS and SMART dashboards, alerts to ntfy.
4. **Home Assistant.**

## Engineering hygiene

- [ ] Pin image versions and let Renovate open update PRs, instead of `:latest` plus Diun alerts.
- [ ] Ansible playbooks for the LXCs (CT 104, 105, 106 are all small Debian containers built by hand).
- [ ] OpenTofu with the Proxmox provider for guest definitions.
