#!/usr/bin/env bash
# Run once on the Docker VM, from the folder holding these files:
#   sudo bash prepare-folders.sh
#
# Before running:
#   - TrueNAS's tank/data NFS share is mounted at /data (add it to /etc/fstab), and
#     a TrueNAS user with UID/GID 1000 owns tank/data.
#   - The VM's own first user has UID 1000 (the default on Debian).
#
# It creates the app folders on the VM's disk, the media folders on TrueNAS,
# and copies the stack into /opt/stacks/homelab for Dockge. Safe to run again:
# existing folders and files are left as they are.
set -euo pipefail

if [[ $EUID -ne 0 ]]; then
  echo "Run with sudo." >&2; exit 1
fi
if ! mountpoint -q /data; then
  echo "/data is not mounted. Mount TrueNAS's tank/data share there first." >&2; exit 1
fi

HERE="$(cd "$(dirname "$0")" && pwd)"
STACK=/opt/stacks/homelab
APPDATA=/opt/appdata

# --- app settings and databases, on the VM's own disk (owned by UID/GID 1000)
apps=(calibre-web-automated audiobookshelf/config audiobookshelf/metadata navidrome
      vaultwarden romm/resources romm/redis-data romm/config homepage upsnap diun
      caddy/conf caddy/data caddy/config mealie)
for app in "${apps[@]}"; do
  install -d -o 1000 -g 1000 "$APPDATA/$app"
done
# MariaDB sets the owner of its own data folder on first start
install -d "$APPDATA/romm/mysql"

# --- media folders on TrueNAS. Created as UID 1000, because NFS
# usually maps root on this VM to "nobody".
as1000() { sudo -u "#1000" -g "#1000" "$@"; }
data_dirs=(
  media/tv media/movies media/music media/audiobooks media/podcasts
  media/calibre-library
  cwa-ingest
  games/library/roms games/assets
)
for d in "${data_dirs[@]}"; do
  as1000 mkdir -p "/data/$d"
done
# group-writable, world-readable (Jellyfin's container only needs to read)
as1000 chmod -R u=rwX,g=rwX,o=rX /data/media /data/cwa-ingest /data/games

# --- the stack for Dockge
install -d "$STACK"
install -m 0644 "$HERE/compose.yaml" "$STACK/compose.yaml"
[[ -e "$STACK/.env" ]]          || install -m 0600 "$HERE/.env.example" "$STACK/.env"
[[ -e "$STACK/homepage.env" ]]  || install -m 0600 "$HERE/homepage.env.example" "$STACK/homepage.env"

# --- Homepage's config, only if not already there (never overwrite your edits)
for f in services.yaml docker.yaml settings.yaml widgets.yaml; do
  [[ -e "$APPDATA/homepage/$f" ]] || install -o 1000 -g 1000 -m 0644 "$HERE/homepage/$f" "$APPDATA/homepage/$f"
done

# --- Caddy's Caddyfile, only if not already there
[[ -e "$APPDATA/caddy/conf/Caddyfile" ]] || install -o 1000 -g 1000 -m 0644 "$HERE/caddy/Caddyfile" "$APPDATA/caddy/conf/Caddyfile"

echo "Done."
echo "Next: fill in $STACK/.env (and homepage.env later), then start the stack in Dockge"
echo "or with: cd $STACK && docker compose up -d"
