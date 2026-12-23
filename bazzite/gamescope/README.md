# Gamescope output and Sunshine

The Steam session on `bazzite` runs in gamescope, which drives one output at a
time, and Sunshine streams that output. `10-gamescope-output.conf` makes it
prefer `HDMI-A-1`, with the DisplayPort dummy plug as the fallback.

`SCREEN_WIDTH` and `SCREEN_HEIGHT` in the same file fix the output at 1080p.
Without them gamescope can pick the TV's preferred mode, 4K, and Steam Remote
Play then shows only the top-left quarter of the screen.

The output runs at 60 Hz. The TV's EDID, read on 2026-12-22, lists nothing above
60 Hz, although a 1080p 120 Hz mode was used before. The DisplayPort dummy also
only gets 60 Hz at 1080p. Check what the TV offers with:

```bash
ssh bazzite 'cat ~/.config/gamescope/edid.bin.modes'
```

`50-composite-force.lua` makes gamescope compose everything into one hardware
plane. Sunshine captures a single plane, so without it Moonlight shows a black
screen and `sunshine.log` repeats `Couldn't get drm fb for plane [0]`. The
script enables it again whenever it is turned off, which happens while the
session starts.

## Deploy

```bash
ssh bazzite 'mkdir -p ~/.config/environment.d ~/.config/gamescope/scripts'
scp bazzite/gamescope/10-gamescope-output.conf bazzite:.config/environment.d/
scp bazzite/gamescope/50-composite-force.lua bazzite:.config/gamescope/scripts/
# Closes any running game; SDDM logs back in by itself.
ssh bazzite 'systemctl --user stop gamescope-session-plus@ogui-steam.service'
```

To use another output, change `OUTPUT_CONNECTOR`, copy the file and stop the
session again.

## Sunshine has no image

Sunshine comes from Homebrew and needs `cap_sys_admin` to capture the screen.
The capability belongs to the binary, so a new version does not have it. The
log (`~/.config/sunshine/sunshine.log`) then shows
`Failed to gain CAP_SYS_ADMIN`. Fix:

```bash
ssh -t bazzite 'sudo setcap cap_sys_admin+p "$(readlink -f /home/linuxbrew/.linuxbrew/opt/sunshine/bin/sunshine)" && systemctl --user restart app-dev.lizardbyte.app.Sunshine.service'
```
