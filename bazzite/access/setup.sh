#!/usr/bin/env bash
# Run on the Bazzite host as root (see README.md). Turns off SSH passwords and
# keeps SSH, Lab, Crafty, Minecraft, Sunshine and Steam Remote Play reachable
# only over Tailscale.
# `setup.sh --undo` reverses both.
set -euo pipefail

(( EUID == 0 )) || { echo "Run with sudo." >&2; exit 1; }

zone=tailnet
lan_zone="$(firewall-cmd --get-default-zone)"
# sshd keeps the first value it reads, so this must sort before 50-redhat.conf.
sshd_dropin=/etc/ssh/sshd_config.d/10-no-password.conf
samba_rule='rule family="ipv4" source address="100.64.0.0/10" port port="445" protocol="tcp" accept'
# Lab, Crafty panel, Minecraft, Sunshine, then LLMNR and Steam Remote Play.
blocked=(2224/tcp 8443/tcp 25565/tcp
  47984/tcp 47989/tcp 47990/tcp 48010/tcp 47998-48000/udp 48002/udp 48010/udp
  5355/tcp 5355/udp 27036/tcp 27036/udp)

permanent() { firewall-cmd --quiet --permanent "$@"; }
# firewall-cmd rejects --quiet with query options, so this does not use permanent().
zone_exists() { [[ " $(firewall-cmd --permanent --get-zones) " == *" $zone "* ]]; }
lan_rule() { printf 'rule priority="-100" port port="%s" protocol="%s" reject' "${1%/*}" "${1#*/}"; }

case ${1:-} in
  --undo)
    rm -f "$sshd_dropin"
    sshd -t
    systemctl reload sshd
    permanent --zone="$lan_zone" --add-service=ssh
    for port in "${blocked[@]}"; do
      permanent --zone="$lan_zone" --remove-rich-rule="$(lan_rule "$port")"
    done
    if zone_exists; then permanent --delete-zone="$zone"; fi
    firewall-cmd --reload
    echo "Undone: SSH passwords and LAN access are back."
    exit
    ;;
  "") ;;
  *) echo "Usage: sudo $0 [--undo]" >&2; exit 2 ;;
esac

[[ -d /sys/class/net/tailscale0 ]] || { echo "tailscale0 is missing; closing the LAN now could lock you out." >&2; exit 1; }

# The tailnet zone goes first and allows what the default zone allowed, so
# access over Tailscale does not change.
zone_exists || permanent --new-zone="$zone"
permanent --zone="$zone" --add-service=ssh
permanent --zone="$zone" --add-port=1025-65535/tcp
permanent --zone="$zone" --add-port=1025-65535/udp
permanent --zone="$zone" --add-rich-rule="$samba_rule"
permanent --zone="$zone" --add-interface=tailscale0

permanent --zone="$lan_zone" --remove-service=ssh
for port in "${blocked[@]}"; do
  permanent --zone="$lan_zone" --add-rich-rule="$(lan_rule "$port")"
done
firewall-cmd --reload

active="$(firewall-cmd --get-zone-of-interface=tailscale0 || true)"
if [[ "$active" != "$zone" ]]; then
  echo "tailscale0 is in zone '$active', expected '$zone'. Undo with: sudo bash $0 --undo" >&2
  exit 1
fi

printf '%s\n' 'PasswordAuthentication no' 'KbdInteractiveAuthentication no' > "$sshd_dropin"
chmod 0600 "$sshd_dropin"
restorecon "$sshd_dropin"
if ! sshd -t; then
  rm -f "$sshd_dropin"
  echo "sshd rejected the configuration; password setting not applied." >&2
  exit 1
fi
systemctl reload sshd

echo "== sshd"
sshd -T | grep -Ei '^(passwordauthentication|kbdinteractiveauthentication|pubkeyauthentication) '
echo "== zones"
firewall-cmd --get-active-zones
firewall-cmd --zone="$lan_zone" --list-all
