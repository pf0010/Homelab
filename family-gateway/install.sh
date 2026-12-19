#!/usr/bin/env bash
# Family gateway: Caddy with the Cloudflare DNS module, in CT 106 (192.168.1.27).
#
# Run as root inside a fresh unprivileged Debian 13 LXC, from a copy of this folder:
#   bash install.sh home.example.com
# It asks for the Cloudflare API token without showing it (so it stays out of shell history).
# Uses the same LAB_DOMAIN and Cloudflare token as the main Caddy in the Docker VM.
#
# Updating later: `caddy upgrade` (keeps the Cloudflare module), then
# `systemctl restart caddy`. The caddy package is held so apt doesn't replace the
# binary with one that lacks the module.
set -euo pipefail

LAB_DOMAIN="${1:?usage: install.sh <lab-domain>, e.g. install.sh home.example.com}"
read -rsp "Cloudflare API token: " CF_API_TOKEN; echo
[[ -n "$CF_API_TOKEN" ]] || { echo "No token given." >&2; exit 1; }
HERE="$(cd "$(dirname "$0")" && pwd)"

# Caddy's official Debian repository
apt-get update
apt-get install -y debian-keyring debian-archive-keyring apt-transport-https curl gpg
curl -1sLf https://dl.cloudsmith.io/public/caddy/stable/gpg.key \
  | gpg --dearmor -o /usr/share/keyrings/caddy-stable-archive-keyring.gpg
curl -1sLf https://dl.cloudsmith.io/public/caddy/stable/debian.deb.txt \
  > /etc/apt/sources.list.d/caddy-stable.list
apt-get update
apt-get install -y caddy

# Add the Cloudflare DNS module, then hold the package
caddy add-package github.com/caddy-dns/cloudflare
apt-mark hold caddy

# Secrets, readable by root and Caddy only
install -m 0640 -o root -g caddy /dev/null /etc/caddy/caddy.env
printf 'LAB_DOMAIN=%s\nCF_API_TOKEN=%s\n' "$LAB_DOMAIN" "$CF_API_TOKEN" > /etc/caddy/caddy.env

# Give the service the two variables
mkdir -p /etc/systemd/system/caddy.service.d
cat > /etc/systemd/system/caddy.service.d/env.conf <<'EOF'
[Service]
EnvironmentFile=/etc/caddy/caddy.env
EOF

install -m 0644 "$HERE/Caddyfile" /etc/caddy/Caddyfile

# Guest start page (https://start.<domain>); keeps an existing wifi.svg
mkdir -p /srv/start
install -m 0644 "$HERE/start/index.html" /srv/start/index.html
systemctl daemon-reload
systemctl restart caddy
sleep 5
systemctl --no-pager status caddy | head -n 5
echo
echo "Watch the certificate arrive with: journalctl -u caddy -f"
echo "For the guest Wi-Fi QR code on the start page: bash make-wifi-qr.sh"
