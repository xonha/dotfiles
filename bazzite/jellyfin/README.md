# Jellyfin on Bazzite

Jellyfin runs in a rootless Podman Quadlet with the official image. Open
`https://jellyfin.plu.nz` from a device on Tailscale and complete the initial
wizard, creating the administrator account. The name points to bazzite's Tailscale
address and [Caddy](../caddy/README.md) forwards it to `http://127.0.0.1:8096`.
TVs and phones need Tailscale connected. `https://bazzite.tail9319fe.ts.net:8450`
also works. Automatic discovery and DLNA are not configured.

In the wizard, add libraries for `/media/movies` (movies), `/media/tv`
(series) and `/media/music` (music). They match the Mediarium folders on the
`/dev/sdb1` drive and are mounted read-only. The service checks the
mount before starting and retries if the disk is not mounted yet.
SELinux is disabled only for this container to preserve the drive's labels.
GPU transcoding is not configured; the server uses the CPU when it needs
to transcode.

The configuration and database live in `~/.local/share/jellyfin/config`; back up
that folder. The cache lives in `~/.local/share/jellyfin/cache`.

```bash
./bazzite/setup.sh jellyfin
ssh bazzite systemctl --user status jellyfin.service
ssh bazzite podman logs jellyfin
ssh bazzite podman pull ghcr.io/jellyfin/jellyfin:latest
ssh bazzite systemctl --user restart jellyfin.service
```
