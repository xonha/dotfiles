#!/usr/bin/env bash
# Connect Claude in Chrome to Brave Origin.
#
# Claude Code writes its native messaging manifest for Chrome, Chromium, Edge
# and Brave (Brave-Browser), but not for Brave Origin, which keeps its own
# user-data directory. Without the manifest the extension cannot reach Claude
# Code. This step copies the manifest Claude Code generated, so re-running it
# after a Claude Code update keeps the copies in sync.
SETUP_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SETUP_ROOT/_shared.sh"

run() {
  header "Connect Claude in Chrome to Brave Origin"

  local name="com.anthropic.claude_code_browser_extension.json"
  local config="$HOME/.config"
  local manifest="" candidate profile target synced=0

  for candidate in google-chrome chromium BraveSoftware/Brave-Browser microsoft-edge; do
    if [[ -f "$config/$candidate/NativeMessagingHosts/$name" ]]; then
      manifest="$config/$candidate/NativeMessagingHosts/$name"
      break
    fi
  done
  if [[ -z $manifest ]]; then
    warn "Claude Code has not generated its browser manifest yet; run /chrome in Claude Code once, then re-run this step."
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
