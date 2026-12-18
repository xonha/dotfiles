#!/usr/bin/env bash
# Starts the official Metrolist desktop app (AUR metrolist-desktop-bin) on Omarchy.
#
# Metrolist exits at startup on Omarchy: it rejects an /etc/os-release whose ID
# or ID_LIKE is omarchy, and any omarchy-version file in /usr/bin,
# /usr/share/omarchy/bin, ~/.local/share/omarchy/bin or $OMARCHY_PATH/bin
# (isOmarchy() in desktopApp/.../utils/DesktopPlatformSupport.kt). This runs it
# in a bubblewrap mount namespace where /etc/os-release is Arch's and those
# files are /dev/null. Nothing changes outside the app's process tree.
#
# FUSE cannot mount inside that namespace, so the AppImage is extracted once
# into the cache, and again when the package replaces it.
set -euo pipefail

appimage=${METROLIST_APPIMAGE:-/opt/metrolist-desktop-bin/metrolist.AppImage}
cache=${XDG_CACHE_HOME:-$HOME/.cache}/metrolist-official

if [[ ! -x $appimage ]]; then
	echo "metrolist: $appimage not found; install metrolist-desktop-bin" >&2
	exit 1
fi

mkdir -p "$cache"
root=$cache/$(stat -c '%s-%Y' "$appimage")

if [[ ! -x $root/AppRun ]]; then
	exec 9>"$cache/.lock"
	flock 9
	if [[ ! -x $root/AppRun ]]; then
		staging=$(mktemp -d "$cache/.extract.XXXXXX")
		(cd "$staging" && "$appimage" --appimage-extract >/dev/null)
		# Drop older extractions, unless a running Metrolist still uses one.
		if ! pgrep -f -- "$cache/" >/dev/null; then
			find "$cache" -mindepth 1 -maxdepth 1 -type d ! -path "$staging" -exec rm -rf -- {} +
		fi
		mv "$staging/squashfs-root" "$root"
		rmdir "$staging"
	fi
	exec 9>&-
fi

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

# Without APPIMAGE, AppRun skips installing its own desktop entry.
exec bwrap "${args[@]}" --unsetenv APPIMAGE --unsetenv APPDIR -- "$root/AppRun" "$@"
