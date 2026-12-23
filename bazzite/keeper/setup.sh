#!/usr/bin/env bash
set -euo pipefail

KEEPER_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$KEEPER_ROOT/../_shared.sh"

header "Configure Keeper"
env_file="$HOME/.config/containers/systemd/keeper.env"
if [[ ! -f "$env_file" ]] || ! grep -Eq '^BETTER_AUTH_SECRET=[^[:space:]]+' "$env_file" || ! grep -Eq '^ENCRYPTION_KEY=[^[:space:]]+' "$env_file"; then
  error "Create $env_file with BETTER_AUTH_SECRET and ENCRYPTION_KEY before continuing. See bazzite/keeper/README.md."
  exit 1
fi
mkdir -p "$HOME/.local/share/keeper/data"
deploy_unit_file "$KEEPER_ROOT/keeper.container"
start_quadlet keeper
