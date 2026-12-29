#!/bin/bash
set -euo pipefail

ssd=$HOME/ssd
local_repo=$ssd/syncthing/data/backup/restic
cloud_repo=rclone:gdrive:homelab-restic
export RESTIC_FROM_PASSWORD=$RESTIC_PASSWORD

notify() {
  local code=$? message="✅ Backup finished" flags=4096
  if ((code)); then
    message="❌ Backup failed (exit code $code). Logs: journalctl -u backup"
    flags=0
  fi
  curl -fsS --retry 3 --json "{\"content\": \"$message\", \"flags\": $flags}" "$DISCORD_WEBHOOK_URL"
}
trap notify EXIT

docker exec paperless document_exporter ../export --delete --no-progress-bar

restic -r "$local_repo" backup --exclude index-v2 \
  "$ssd/paperless/export" \
  "$ssd/caddy/data" \
  "$ssd/syncthing/data/config"

restic -r "$cloud_repo" copy --from-repo "$local_repo"

for repo in "$local_repo" "$cloud_repo"; do
  restic -r "$repo" forget --prune --keep-daily 7 --keep-weekly 5 --keep-monthly 12 --keep-yearly 5
done
