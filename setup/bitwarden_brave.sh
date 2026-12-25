#!/usr/bin/env bash
# Connect the Bitwarden browser extension to the desktop app in Brave Origin.
#
# Bitwarden desktop writes its native messaging manifest for Chrome, Chromium
# and Edge, but not for Brave Origin, which keeps its own user-data directory.
# Without the manifest the extension cannot unlock through the desktop app.
# This step copies the manifest Bitwarden generated; re-running it keeps the
# copies in sync.
SETUP_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SETUP_ROOT/_shared.sh"

run() {
  header "Connect Bitwarden to Brave Origin"

  local name="com.8bit.bitwarden.json"
  local config="$HOME/.config"
  local manifest="" candidate profile target synced=0

  for candidate in google-chrome chromium microsoft-edge; do
    if [[ -f "$config/$candidate/NativeMessagingHosts/$name" ]]; then
      manifest="$config/$candidate/NativeMessagingHosts/$name"
      break
    fi
  done
  if [[ -z $manifest ]]; then
    warn "Bitwarden has not generated its browser manifest yet; enable browser integration in the desktop app, then re-run this step."
    return 0
  fi

  for profile in Brave-Origin Brave-Origin-Beta Brave-Origin-Nightly; do
    [[ -d "$config/BraveSoftware/$profile" ]] || continue
    target="$config/BraveSoftware/$profile/NativeMessagingHosts/$name"
    if cmp -s "$manifest" "$target"; then
      success "$profile is up to date."
    else
      mkdir -p "$(dirname "$target")"
      install -m 644 "$manifest" "$target"
      success "Manifest installed for $profile."
    fi
    synced=$((synced + 1))
  done

  if (( synced == 0 )); then
    warn "No Brave Origin profile found; open Brave Origin once, then re-run this step."
  else
    info "Fully restart Brave Origin (brave://restart) for the extension to pick it up."
  fi
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  run
fi
