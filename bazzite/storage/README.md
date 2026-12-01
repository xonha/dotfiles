# Media HD mount

The media HD (`/dev/sdb1`, ext4, label `hd`, UUID
`545d7008-0382-4acc-81a6-fd11e1195bbf`) must be mounted at
`/run/media/system/hd`. Immich, Jellyfin, Mediarium and Samba depend on that
path.

## Why fstab plus an udev override

Two automounters used to handle this disk at boot. `ublue-os-media-automount`
mounted it at `/run/media/system/hd`, and the SteamOS rule
(`/usr/lib/udev/rules.d/99-steamos-automount.rules`) ran
`hwsupport/steamos-automount.sh`, which runs `fsck` on the disk and then mounts
it through udisks at `/run/media/henrique/hd`. On 2026-12-01 the SteamOS
script won the race. The system mount failed with
`fsconfig() failed: /dev/sdb1: Can't open blockdev`, so `/run/media/system/hd`
was left as an empty directory and every media service failed.

Two changes fix this:

- `/etc/fstab` mounts the disk as `run-media-system-hd.mount`, with `nofail`
  so boot continues without it. `ublue-os-media-automount` skips partitions
  that are already listed in fstab.
- `/etc/udev/rules.d/99-steamos-automount.rules` replaces the image copy. It
  matches upstream except that it skips this disk's UUID. The SteamOS script
  does not read fstab, so an fstab entry alone would not stop it.

After a Bazzite update, compare the override with the image copy:

```bash
diff /usr/lib/udev/rules.d/99-steamos-automount.rules /etc/udev/rules.d/99-steamos-automount.rules
```

## Install

This needs root, so stage the files and run the setup in an interactive SSH
session:

```bash
stage=$(tar -C bazzite/storage -cf - . | ssh bazzite 'd=$(mktemp -d /tmp/storage.XXXXXXXX) && tar -xf - -C "$d" && echo "$d"')
ssh -t bazzite "sudo bash $stage/setup.sh && rm -r $stage"
```

The script installs the udev override and appends the fstab line, backing up
`/etc/fstab` first. It is idempotent. If the disk is mounted somewhere else,
the script unmounts it and starts `run-media-system-hd.mount`. `umount`
refuses a busy filesystem, so the script stops instead of forcing it.

## Verify

```bash
findmnt /run/media/system/hd    # SOURCE must be /dev/sdb1
systemctl status run-media-system-hd.mount
```

User services that require the mount (`podman-restart`, `immich-start`,
`jellyfin`, `mediarium`) must be started again if they failed while the disk
was missing. See `bazzite/monitoring/README.md`.
