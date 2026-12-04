# Mediarium on Bazzite

Mediarium runs in a rootless Podman Quadlet. The configuration, database and
key live in `~/.local/share/mediarium/config`; back up that entire
folder. Downloads and libraries live in `/run/media/system/hd/mediarium`,
on the `/dev/sdb1` drive. The service only starts when the expected disk is mounted;
if it is not yet available at boot, systemd retries.

The container publishes the interface only on `127.0.0.1:8264`. The Cloudflare
Tunnel makes the interface publicly available at `https://mediarium.plu.nz`;
the DNS record is a proxied CNAME to the Bazzite tunnel, whose route points
to `http://127.0.0.1:8264`. Tailscale Serve also provides HTTPS
for the tailnet only at `https://bazzite.tail9319fe.ts.net:8449`. Complete
the initial wizard and configure your sources and libraries in the interface.
Downloads and libraries share `/data`, which allows hardlinks on the same
filesystem. Incoming torrent ports are not published.

## Installation and operation

```bash
./bazzite/setup.sh mediarium
ssh bazzite systemctl --user status mediarium.service
ssh bazzite podman logs mediarium
ssh bazzite systemctl --user restart mediarium.service
```

To update, change the pinned version in `mediarium.container`, back up
`config/`, pull the new image and reinstall the Quadlet before restarting the
service. Do not remove the configuration directory or the media when updating. The
container runs as root inside the rootless namespace, mapped
to the host user; SELinux is disabled only for this container so as not to
change the labels of the shared drive.
