#!/usr/bin/env bash
# Open the Bitwarden window. While the app is only in the tray, it ignores the
# first launch and shows its window on the next one, so repeat until it appears.
set -euo pipefail

window_open() {
  hyprctl clients -j | jq -e 'any(.[]; .class == "bitwarden")' >/dev/null
}

for _ in {1..8}; do
  setsid -f bitwarden >/dev/null 2>&1
  for _ in {1..6}; do
    sleep 0.25
    if window_open; then exit 0; fi
  done
done
exit 1
