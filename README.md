# Dotfiles

Personal configuration for Arch, installed with mise. The installer detects
Omarchy and preserves the components it manages (shell, Foot, browser
and file manager). The user's Hyprland configuration is
versioned in this repository and applied after the Omarchy defaults.

## Installation

```bash
git clone https://github.com/xonha/dotfiles.git "$HOME/Dotfiles"
cd "$HOME/Dotfiles"
./omarchy/setup.sh
```

The installer configures the terminal base and lets you choose whether to install the
desktop. The setup checks for and installs `yay` when necessary before the stages
that use the AUR. On Omarchy, the legacy Kitty profile
is not applied; the corresponding components stay outside the dotfiles manifest.
Hardware-specific adjustments stay outside the main flow.

## ThinkPad

Keyboard and lid wake via udev rules — diagnosis and manual configuration
documented in [`setup/README.md`](setup/README.md).

## Development environments on Bazzite

`lab` uses an Arch image focused on development on Bazzite. After
applying the dotfiles with mise, run:

```bash
./bazzite/lab/setup.sh
```

The operational guide is in [`bazzite/lab/README.md`](bazzite/lab/README.md).

## Keeper.sh

Keeper.sh runs on Bazzite as a rootless Quadlet service, on local port
`8088`. The operational guide is in [`bazzite/keeper/README.md`](bazzite/keeper/README.md).

## Immich

Immich runs on Bazzite with Podman Compose, a library on the separate HDD and
Cloudflare Tunnel and Tailscale access. The operational guide is in
[`bazzite/immich/README.md`](bazzite/immich/README.md).
