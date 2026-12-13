#!/usr/bin/env bash
# Install and start cpu_boost_sync.service, or remove it with --uninstall
# (which turns boost back on). See README.md in this directory.
set -euo pipefail

if ((EUID != 0)); then
  echo "Run as root: sudo ./setup/cpu_boost/install.sh [--uninstall]" >&2
  exit 1
fi

setup_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
bin=/usr/local/bin/cpu_boost_sync
unit=/etc/systemd/system/cpu_boost_sync.service

case ${1:-} in
  --uninstall)
    systemctl disable --now cpu_boost_sync.service 2>/dev/null || true
    rm -f "$unit" "$bin"
    systemctl daemon-reload
    echo "cpu_boost_sync removed; boost is $(cat /sys/devices/system/cpu/cpufreq/boost 2>/dev/null || echo n/a)."
    ;;
  "")
    install -m 0755 "$setup_dir/cpu_boost_sync" "$bin"
    install -m 0644 "$setup_dir/cpu_boost_sync.service" "$unit"
    systemctl daemon-reload
    systemctl enable cpu_boost_sync.service
    systemctl restart cpu_boost_sync.service
    systemctl --no-pager --lines=5 status cpu_boost_sync.service
    ;;
  *)
    echo "Usage: sudo $0 [--uninstall]" >&2
    exit 2
    ;;
esac
