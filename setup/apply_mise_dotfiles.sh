#!/usr/bin/env bash
# Apply the dotfiles declared in mise.toml, plus what mise cannot declare
# statically:
#
# - one link per direct child of ai/skills and omarchy/themes, so tracked and
#   local skills or themes appear next to those other tools install;
# - the same for private/ai/skills, an optional private checkout kept outside
#   this public repository, linked into ai/skills (listed in .git/info/exclude
#   instead of .gitignore) and into ~/.agents/skills where that is separate;
# - the AI directories, skipped where ~/.claude or ~/.agents already link to
#   ai/ as a whole (mise would see the source itself as a conflict);
# - real systemd drop-in directories;
# - with --backup-conflicts, moving conflicting files to
#   ~/.local/state/dotfiles-backups/<timestamp> before applying.
#
# Usage: apply_mise_dotfiles.sh [apply|status|diff] [--backup-conflicts] [mise flags]
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
command=apply
case ${1:-} in apply | status | diff) command=$1 && shift ;; esac
backup=0 dry_run=0
args=()
for arg in "$@"; do
  case $arg in
    --backup-conflicts) backup=1 ;;
    -n | --dry-run) dry_run=1 && args+=("$arg") ;;
    *) args+=("$arg") ;;
  esac
done

generated="$(mktemp --suffix=.toml)"
trap 'rm -f "$generated"' EXIT

# Where a path lives, following its parents but not the path itself.
physical() { printf '%s/%s' "$(realpath -m -- "$(dirname -- "$1")")" "${1##*/}"; }
toml_string() { local s=${1//\\/\\\\}; printf '"%s"' "${s//\"/\\\"}"; }
declare -A linked=()
link() {
  [[ $(physical "$1") == "$(physical "$2")" ]] && return
  local target
  target=$(physical "$1")
  # The first source declared for a target wins.
  [[ -n ${linked[$target]:-} ]] && return
  linked[$target]=1
  printf '%s = { source = %s }\n' "$(toml_string "~/${1#"$HOME"/}")" "$(toml_string "$2")"
}
link_children() {
  local child
  for child in "$1"/*; do
    # Skills that link to Omarchy's own (ai/skills/omarchy) exist only there.
    [[ -e $child ]] || continue
    link "$2/${child##*/}" "$child"
  done
}

# A skill moved to the private checkout can leave its public directory behind
# with only ignored bytecode, which would block the private link.
if [[ $command == apply ]] && ((!dry_run)) && [[ -d $root/private/ai/skills ]]; then
  for skill in "$root"/private/ai/skills/*/; do
    [[ -d $skill ]] || continue
    leftover="$root/ai/skills/$(basename -- "$skill")"
    [[ -d $leftover && ! -L $leftover ]] || continue
    if [[ -z $(find "$leftover" -type f ! -path '*/__pycache__/*' -print -quit) ]]; then
      rm -rf -- "$leftover"
    fi
  done
fi

shopt -s nullglob dotglob
{
  echo '[dotfiles]'
  # Omarchy keeps its tools in the user config; elsewhere /etc/mise owns them
  # and a user config listing uninstalled tools would only warn.
  [[ -d /usr/share/omarchy ]] && link "$HOME/.config/mise/config.toml" "$root/config/mise/config.toml"
  link "$HOME/.claude/skills" "$root/ai/skills"
  link "$HOME/.claude/AGENTS.md" "$root/ai/AGENTS.md"
  link "$HOME/.agents/agents" "$root/ai/agents"
  # Private skills come first so they win over a leftover public directory.
  # They also go into ai/skills itself, for hosts where ~/.claude/skills
  # links to it.
  link_children "$root/private/ai/skills" "$root/ai/skills"
  link_children "$root/private/ai/skills" "$HOME/.agents/skills"
  link_children "$root/ai/skills" "$HOME/.agents/skills"
  link_children "$root/omarchy/themes" "$HOME/.config/omarchy/themes"
} >"$generated"
shopt -u nullglob dotglob

# The generated file replaces the global mise config for this run only, so
# the user's own mise configuration is neither read nor changed.
run_mise() {
  MISE_GLOBAL_CONFIG_FILE="$generated" MISE_TRUSTED_CONFIG_PATHS="$root" \
    mise -C "$root" dot "$@"
}

backup_conflicts() {
  local output target parent backup_dir
  local -a broken=() conflicts=()
  backup_dir="$HOME/.local/state/dotfiles-backups/$(date +%Y%m%d-%H%M%S-%N)"
  # A broken directory link left by an older layout (~/.config/pipewire ->
  # ../Dotfiles/.config/pipewire) is no conflict to mise, but blocks every
  # link beneath it.
  while IFS= read -r target; do
    parent=$(dirname -- "${target/#\~/$HOME}")
    while [[ $parent == "$HOME"/* ]]; do
      [[ -L $parent && ! -e $parent ]] && broken+=("$parent")
      parent=$(dirname -- "$parent")
    done
  done < <(run_mise status --json | python3 -c 'import json, sys; [print(f["target"]) for f in json.load(sys.stdin)["files"]]')
  move_to_backup "$backup_dir" "${broken[@]}" || return
  # mise lists every path it refuses to replace.
  output="$(run_mise apply --dry-run 2>&1)" && return 0
  mapfile -t conflicts < <(sed -n '/refusing to overwrite existing files/,/^[^ ]/s/^  //p' <<<"$output")
  if ((${#conflicts[@]} == 0)); then
    printf '%s\n' "$output" >&2
    return 1
  fi
  move_to_backup "$backup_dir" "${conflicts[@]}"
}

move_to_backup() {
  local backup_dir=$1 target location destination
  shift
  for target in "$@"; do
    target=${target/#\~/$HOME}
    [[ -e $target || -L $target ]] || continue # already moved
    location="$(physical "$target")"
    if [[ $target != "$HOME"/* || $location == "$root" || $location == "$root"/* ]]; then
      printf 'Refusing to move %s; resolve this conflict manually.\n' "$target" >&2
      return 1
    fi
    destination="$backup_dir/${target#"$HOME"/}"
    [[ -d $backup_dir ]] || printf 'Backing up existing dotfiles to %s\n' "$backup_dir"
    mkdir -p -- "$(dirname -- "$destination")"
    mv -- "$target" "$destination"
  done
}

if [[ $command == apply ]] && ((!dry_run)); then
  # Keep private skill links out of the public repository without naming
  # them in the tracked .gitignore.
  if [[ -d $root/private/ai/skills ]]; then
    exclude="$(git -C "$root" rev-parse --path-format=absolute --git-path info/exclude)"
    mkdir -p -- "$(dirname -- "$exclude")"
    touch -- "$exclude"
    for skill in "$root"/private/ai/skills/*/; do
      [[ -d $skill ]] || continue
      skill=$(basename -- "$skill")
      grep -qxF "/ai/skills/$skill" "$exclude" || printf '/ai/skills/%s\n' "$skill" >>"$exclude"
    done
  fi

  # systemd silently ignores a drop-in directory that is a symlink, so each
  # *.d directory under config/systemd must exist as a real directory and
  # only the files inside it may be links.
  if [[ -d $root/config/systemd ]]; then
    while IFS= read -r -d '' dir; do
      mkdir -p -- "$HOME/.config/systemd/${dir#"$root/config/systemd/"}"
    done < <(find "$root/config/systemd" -type d -name '*.d' -print0)
  fi
  ((backup)) && backup_conflicts
fi

run_mise "$command" "${args[@]}"
