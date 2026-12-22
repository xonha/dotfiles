# Gamescope output and Sunshine

The Steam session on `bazzite` runs in gamescope, which drives one output at a
time. `10-gamescope-output.conf` makes it prefer the DisplayPort dummy plug
(`DP-3`), so Sunshine streams that display. HDMI stays blank while the dummy is
connected, and is the fallback when it is not.

## Deploy

```bash
ssh bazzite 'mkdir -p ~/.config/environment.d'
scp bazzite/gamescope/10-gamescope-output.conf bazzite:.config/environment.d/
# Closes any running game; SDDM logs back in by itself.
ssh bazzite 'systemctl --user stop gamescope-session-plus@ogui-steam.service'
```

To return to HDMI, delete the file on the host and stop the session again.

## Sunshine has no image

Sunshine comes from Homebrew and needs `cap_sys_admin` to capture the screen.
The capability belongs to the binary, so a new version does not have it. The
log (`~/.config/sunshine/sunshine.log`) then shows
`Failed to gain CAP_SYS_ADMIN`. Fix:

```bash
ssh -t bazzite 'sudo setcap cap_sys_admin+p "$(readlink -f /home/linuxbrew/.linuxbrew/opt/sunshine/bin/sunshine)" && systemctl --user restart app-dev.lizardbyte.app.Sunshine.service'
```
