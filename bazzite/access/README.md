# SSH and LAN access

Bazzite's default firewall zone opens SSH and every port from 1025 to 65535, on
the LAN and on the global IPv6 address. `setup.sh` changes that:

- SSH accepts keys only (`/etc/ssh/sshd_config.d/10-no-password.conf`).
- `tailscale0` moves to its own firewalld zone, `tailnet`, which allows what
  the default zone allowed before.
- The default zone rejects SSH (22), Lab (2224), Crafty (8443), Minecraft
  (25565), Sunshine (47984, 47989, 47990, 48010/tcp; 47998-48000, 48002,
  48010/udp), LLMNR (5355) and Steam Remote Play (27036). Any other port from
  1025 up stays open on the LAN, so a new service must listen on loopback or be
  added to the list.

Without Tailscale, the only way in is the keyboard. Moonlight and
Steam Remote Play clients must also be on the tailnet.

## Install

This needs root, so stage the files and run the setup in an interactive SSH
session. It is idempotent. Keep a second session open until access is verified:

```bash
stage=$(tar -C bazzite/access -cf - . | ssh bazzite 'd=$(mktemp -d /tmp/access.XXXXXXXX) && tar -xf - -C "$d" && echo "$d"')
ssh -t bazzite "sudo bash $stage/setup.sh"
```

To go back, run the same script with `--undo`.

## Verify

From another machine on the same LAN:

```bash
ssh bazzite true && ssh lab true                 # over Tailscale: works
nc -zvw3 192.168.0.34 22                         # over the LAN: refused
```
