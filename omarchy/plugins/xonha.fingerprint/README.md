# Fingerprint Readers widget

This local adaptation of [zimixin/omarchy-fingerprint](https://github.com/zimixin/omarchy-fingerprint)
keeps the bar/popup concept but uses the system `fprintd` instead of the
FPC 9201-only `fingerprint-ocv` session daemon. It shows the Internal Reader
and External Reader separately, with per-reader enrollment and
verification. The bar glyph is ``.

`omarchy/plugins.sh` installs `xonha.fingerprint` and copies the shared
`setup/fingerprint/fingerprint_device.py` helper into its `bin` directory.
Do not install the upstream plugin's PAM bridge or `fprintd-list` shadow:
Omarchy's native PAM setup already talks to the correct system daemon.

PAM selects the connected reader with the most enrolled prints. To prefer the
dongle when it is present and use Synaptics after unplugging it, enroll one
finger on Synaptics and two different fingers on the USB reader. Authentication
selection happens at the start of each PAM attempt, not mid-scan. Always keep
password authentication available.

## Managing fingers

Pick a reader (Tab), then a finger in the grid (arrows or `hjkl`); a check
marks the fingers enrolled on that reader. Each action opens a terminal:

- **Enroll** (`E`): record a finger that is not enrolled yet.
- **Verify** (`V`): check the selected finger once.
- **Improve** (`I`): delete the finger and enroll it again, asking for a
  different part of it at each stage, then report how many of 5 scans match.
  fprintd cannot add samples to an existing print, so stopping midway leaves
  the finger unenrolled.
- **Delete** (`X`): remove only the selected finger, after a confirmation.

Enrolling and deleting ask for authorization through polkit. The matching
threshold is left alone: loosening it would accept other people's fingers more
easily.
