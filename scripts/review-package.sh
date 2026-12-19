#!/usr/bin/env bash
# Build a review package (one file) for a task: stat + full diff (-U10) between
# two snapshots, limited to the task's owned paths, plus an ownership check.
#
# Usage: review-package.sh <run-dir> <from-label> <to-label> <out-file> <owned-path>...
#   owned-path may be a file, a directory, or a glob (e.g. 'lib/payroll/**').
# Exit 3 if the range is empty for the owned paths.
set -euo pipefail

[ $# -ge 5 ] || { echo "usage: review-package.sh <run-dir> <from> <to> <out-file> <owned-path>..." >&2; exit 2; }
run_dir=$(cd "$1" && pwd); from_label=$2; to_label=$3; shift 3
mkdir -p "$(dirname "$1")"; out="$(cd "$(dirname "$1")" && pwd)/$(basename "$1")"; shift

root=$(git rev-parse --show-toplevel); cd "$root"
from=$(cat "$run_dir/snapshots/$from_label") || { echo "missing snapshot $from_label" >&2; exit 2; }
to=$(cat "$run_dir/snapshots/$to_label") || { echo "missing snapshot $to_label" >&2; exit 2; }

specs=()
for p in "$@"; do specs+=(":(glob)$p"); done

changed_owned=$(git diff --name-only "$from" "$to" -- "${specs[@]}")
changed_all=$(git diff --name-only "$from" "$to")
outside=$(comm -13 <(printf '%s\n' "$changed_owned" | sort -u) <(printf '%s\n' "$changed_all" | sort -u) | sed '/^$/d' || true)

mkdir -p "$(dirname "$out")"
if command -v sha256sum >/dev/null; then sha() { sha256sum; }; else sha() { shasum -a 256; }; fi
body_sha=$(git diff -U10 "$from" "$to" -- "${specs[@]}" | sha | cut -d' ' -f1)
{
  echo "# Review package: $from_label..$to_label"
  echo
  echo "From-tree: $from"
  echo "To-tree: $to"
  echo "Owned paths: $*"
  echo "Package-SHA256: $body_sha"
  echo
  echo "## Files changed (owned)"
  git diff --stat "$from" "$to" -- "${specs[@]}"
  echo
  echo "## Changed outside owned paths in this range"
  echo "(other parallel tasks may legitimately appear here; the orchestrator checks them against the plan)"
  if [ -n "$outside" ]; then printf '%s\n' "$outside"; else echo "none"; fi
  echo
  echo "## Diff"
  git diff -U10 "$from" "$to" -- "${specs[@]}"
} > "$out"

if [ -z "$changed_owned" ]; then
  echo "empty diff for owned paths: $from_label..$to_label (wrote $out)" >&2
  exit 3
fi
echo "wrote $out: $(printf '%s\n' "$changed_owned" | wc -l | tr -d ' ') file(s), $(wc -c < "$out" | tr -d ' ') bytes"
