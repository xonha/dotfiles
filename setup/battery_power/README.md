# Battery-only power savings

Two settings that only act off the charger, so docked use on AC is unchanged:

- **PCI runtime power management.** `90_pci_runtime_pm.rules` runs
  `pci_runtime_pm battery` when a mains supply goes offline: every PCI device
  still at `power/control=on` is set to `auto`, so it can suspend while idle.
  The previous value is saved in `/run/pci_runtime_pm/<bdf>` and put back by
  `pci_runtime_pm ac` when the charger returns. Devices bound to `amdgpu`,
  `radeon`, `nouveau`, `mei_me` or `xhci_hcd` are left alone, as TLP does by
  default.
- **Panel power savings (ABM).** power-profiles-daemon's `amdgpu_panel_power`
  action turns on adaptive backlight on the internal eDP panel on battery, at a
  level the daemon picks from the active profile. It may shift colors slightly
  and does nothing on external monitors.

Not measured: the gains were not benchmarked, because that would mean leaving
the dock. Expect a fraction of a watt to about 2 W on battery.

Wi-Fi power save is deliberately not here: Omarchy manages it
(`omarchy-network-wifi-powersave`) and keeps it off for radios outside its
verified list, which includes this T495's Intel AC 9260.

## Install

```bash
sudo ./setup/battery_power/install.sh
```

## Check

```bash
ls /run/pci_runtime_pm/                       # saved values exist only while on battery
grep -l auto /sys/bus/pci/devices/*/power/control | wc -l
powerprofilesctl list-actions                 # amdgpu_panel_power: Enabled: True
cat /sys/class/drm/card*-eDP-*/amdgpu/panel_power_savings
```

If a device misbehaves on battery (dock, Ethernet, fingerprint reader), add its
driver to `skip_drivers` in `pci_runtime_pm` and reinstall.

## Remove

```bash
sudo ./setup/battery_power/install.sh --uninstall
```
