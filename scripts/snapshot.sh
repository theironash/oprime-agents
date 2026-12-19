#!/usr/bin/env bash
# Record the current working tree as a git tree object WITHOUT committing,
# touching the user's index, HEAD, refs, or stash.
#
# Usage: snapshot.sh <run-dir> <label>
#   Writes <run-dir>/snapshots/<label> containing the tree SHA and prints it.
#   Includes tracked + untracked (non-ignored) files. Excludes .agents/.
set -euo pipefail

[ $# -eq 2 ] || { echo "usage: snapshot.sh <run-dir> <label>" >&2; exit 2; }
run_dir=$(mkdir -p "$1" && cd "$1" && pwd); label=$2
case "$label" in *[!A-Za-z0-9._-]*|"") echo "bad label: $label" >&2; exit 2;; esac

root=$(git rev-parse --show-toplevel) || { echo "not in a git repo" >&2; exit 2; }
cd "$root"

tmp_index=$(mktemp "${TMPDIR:-/tmp}/agentkit-index.XXXXXX")
trap 'rm -f "$tmp_index"' EXIT

if git rev-parse --verify --quiet HEAD >/dev/null; then
  GIT_INDEX_FILE="$tmp_index" git read-tree HEAD
else
  GIT_INDEX_FILE="$tmp_index" git read-tree --empty
fi
GIT_INDEX_FILE="$tmp_index" git add -A -- . >/dev/null
GIT_INDEX_FILE="$tmp_index" git rm -r -q --cached --ignore-unmatch -- .agents >/dev/null
tree=$(GIT_INDEX_FILE="$tmp_index" git write-tree)

mkdir -p "$run_dir/snapshots"
printf '%s\n' "$tree" > "$run_dir/snapshots/$label"
echo "$tree"
