# Xonha Bar

`bash omarchy/plugins.sh --xonha-bar-only` builds the clone from the installed
`omarchy.bar` (patch based on Omarchy 4.6.0-1). It leaves `shell.json` alone:
`bar.id` selects `xonha.bar`, and `bar.transparencyToggle: false` disables
double-click background cycling without changing the configured background.

If an Omarchy update breaks the patch, the installer stops without replacing
the installed clone. Review `../../patches/xonha_bar.patch` against the new
bundle. On replacement, the installer prints the path of the previous tree;
swap it back with `mv -T --exchange --no-copy BACKUP_PATH
~/.config/omarchy/plugins/xonha.bar`.
