#!/usr/bin/env bash
# Runs the Immich MCP server over stdio in a throwaway container.
# Called by the MCP client as: ssh bazzite .local/libexec/immich_mcp.sh
set -euo pipefail

# immich-photo-manager 2.0.16
image="ghcr.io/drolosoft/immich-photo-manager@sha256:739aa51398c90fb74f33a578cea77958b59d3290f4800b6fb61f7c6b93e3dfb6"
env_file="$HOME/.config/immich/mcp.env"

# stdout belongs to the MCP protocol; messages go to stderr.
grep -Eq '^IMMICH_API_KEY=[^[:space:]]+' "$env_file" 2>/dev/null || {
  echo "Set IMMICH_API_KEY in $env_file; see bazzite/immich/README.md." >&2
  exit 1
}

exec podman run --rm --interactive --log-driver none \
  --network immich_default \
  --read-only --tmpfs /tmp --tmpfs /data:mode=1777 \
  --cap-drop all --security-opt no-new-privileges \
  --env-file "$env_file" \
  --env MCP_TRANSPORT=stdio \
  --env IMMICH_BASE_URL=http://immich_server:2283 \
  "$image"
