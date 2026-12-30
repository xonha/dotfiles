#!/usr/bin/env bash
# Restart fprintd after the CS9711 USB reader is connected or removed.
#
# The reader can drop and return within a second. systemd merges the second
# refresh into the one already running, so a single restart could happen while
# the reader is gone and leave the internal one in charge. Wait for USB to
# settle, then repeat until fprintd's choice matches what is connected.

set -u

priority=${XONHA_PRIORITY:-/usr/local/libexec/xonha-fprintd-reader-priority}
env_file=${XONHA_ENV_FILE:-/run/xonha-fprintd.env}
settle=${XONHA_SETTLE:-1}

work_dir=$(mktemp -d) || exit 1
trap 'rm -rf -- "$work_dir"' EXIT
expected=$work_dir/env

matches() {
  "$priority" /sys/bus/usb/devices "$expected"
  if [[ -e $expected ]]; then
    cmp -s -- "$expected" "$env_file"
  else
    [[ ! -e $env_file ]]
  fi
}

for _ in 1 2 3 4 5; do
  sleep "$settle"
  # A stopped daemon picks its reader the next time it starts.
  systemctl is-active --quiet fprintd.service || exit 0
  systemctl try-restart fprintd.service || exit 1
  sleep "$settle"
  matches && exit 0
done

printf 'fprintd still does not match the connected readers\n' >&2
exit 1
