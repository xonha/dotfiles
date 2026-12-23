#!/usr/bin/env bash
# Run from a client with SSH access to bazzite.
set -euo pipefail
root=$(cd "$(dirname "$0")" && pwd)
host=${BAZZITE_SSH_HOST:-bazzite}
ssh "$host" 'mkdir -p ~/.local/bin ~/.config/systemd/user ~/.config/bazzite-expose; chmod 700 ~/.config/bazzite-expose'
scp -q "$root/expose.py" "$host:.local/bin/expose"
scp -q "$root/bazzite-expose.service" "$host:.config/systemd/user/"
ssh "$host" 'bash -s' <<'REMOTE'
set -euo pipefail
port=8451
chmod 755 ~/.local/bin/expose
# Only the Tailscale account that owns bazzite may use the page.
self=$(tailscale status --json)
name=$(jq -er '.Self.DNSName | rtrimstr(".")' <<<"$self")
login=$(jq -er '.User[(.Self.UserID | tostring)].LoginName' <<<"$self")
umask 077
printf 'EXPOSE_ORIGIN=https://%s:%s\nEXPOSE_LOGIN=%s\n' "$name" "$port" "$login" \
  > ~/.config/bazzite-expose/expose.env
systemctl --user daemon-reload
systemctl --user enable bazzite-expose.service
systemctl --user restart bazzite-expose.service
tailscale serve --bg --https="$port" http://127.0.0.1:8298 >/dev/null
echo "Open https://$name:$port"
REMOTE
