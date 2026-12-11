#!/usr/bin/env bash
# Link each project skill into its project and hide the links from that project's git.
set -euo pipefail
src="$(cd "$(dirname "$0")" && pwd)"
declare -A targets=([metrolist]="$HOME/Projects/metrolist" [plunz]="$HOME/Plunz")
for name in "${!targets[@]}"; do
  repo="${targets[$name]}"
  [[ -d "$repo/.git" ]] || { echo "skip $name: $repo is not a checkout"; continue; }
  for dir in .claude/skills .agents/skills; do
    mkdir -p "$repo/$dir"
    ln -sfn "$src/$name" "$repo/$dir/$name"
    grep -qxF "/$dir/$name" "$repo/.git/info/exclude" || echo "/$dir/$name" >> "$repo/.git/info/exclude"
  done
  echo "linked $name -> $repo"
done
