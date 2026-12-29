#!/usr/bin/env bash
SETUP_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SETUP_ROOT/_shared.sh"

# Podman itself comes from the shared CLI stage. docker-buildx gives Compose a
# BuildKit builder (see the services step); without it Compose falls back to
# the classic builder, which lacks build ssh.
PKG_CLIENT_EXTRA=(
  kdeconnect
  scrcpy
  noise-suppression-for-voice
  mpv
  playerctl
  earlyoom
  tailscale
  docker-buildx
  google-chrome
  transmission-gtk
  bambustudio-bin
  kodi
  xdg-desktop-portal-wlr
  code
  papirus-icon-theme
  claude-desktop
  gopass
  aws-cli-v2
)

PKG_CLIENT_AUR=(
  aur/onlyoffice-bin
  # extra/bitwarden lags behind the auto-updated browser extension, and the
  # two must speak the same protocol for biometric unlock.
  aur/bitwarden-bin
  aur/metrolist-desktop-bin
  aur/zapfast-bin
  aur/neboto-bin
)

run() {
  header "Install client packages"
  info "Installing packages from extra and AUR..."
  yay -Syu --needed --noconfirm --removemake \
    "${PKG_CLIENT_EXTRA[@]}" "${PKG_CLIENT_AUR[@]}"
  success "Client packages installed."
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  run
fi
