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
  bitwarden
  kodi
  xdg-desktop-portal-wlr
  code
  papirus-icon-theme
  claude-desktop
)

# Metrolist uses aur/metrolist-desktop-nightly-bin, installed by hand: its
# PKGBUILD depends on zlib-ng-compat, which conflicts with core/zlib. Build it
# with makepkg after changing that dependency to zlib. ~/.local/bin/metrolist
# starts it.
PKG_CLIENT_AUR=(
  aur/onlyoffice-bin
  aur/metrolist-desktop-bin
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
