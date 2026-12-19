#!/usr/bin/env bash
# Makes the guest Wi-Fi QR code for the start page (/srv/start/wifi.svg) in CT 106.
# Run as root inside CT 106:  bash make-wifi-qr.sh
# Run it again whenever the guest Wi-Fi name or password changes.
set -euo pipefail

command -v qrencode >/dev/null || { apt-get update && apt-get install -y qrencode; }

read -rp  "Guest Wi-Fi name: " SSID
read -rsp "Guest Wi-Fi password: " PASS; echo
[[ -n "$SSID" && -n "$PASS" ]] || { echo "Name and password are both needed." >&2; exit 1; }

# The Wi-Fi QR format needs \ ; , : and " escaped with a backslash
esc() { printf '%s' "$1" | sed -e 's/[\\;,:"]/\\&/g'; }

mkdir -p /srv/start
qrencode -t SVG -m 2 -o /srv/start/wifi.svg "WIFI:T:WPA;S:$(esc "$SSID");P:$(esc "$PASS");;"
chmod 0644 /srv/start/wifi.svg
echo "Saved /srv/start/wifi.svg; the start page shows it now."
