#!/usr/bin/env bash
# Install and enable the Omarchy shell plugins used by these dotfiles.
# ~/.config/omarchy/plugins/ itself is not versioned (Omarchy-owned, see
# CLAUDE.md), so a fresh machine needs this step to get the same bar back.

set -euo pipefail

OMARCHY_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DOTFILES_ROOT="$(cd "$OMARCHY_ROOT/.." && pwd)"
SETUP_ROOT="$DOTFILES_ROOT/setup"
source "$SETUP_ROOT/_shared.sh"

install_xonha_bar() (
  local native="${OMARCHY_PATH:-/usr/share/omarchy}/shell/plugins/bar"
  local config="$HOME/.config/omarchy"
  local target="$config/plugins/xonha.bar"
  local clone="$OMARCHY_ROOT/plugins/xonha.bar/clone.json"
  local bar_patch="$OMARCHY_ROOT/patches/xonha_bar.patch"
  local stage comparison

  if [[ -L $target || ( -e $target && ! -d $target ) ]]; then
    error "Refusing to replace a non-directory or symlinked plugin: $target"
    return 1
  fi
  if ! jq -e '.id == "omarchy.bar" and .entryPoints.bar == "Bar.qml"' "$native/manifest.json" >/dev/null; then
    error "Unexpected Omarchy bar bundle: $native"
    return 1
  fi

  # Stage outside the watched plugins directory, but on the same filesystem.
  mkdir -p "$config/plugins" || return 1
  stage=$(mktemp -d "$config/.xonha-bar.XXXXXX") || return 1
  trap '[[ -z $stage ]] || rm -rf -- "$stage"' EXIT
  cp -aL "$native/." "$stage/" || return 1
  if ! patch --batch --forward --fuzz=0 -p1 -d "$stage" < "$bar_patch"; then
    error "Omarchy bar changed upstream; review $bar_patch. Installed bar was not touched."
    return 1
  fi
  jq --slurpfile clone "$clone" '. * $clone[0] | del(.omarchy.clonePaths)' \
    "$native/manifest.json" > "$stage/manifest.json" || return 1
  omarchy plugin validate "$stage" || return 1

  if [[ -L $target || ( -e $target && ! -d $target ) ]]; then
    error "Refusing to replace a non-directory or symlinked plugin: $target"
    return 1
  elif [[ -d $target ]]; then
    if diff -qr --no-dereference "$target" "$stage" >/dev/null; then
      success "xonha.bar is up to date."
      return 0
    else
      comparison=$?
      (( comparison == 1 )) || return "$comparison"
    fi

    # Atomically exchange complete directories; the old tree becomes the backup.
    mv -T --exchange --no-copy -- "$stage" "$target" || return 1
    local backup="$stage"
    stage=""
    success "Previous xonha.bar saved at $backup"
  else
    mv -T --update=none-fail --no-copy -- "$stage" "$target" || return 1
    stage=""
  fi
  success "Installed xonha.bar."
)

# Install a stock Omarchy plugin (polkit, osd) as xonha.<name>, with our patch.
install_patched_clone() (
  local name="$1"
  local native="${OMARCHY_PATH:-/usr/share/omarchy}/shell/plugins/$name"
  local config="$HOME/.config/omarchy"
  local target="$config/plugins/xonha.$name"
  local clone="$OMARCHY_ROOT/plugins/xonha.$name/clone.json"
  local clone_patch="$OMARCHY_ROOT/patches/xonha_$name.patch"
  local stage

  if [[ -L $target || ( -e $target && ! -d $target ) ]]; then
    error "Refusing to replace a non-directory or symlinked plugin: $target"
    return 1
  fi
  mkdir -p "$config/plugins" || return 1
  stage=$(mktemp -d "$config/.xonha-$name.XXXXXX") || return 1
  trap 'rm -rf -- "$stage"' EXIT
  cp -aL "$native/." "$stage/" || return 1
  if ! patch --batch --forward --fuzz=0 -p1 -d "$stage" < "$clone_patch"; then
    error "Omarchy $name plugin changed upstream; review $clone_patch. Installed plugin was not touched."
    return 1
  fi
  jq --slurpfile clone "$clone" '. * $clone[0]' "$native/manifest.json" > "$stage/manifest.json" || return 1
  omarchy plugin validate "$stage" || return 1

  mkdir -p "$target" || return 1
  cp -aL "$stage/." "$target/" || return 1
  success "Installed xonha.$name."
)

# Authentication dialog that offers the fingerprint when the lid is shut but the
# USB reader is connected.
install_xonha_polkit() { install_patched_clone polkit; }

# On-screen display centered on the Samsung 4K monitor.
install_xonha_osd() { install_patched_clone osd; }

run() {
  header "Install Omarchy shell plugins"

  if ! command -v omarchy >/dev/null 2>&1; then
    warn "omarchy CLI not found; skipping shell plugins."
    return 0
  fi

  local plugins=(
    "https://github.com/promaaa/sync-calendar-omarchy.git"
    "https://github.com/birajdotdev/omacore.git"
  )

  # Omacore reads each P30i earbud through the OpenSCQ30 CLI.
  if ! command -v openscq30 >/dev/null 2>&1; then
    omarchy pkg add openscq30-cli
  fi

  local repo
  for repo in "${plugins[@]}"; do
    omarchy plugin add "$repo" --enable --yes
  done

  # The notification center reads history from Omarchy's built-in
  # notification service; it replaces the older xonha.notifications widget.
  local notification_center="$HOME/.config/omarchy/plugins/apach.notifications"
  if [[ -d $notification_center ]]; then
    omarchy plugin enable apach.notifications
  else
    omarchy plugin add https://github.com/ApachaiZ/omarchy-notification-center.git --enable --yes
  fi
  local notification_patch="$OMARCHY_ROOT/patches/apach_notifications_no_bar_gap.patch"
  if patch --dry-run --batch -p1 -d "$notification_center" < "$notification_patch" >/dev/null; then
    patch --batch -p1 -d "$notification_center" < "$notification_patch"
  elif ! patch --dry-run --batch -R -p1 -d "$notification_center" < "$notification_patch" >/dev/null; then
    error "Notification center changed upstream; review $notification_patch before applying."
    return 1
  fi
  omarchy bar move apach.notifications --section right

  # The optional engine lets the notification center control toast placement.
  local notification_engine="$HOME/.config/omarchy/plugins/apach.notification-engine"
  if [[ -d $notification_engine ]]; then
    omarchy plugin enable apach.notification-engine
  else
    omarchy plugin add https://github.com/ApachaiZ/omarchy-notification-engine.git --enable --yes
  fi

  # Use a plain bar-colored earbud glyph and hide it when disconnected.
  local omacore_dir="$HOME/.config/omarchy/plugins/io.github.birajdotdev.omacore"
  local omacore_patch="$OMARCHY_ROOT/patches/omacore_panel.patch"
  if patch --dry-run --batch -p1 -d "$omacore_dir" < "$omacore_patch" >/dev/null; then
    patch --batch -p1 -d "$omacore_dir" < "$omacore_patch"
  elif ! patch --dry-run --batch -R -p1 -d "$omacore_dir" < "$omacore_patch" >/dev/null; then
    error "Omacore panel changed upstream; review $omacore_patch before applying."
    return 1
  fi

  # promaa.clock may retain a local development path for the calendar
  # launcher. Keep its event links on the Dotfiles-managed script instead.
  local clock_panel="$HOME/.config/omarchy/plugins/promaa.clock/Panel.qml"
  if [[ -f $clock_panel ]]; then
    sed -i \
      "s|/home/henrique/Dotfiles/.config/scripts/calendar-browser.sh|$HOME/.config/scripts/calendar-browser.sh|g" \
      "$clock_panel"
  fi

  install_xonha_bar
  install_xonha_polkit
  install_xonha_osd

  # Keep the local plugin forks in sync with the versioned copies. Plugin code
  # must be copied: Omarchy does not load plugin directories through symlinks.
  local fork source target
  for fork in xonha.omavoice xonha.microphone-rnnoise xonha.next-event xonha.fingerprint xonha.lg-pl5 xonha.game-mode xonha.cycle_browser xonha.mic-border; do
    source="$OMARCHY_ROOT/plugins/$fork"
    target="$HOME/.config/omarchy/plugins/$fork"
    if [[ -L $target ]]; then
      error "Refusing to replace symlinked plugin: $target"
      return 1
    fi
    mkdir -p "$target"
    cp -aL "$source/." "$target/"
  done
  install -m 0644 "$OMARCHY_ROOT/plugins/intelligentwolf.taskbar/Taskbar.qml" \
    "$HOME/.config/omarchy/plugins/intelligentwolf.taskbar/Taskbar.qml"
  install -m 0644 "$OMARCHY_ROOT/plugins/rtome85.audio-plus/Panel.qml" \
    "$HOME/.config/omarchy/plugins/rtome85.audio-plus/Panel.qml"
  local fingerprint_helper="$HOME/.config/omarchy/plugins/xonha.fingerprint/bin/fingerprint_device.py"
  mkdir -p "$(dirname "$fingerprint_helper")"
  install -m 0755 "$DOTFILES_ROOT/setup/fingerprint/fingerprint_device.py" "$fingerprint_helper"
  if omarchy-shell shell ping >/dev/null 2>&1; then
    omarchy-shell shell rescanPlugins
    if ! omarchy plugin list --json | jq -e 'any(.[]; .id == "xonha.osd" and .enabled)' >/dev/null; then
      omarchy plugin enable xonha.osd
    fi
    if ! omarchy plugin list --json | jq -e 'any(.[]; .id == "xonha.polkit" and .enabled)' >/dev/null; then
      omarchy plugin enable xonha.polkit
      # Swapping agents live leaves none registered until the shell restarts.
      omarchy-restart-shell
    fi
  fi

  success "Omarchy shell plugins installed and enabled."
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  case "${1:-}" in
    "") run ;;
    --xonha-bar-only) install_xonha_bar ;;
    --xonha-polkit-only) install_xonha_polkit ;;
    --xonha-osd-only) install_xonha_osd ;;
    *) error "Usage: $0 [--xonha-bar-only|--xonha-polkit-only|--xonha-osd-only]"; exit 2 ;;
  esac
fi
