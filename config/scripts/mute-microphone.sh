#!/usr/bin/env bash
# Toggle mute on every capture source, regardless of the current default.
# Monitor sources are outputs exposed as inputs and are intentionally ignored.
# The feedback is a moving wave on each side and in the middle of the screen
# (Omarchy plugin xonha.mic-border).

set -Eeuo pipefail

mapfile -t sources < <(
  pactl list short sources | awk '$2 !~ /\.monitor$/ { print $2 }'
)

if ((${#sources[@]} == 0)); then
  echo "nenhuma entrada de audio encontrada" >&2
  exit 1
fi

# Fail safe: if even one capture source is live, the toggle mutes all of them.
# Unmute only when every capture source is already muted.
target=0
for source in "${sources[@]}"; do
  if ! pactl get-source-mute "$source" | grep -q 'yes$'; then
    target=1
    break
  fi
done

for source in "${sources[@]}"; do
  pactl set-source-mute "$source" "$target"
done
