# CPU boost by power profile

`cpu_boost_sync.service` turns CPU boost off while the power profile is
`power-saver` or the machine runs on battery, and back on otherwise. It writes
`/sys/devices/system/cpu/cpufreq/boost`, so it applies to cpufreq drivers that
expose it (here `acpi-cpufreq` on the ThinkPad T495's Ryzen 5 PRO 3500U).

## Why

On this machine power-profiles-daemon runs with the `placeholder` driver:
switching profiles changes nothing on the CPU, which keeps boosting to 3.7 GHz
in `power-saver`. The baseline measured in 2026-12 showed the worst case is a
single thread at 3.5–3.7 GHz: about 10 W and 88 °C. Without boost the CPU stays
at or below its 2.1 GHz base clock.

Undervolting was ruled out: Zen+ mobile has no Curve Optimizer, and P-state
voltage edits through MSRs do not reach the firmware-managed boost range.

## How it works

`cpu_boost_sync` (installed to `/usr/local/bin`) runs as root and re-checks on:

- `PropertiesChanged` from power-profiles-daemon (`/net/hadess/PowerProfiles`);
- `PropertiesChanged` from UPower (`/org/freedesktop/UPower`, AC plugged/pulled);
- logind `PrepareForSleep` (before suspend and after resume).

The power source comes from `/sys/class/power_supply` (a `Mains` supply
offline); a machine without a mains supply never counts as on battery. When the
service stops, `cpu_boost_sync restore` turns boost back on.

## Install

```bash
sudo ./setup/cpu_boost/install.sh
```

## Check

```bash
systemctl status cpu_boost_sync.service
journalctl -u cpu_boost_sync.service -b       # one line per change: boost=0 (power-saver profile)
cat /sys/devices/system/cpu/cpufreq/boost     # 0 = off, 1 = on
powerprofilesctl set balanced                 # on AC: boost goes back to 1
```

## Remove

```bash
sudo ./setup/cpu_boost/install.sh --uninstall
```
