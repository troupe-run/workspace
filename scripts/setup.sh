#!/usr/bin/env bash
# Set up the troupe workspace on this machine. Safe to run again: every step checks first and only adds
# what's missing. It never changes, moves or deletes an existing clone.
#
#   scripts/setup.sh           set up
#   scripts/setup.sh --check   report what's missing, change nothing
#
# Steps:
#   1. Clone each repository in orchestra.json's github.repos into the workspace, if it isn't there. Its folder
#      is github.folders' entry for it, or the repository's own name.
#   2. Make the troupe-run plugins available, but switched on only where a folder's own settings switch them
#      on: installed at user scope, then disabled at user scope. Each troupe-run repository's
#      .claude/settings.json (and this workspace's) enables them, and project settings take precedence over
#      user settings, so they load there and in those repositories' worktrees, and nowhere else.
#
# Registering the repositories with Orca is a later step, not done here.

set -euo pipefail

check=false
case "${1:-}" in
  "") ;;
  --check) check=true ;;
  *) echo "usage: scripts/setup.sh [--check]" >&2; exit 2 ;;
esac

workspace="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
config="$workspace/orchestra.json"
marketplace="troupe-run"
marketplace_repo="troupe-run/claude-plugins"
plugins=(troupe-coordination troupe-decisions troupe-rules)

missing=0
note() { printf '%s\n' "$*"; }
todo() { printf 'missing: %s\n' "$*"; missing=$((missing + 1)); }

for tool in git jq claude; do
  command -v "$tool" >/dev/null || { echo "setup: $tool isn't on PATH; install it and run again" >&2; exit 1; }
done
[ -f "$config" ] || { echo "setup: $config not found" >&2; exit 1; }

org="$(jq -er '.github.org' "$config")"

# Each repository and the folder it's cloned into, tab-separated. A malformed github.folders is an error, never
# skipped, so a typo can't put a clone somewhere unexpected.
clones="$(jq -er '
  .github as $g
  | (if $g | has("folders") then $g.folders else {} end) as $folders
  | if ($folders | type) != "object" then error("github.folders must be an object of repository: folder") else . end
  | ($folders | keys - $g.repos) as $unknown
  | if $unknown != [] then error("github.folders names \($unknown | join(", ")), not in github.repos") else . end
  | [$g.repos[] as $r | {repo: $r, folder: (if $folders | has($r) then $folders[$r] else $r end)}]
  | map(if (.folder | type) == "string" and (.folder | test("^[A-Za-z0-9_-][A-Za-z0-9._-]*$")) then .
        else error("\(.repo) has the folder \(.folder | tojson); in github.folders, give it a single name that starts with no dot") end)
  | if (map(.folder | ascii_downcase) | unique | length) != length
    then error("two repositories share a folder; give each its own in github.folders") else . end
  | .[] | "\(.repo)\t\(.folder)"
' "$config")" || { echo "setup: fix github.repos or github.folders in $config" >&2; exit 1; }

# 1. Clones.
while IFS=$'\t' read -r repo folder; do
  dir="$workspace/$folder"
  url="git@github.com:$org/$repo.git"
  # A clone in a folder this repository could track would mix the two repositories' files.
  if ! git -C "$workspace" check-ignore -q "$folder/"; then
    echo "setup: $folder/ (for $repo) isn't ignored by $workspace/.gitignore; choose another in github.folders" >&2
    exit 1
  fi
  if [ "$folder" != "$repo" ] && [ -e "$workspace/$repo/.git" ]; then
    echo "setup: $repo is still cloned at $workspace/$repo; move it: mv '$workspace/$repo' '$dir'" >&2
    exit 1
  fi
  if [ -d "$dir/.git" ]; then
    remote="$(git -C "$dir" remote get-url origin 2>/dev/null || true)"
    case "$remote" in
      "$url" | "https://github.com/$org/$repo.git" | "https://github.com/$org/$repo") remote_ok=true ;;
      *) remote_ok=false ;;
    esac
    if ! $remote_ok; then
      echo "setup: $dir exists but its origin is '$remote', not $url; fix it by hand" >&2
      exit 1
    fi
    note "ok: $repo cloned at $folder/ ($(git -C "$dir" branch --show-current || echo detached))"
  elif [ -e "$dir" ]; then
    echo "setup: $dir exists but isn't a git clone; move it aside and run again" >&2
    exit 1
  elif $check; then
    todo "clone of $url at $dir"
  else
    note "cloning $url"
    git clone --quiet "$url" "$dir"
  fi
done <<<"$clones"

# 2. Plugins.
if claude plugin marketplace list --json | jq -e --arg m "$marketplace" 'any(.[]; .name == $m)' >/dev/null; then
  note "ok: marketplace $marketplace known"
elif $check; then
  todo "marketplace $marketplace ($marketplace_repo)"
else
  note "adding marketplace $marketplace_repo"
  claude plugin marketplace add "$marketplace_repo"
fi

user_settings="${CLAUDE_CONFIG_DIR:-$HOME/.claude}/settings.json"
installed="$(claude plugin list --json)"
for name in "${plugins[@]}"; do
  id="$name@$marketplace"
  if jq -e --arg id "$id" 'any(.[]; .id == $id and .scope == "user")' <<<"$installed" >/dev/null; then
    note "ok: $id installed at user scope"
  elif $check; then
    todo "$id installed at user scope"
  else
    note "installing $id at user scope"
    claude plugin install "$id" --scope user
  fi

  state="$(jq -r --arg id "$id" 'if (.enabledPlugins // {} | has($id)) then .enabledPlugins[$id] | tostring else "unset" end' "$user_settings" 2>/dev/null || echo unset)"
  if [ "$state" = "false" ]; then
    note "ok: $id off at user scope (repositories switch it on)"
  elif $check; then
    todo "$id disabled at user scope (it's '$state')"
  else
    note "disabling $id at user scope"
    claude plugin disable "$id" --scope user
  fi
done

if $check; then
  if [ "$missing" -gt 0 ]; then
    echo "$missing missing; run scripts/setup.sh to add them"
    exit 1
  fi
  echo "workspace set up"
else
  echo "done; scripts/setup.sh --check confirms"
fi
