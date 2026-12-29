#!/usr/bin/env bash
# Runs before fprintd starts. While the CS9711 USB reader is connected, limit
# libfprint to its driver, so every PAM client uses it regardless of how many
# prints each reader has. Without it, all drivers stay available.

set -u

devices=${1:-/sys/bus/usb/devices}
env_file=${2:-/run/xonha-fprintd.env}

for device in "$devices"/*; do
  [[ -r $device/idVendor && -r $device/idProduct ]] || continue
  if [[ $(<"$device/idVendor") == 2541 && $(<"$device/idProduct") == 0236 ]]; then
    printf 'FP_DRIVERS_ALLOWLIST=cs9711\n' > "$env_file"
    exit
  fi
done

rm -f -- "$env_file"
