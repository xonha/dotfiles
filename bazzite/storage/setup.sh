#!/usr/bin/env bash
# Run on the Bazzite host as root (see README.md). Mounts the media HD from
# /etc/fstab and keeps the SteamOS automount away from it.
set -euo pipefail

storage_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
uuid=545d7008-0382-4acc-81a6-fd11e1195bbf
target=/run/media/system/hd
unit=run-media-system-hd.mount
fstab_line="UUID=$uuid $target ext4 defaults,noatime,errors=remount-ro,nofail,x-systemd.device-timeout=30s 0 2"

(( EUID == 0 )) || { echo "Run with sudo." >&2; exit 1; }
device="$(blkid -U "$uuid")" || { echo "Media HD ($uuid) not found." >&2; exit 1; }

install -m 0644 "$storage_dir/99-steamos-automount.rules" /etc/udev/rules.d/99-steamos-automount.rules
udevadm control --reload

if ! grep -Eq "^UUID=$uuid[[:space:]]" /etc/fstab; then
  cp -a /etc/fstab "/etc/fstab.bak-$(date +%Y%m%d%H%M%S)"
  printf '%s\n' "$fstab_line" >> /etc/fstab
fi
systemctl daemon-reload

current="$(findmnt -rn -S "$device" -o TARGET | head -n1 || true)"
if [[ "$current" != "$target" ]]; then
  # umount refuses busy filesystems, so a mount in use is left alone.
  [[ -z "$current" ]] || umount "$current"
  systemctl reset-failed "$unit" 2>/dev/null || true
  systemctl start "$unit"
fi
findmnt "$target"
