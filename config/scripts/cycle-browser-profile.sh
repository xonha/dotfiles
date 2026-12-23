#!/usr/bin/env bash
# Manage the default browser profile used by HTTP/HTTPS links.

set -Eeuo pipefail

# id|desktop file|label|browser|OSD glyph
PROFILES=(
  "pessoal|brave-origin.desktop|Pessoal|Brave|󰖟"
  "maistodos|google-chrome-maistodos.desktop|MaisTodos|Chrome|󰊯"
)

MIMES=(
  x-scheme-handler/http
  x-scheme-handler/https
  x-scheme-handler/about
  x-scheme-handler/unknown
  text/html
)

field() {
  cut -d'|' -f"$2" <<<"${PROFILES[$1]}"
}

current_index() {
  local current index
  # On Omarchy, hyprland-mimeapps.list routes http(s) through
  # omarchy-browser.desktop, so xdg-mime reports that wrapper. The real
  # default stays in mimeapps.list, which omarchy-cmd-default-browser reads.
  if command -v omarchy-cmd-default-browser >/dev/null; then
    current=$(omarchy-cmd-default-browser 2>/dev/null || true)
  else
    current=$(xdg-mime query default x-scheme-handler/https 2>/dev/null || true)
  fi
  for index in "${!PROFILES[@]}"; do
    [[ "$(field "$index" 2)" == "$current" ]] && {
      printf '%s\n' "$index"
      return
    }
  done
  return 1
}

apply_profile() {
  local index=$1 desktop
  desktop=$(field "$index" 2)
  local mime
  for mime in "${MIMES[@]}"; do
    xdg-mime default "$desktop" "$mime"
  done
}

show_osd() {
  command -v omarchy-osd >/dev/null || return 0
  omarchy-osd -i "$(field "$1" 5)" -m "$(field "$1" 4) · $(field "$1" 3)" || true
}

cycle_profile() {
  local index next=0
  if index=$(current_index); then
    next=$(((index + 1) % ${#PROFILES[@]}))
  fi
  apply_profile "$next"
  show_osd "$next"
}

set_profile() {
  local wanted=$1 index
  for index in "${!PROFILES[@]}"; do
    [[ "$(field "$index" 1)" == "$wanted" ]] && {
      apply_profile "$index"
      return
    }
  done
  echo "perfil desconhecido: $wanted" >&2
  exit 1
}

case "${1:---status}" in
--cycle) cycle_profile ;;
--set) set_profile "${2:?informe o perfil}" ;;
--status)
  index=$(current_index) || {
    printf 'Outro\n'
    exit
  }
  field "$index" 3
  ;;
--list)
  for index in "${!PROFILES[@]}"; do
    printf '%s\t%s\n' "$(field "$index" 1)" "$(field "$index" 3)"
  done
  ;;
*)
  echo "uso: $0 [--status|--cycle|--set perfil|--list]" >&2
  exit 1
  ;;
esac
