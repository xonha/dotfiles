#!/usr/bin/env bash
# Switch the Samsung U32J59x between native 4K60 for work and 1080p85 for games.
# 1080p85 is above the 75 Hz the monitor's EDID declares; it passed the testufo
# frame-skipping check, while 90 Hz did not.
#
#   display_mode.sh game            1920x1080@85
#   display_mode.sh work            restore the mode saved before `game`
#   display_mode.sh toggle          switch to the other mode
#   display_mode.sh game -- CMD...  run CMD in game mode, then go back to work
#                                   (Steam: display_mode.sh game -- %command%)
#
# The change lasts for the session only; Hyprland reloads and new logins use
# the mode saved in Omarchy's display panel.
set -Eeuo pipefail

desc="Samsung Electric Company U32J59x HCJR902462"
game_mode="1920x1080@85"
state="${XDG_RUNTIME_DIR:-/tmp}/display_mode.saved"

monitor_json() {
  hyprctl monitors all -j | jq -e --arg d "$desc" '.[] | select(.description == $d)'
}

apply() { # mode position scale
  hyprctl eval "hl.monitor({ output = \"desc:$desc\", mode = \"$1\", position = \"$2\", scale = $3 })" >/dev/null
}

current_is_game() {
  monitor_json | jq -e '.width == 1920 and .height == 1080 and .refreshRate > 84' >/dev/null
}

game() {
  current_is_game && return 0
  local m
  m=$(monitor_json) || { echo "display_mode: monitor not connected" >&2; exit 1; }
  # Save the current work mode so `work` can restore mode, position and scale.
  jq -r '"\(.width)x\(.height)@\(.refreshRate * 100 | round / 100)\t\(.x)x\(.y)\t\(.scale)"' <<<"$m" >"$state"
  apply "$game_mode" "$(jq -r '"\(.x)x\(.y)"' <<<"$m")" 1
}

work() {
  current_is_game || return 0
  local mode position scale
  if [[ -s "$state" ]]; then
    IFS=$'\t' read -r mode position scale <"$state"
  else
    mode=preferred
    position=$(monitor_json | jq -r '"\(.x)x\(.y)"')
    scale=1
  fi
  apply "$mode" "$position" "$scale"
  rm -f "$state"
}

case "${1:-}" in
  game)
    shift
    if [[ "${1:-}" == "--" ]]; then
      shift
      game
      trap work EXIT
      trap 'exit 130' INT TERM
      "$@"
    else
      game
    fi
    ;;
  work) work ;;
  toggle) if current_is_game; then work; else game; fi ;;
  *)
    echo "usage: display_mode.sh game [-- CMD...] | work | toggle" >&2
    exit 2
    ;;
esac
