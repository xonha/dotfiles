# Setup Notes

## Structure

The root of `setup/` holds the generic bootstrap modules. The Bazzite host
services live in `bazzite/<service>/`, with installer, artifacts and runbook
(`README.md`) side by side. `bazzite/setup.sh` orchestrates them over SSH from
a client with this repository.

Nothing in `setup/` is applied as a dotfile. The Bazzite Quadlets are copied
to the user's unit directory by the remote setup, without requiring mise on the host.

| File | Responsibility |
|---|---|
| `yay.sh` | Installs yay idempotently for standalone use or as a prerequisite of the stages that use the AUR. |
| `rtk.sh` | Installs the global RTK integrations for Claude Code and OpenCode. |
| `pkg_server.sh` | CLI catalog common to Omarchy, Lab and other Arch machines; installs packages from `extra` and `AUR` and the system Node (mise) outside Omarchy. |
| `mise_tools.sh` | Runs `mise install` with the versioned global config (`config/mise/config.toml`): go, ruby, rust, node, bun, rtk, lazypodman and the other Omarchy tools. |
| `dotfiles.sh` | Applies the dotfiles from `mise.toml` via `apply_mise_dotfiles.sh` and configures the Git remote. |
| `bash.sh` | Configures Bash as the login shell after validating `/etc/shells`. |
| `pkg_client.sh` | Catalog of apps, monitor tools and services for any Arch-based client. |
| `claude_chrome_brave.sh` | Copies the Claude in Chrome native messaging manifest that Claude Code generates into the Brave Origin profiles, which Claude Code does not cover. |
| `bitwarden_brave.sh` | Copies the native messaging manifest that Bitwarden desktop generates into the Brave Origin profiles, so the extension can unlock through the desktop app. |
| `services.sh` | Enables the available system services. |
| `udev/usbc_wakeup.sh` | Installs the udev rule for wake from the external keyboard on this ThinkPad. |
| `cpu_boost/install.sh` | Installs `cpu_boost_sync.service`, which turns CPU boost off in `power-saver` or on battery ([runbook](cpu_boost/README.md)). |
| `battery_power/install.sh` | On battery only: PCI runtime power management and adaptive panel backlight ([runbook](battery_power/README.md)). |
| `_shared.sh` | Helper functions used by the stages. |

`pkg_server.sh` and `pkg_client.sh` declare the shared package
catalogs of this directory. The Lab uses the first in the build of
`bazzite/lab/Dockerfile`; the image's prerequisites live in the
Dockerfile itself. `bazzite/lab/setup.sh` builds the image and restarts the Lab service.

The `add` command checks the official repositories before the mise registry.
When a name is not in the official repositories but exists in mise, it offers
mise before falling back to yay/AUR. Mise tools are written by `mise use -g` to
`config/mise/config.toml` (linked to `~/.config/mise/config.toml` on Omarchy),
so they show up in `git diff` for review, with no automatic commit.
To pass options directly to yay, use `add` with the desired options.

## Login shell safety

`setup/bash.sh` runs after the common packages and dotfiles are installed. It
configures Bash as the login shell only after confirming that `command -v bash`
returns an executable and that the exact path is present in `/etc/shells`.
The step then verifies the resulting passwd entry. This prevents PAM's
`pam_shells.so` from rejecting login if a distribution-provided shell (such as
Fish) is later removed.

## Wake from Suspend via Keyboard (ThinkPad)

By default, the ThinkPad only wakes from `systemctl suspend` via the power button.
This documents how to enable wakeup from the internal keyboard and an external USB keyboard.

For the Corne keyboard connected through the USB-C hub on this machine, run
`sudo ./setup/udev/usbc_wakeup.sh`. The versioned udev rule enables wake for the
USB root hub, the two hub stages, the Corne keyboard, and the Logitech receiver.
It applies to connected devices immediately and to future connections after a
reboot. Test with the lid closed and wake the laptop from the external keyboard.

### Why it happens

The internal keyboard (`i8042/serio0`) and USB devices have their `power/wakeup` attribute
set to `disabled` by default. The ACPI wakeup table (`/proc/acpi/wakeup`) may show `XHC0`/`XHC1`
as enabled, but that alone is not enough — the individual device nodes must also be enabled.

### Diagnose

Check current wakeup state:

```bash
# Internal keyboard
cat /sys/devices/platform/i8042/serio0/power/wakeup

# USB devices (find your keyboard)
for dev in /sys/bus/usb/devices/*/; do
  name=$(cat "$dev/product" 2>/dev/null || echo "N/A")
  wakeup=$(cat "$dev/power/wakeup" 2>/dev/null || echo "N/A")
  echo "$(basename $dev) | $name | wakeup=$wakeup"
done

# ACPI wakeup table
cat /proc/acpi/wakeup
```

### Test immediately (lost on reboot)

```bash
echo enabled | sudo tee /sys/devices/platform/i8042/serio0/power/wakeup

# Replace <port> with the port your keyboard is on (from the loop above, e.g. 1-3, 2-1)
echo enabled | sudo tee /sys/bus/usb/devices/<port>/power/wakeup
```

Then test with `systemctl suspend` and wake with a keypress.

### Make it persistent (udev rules)

Create `/etc/udev/rules.d/90-wakeup-keyboard.rules`:

```
# Internal ThinkPad keyboard (i8042)
KERNEL=="serio0", SUBSYSTEM=="serio", ATTR{power/wakeup}="enabled"

# External USB keyboard matched by vendor/product ID
# Replace idVendor and idProduct with your keyboard's values
# (check with: cat /sys/bus/usb/devices/<port>/idVendor)
# Using vendor/product ID is preferred over port number since the port can change between reboots.
ACTION=="add", SUBSYSTEM=="usb", ATTR{idVendor}=="1d50", ATTR{idProduct}=="615e", ATTR{power/wakeup}="enabled"
```

Reload udev rules without rebooting:

```bash
sudo udevadm control --reload-rules
sudo udevadm trigger
```

### Optional: wake on lid open

The lid (`PNP0C0D`) is also disabled by default. To enable it:

```bash
# Test immediately
echo enabled | sudo tee /sys/devices/platform/PNP0C0D:00/power/wakeup

# Persistent (add to the udev rules file above)
ACTION=="add", SUBSYSTEM=="platform", KERNEL=="PNP0C0D:00", ATTR{power/wakeup}="enabled"
```
