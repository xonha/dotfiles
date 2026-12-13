#!/usr/bin/env bash
# Install the battery-only PCI runtime PM rule and turn on power-profiles-daemon's
# amdgpu_panel_power action; --uninstall reverses both. See README.md.
set -euo pipefail

if ((EUID != 0)); then
  echo "Run as root: sudo ./setup/battery_power/install.sh [--uninstall]" >&2
  exit 1
fi

setup_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
bin=/usr/local/bin/pci_runtime_pm
rule=/etc/udev/rules.d/90_pci_runtime_pm.rules

panel_action() {
  if grep -qx 'Name: amdgpu_panel_power' < <(powerprofilesctl list-actions 2>/dev/null); then
    powerprofilesctl configure-action amdgpu_panel_power "$1"
  else
    echo "power-profiles-daemon has no amdgpu_panel_power action; skipping."
  fi
}

case ${1:-} in
  --uninstall)
    [[ -x $bin ]] && "$bin" ac
    rm -f "$rule" "$bin"
    udevadm control --reload-rules
    panel_action --disable
    echo "Removed; PCI devices are back to their previous power/control."
    ;;
  "")
    install -m 0755 "$setup_dir/pci_runtime_pm" "$bin"
    install -m 0644 "$setup_dir/90_pci_runtime_pm.rules" "$rule"
    udevadm control --reload-rules
    # Apply the current power source now instead of waiting for the next plug.
    udevadm trigger --subsystem-match=power_supply --action=change
    panel_action --enable
    powerprofilesctl list-actions | grep -A2 'amdgpu_panel_power' || true
    ;;
  *)
    echo "Usage: sudo $0 [--uninstall]" >&2
    exit 2
    ;;
esac
