#!/usr/bin/env bash
# Starts the official Metrolist nightly (AUR metrolist-desktop-nightly-bin) on
# Omarchy.
#
# Metrolist exits at startup on Omarchy: it rejects an /etc/os-release whose ID
# or ID_LIKE is omarchy, and any omarchy-version file in /usr/bin,
# /usr/share/omarchy/bin, ~/.local/share/omarchy/bin or $OMARCHY_PATH/bin
# (isOmarchy() in desktopApp/.../utils/DesktopPlatformSupport.kt). This runs it
# in a bubblewrap mount namespace where /etc/os-release is Arch's and those
# files are /dev/null. Nothing changes outside the app's process tree.
set -euo pipefail

app=${METROLIST_BIN:-/opt/metrolist-desktop-nightly-bin/bin/Metrolist}
cache=${XDG_CACHE_HOME:-$HOME/.cache}/metrolist-nightly

if [[ ! -x $app ]]; then
	echo "metrolist: $app not found; install metrolist-desktop-nightly-bin" >&2
	exit 1
fi

mkdir -p "$cache"
os_release=$cache/os-release
if [[ ! -f $os_release ]]; then
	printf '%s\n' 'NAME="Arch Linux"' 'PRETTY_NAME="Arch Linux"' 'ID=arch' 'BUILD_ID=rolling' \
		'HOME_URL="https://archlinux.org/"' 'LOGO=archlinux-logo' >"$os_release"
fi

# bwrap refuses symlink targets and creates missing targets on the real disk,
# so bind only over files that exist, at their resolved paths.
args=(--dev-bind / / --ro-bind "$os_release" "$(readlink -f /etc/os-release)")
declare -A hidden=()
for marker in /usr/bin/omarchy-version /usr/share/omarchy/bin/omarchy-version \
	"$HOME/.local/share/omarchy/bin/omarchy-version" \
	${OMARCHY_PATH:+"$OMARCHY_PATH/bin/omarchy-version"}; do
	[[ -e $marker ]] || continue
	marker=$(readlink -f "$marker")
	[[ -n ${hidden[$marker]:-} ]] && continue
	hidden[$marker]=1
	args+=(--ro-bind /dev/null "$marker")
done

exec bwrap "${args[@]}" -- "$app" "$@"
