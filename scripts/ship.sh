#!/usr/bin/env bash
# The only path to commit + push. Hard gate:
#   1. ledger.sh verify must pass
#   2. verify_reviews.py must pass: OpenCode's own session records prove a real
#      reviewer (model from kit.config.json, default claude-agent/sonnet) read the exact diff of every change and approved it
#   3. the working tree must be identical to the FINAL snapshot (nothing changed after verification)
#   4. stages ONLY files changed between S0 and FINAL, commits with the given message, pushes
#
# Usage: ship.sh <run-dir> <commit-message-file> [--no-push] [--accept T1,T3]
#   --accept: tasks the user agreed to ship with open findings (visible in the approval prompt)
set -euo pipefail

[ $# -ge 2 ] || { echo "usage: ship.sh <run-dir> <commit-message-file> [--no-push] [--accept T1,T3]" >&2; exit 2; }
run_dir=$(cd "$1" && pwd); msg=$2; shift 2; push=1; accept=""
while [ $# -gt 0 ]; do
  case "$1" in
    --no-push) push=0;;
    --accept) accept=${2:?--accept needs T1,T2}; shift;;
    *) echo "unknown option $1" >&2; exit 2;;
  esac; shift
done
here=$(cd "$(dirname "$0")" && pwd)
root=$(git rev-parse --show-toplevel); cd "$root"

[ -s "$msg" ] || { echo "REFUSED: commit message file is empty or missing: $msg" >&2; exit 1; }
"$here/ledger.sh" verify "$run_dir" || { echo "REFUSED: ledger verify failed (see BLOCK lines above)" >&2; exit 1; }
vargs=("$root" "$run_dir"); [ -n "$accept" ] && vargs+=(--accept "$accept")
python3 -I "$here/verify_reviews.py" "${vargs[@]}" || { echo "REFUSED: Sonnet review records do not cover this change (see BLOCK lines above)" >&2; exit 1; }

for s in S0 FINAL; do [ -s "$run_dir/snapshots/$s" ] || { echo "REFUSED: missing snapshot $s" >&2; exit 1; }; done
s0=$(cat "$run_dir/snapshots/S0"); final=$(cat "$run_dir/snapshots/FINAL")
now_tree=$("$here/snapshot.sh" "$run_dir" SHIPCHECK)
[ "$now_tree" = "$final" ] || { echo "REFUSED: working tree changed after the FINAL snapshot. Re-run final tests and take a new FINAL snapshot." >&2; git diff --stat "$final" "$now_tree" >&2; exit 1; }

branch=$(git symbolic-ref --quiet --short HEAD) || { echo "REFUSED: detached HEAD" >&2; exit 1; }
files=()
while IFS= read -r f; do [ -n "$f" ] && files+=("$f"); done < <(git diff --name-only "$s0" "$final")
[ ${#files[@]} -gt 0 ] || { echo "REFUSED: no changes between S0 and FINAL" >&2; exit 1; }

# Files that already had uncommitted user edits at S0 would get those edits committed too.
if git rev-parse --verify --quiet HEAD >/dev/null; then
  predirty=$(comm -12 <(git diff --name-only HEAD "$s0" | sort -u) <(printf '%s\n' "${files[@]}" | sort -u) | sed '/^$/d' || true)
  [ -z "$predirty" ] || { echo "REFUSED: these files had your own uncommitted edits before the run started; commit them yourself:" >&2; echo "$predirty" >&2; exit 1; }
fi

already=$(git diff --cached --name-only)
[ -z "$already" ] || { echo "REFUSED: index already has staged changes not made by this run:" >&2; echo "$already" >&2; exit 1; }

git add -A -- "${files[@]}"
git commit -q -F "$msg"
sha=$(git rev-parse --short HEAD)
echo "COMMITTED $sha on $branch (${#files[@]} file(s))"
printf '%s\tSHIPPED\t%s\t%s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$sha" "$branch" >> "$run_dir/events.tsv"

if [ $push -eq 1 ]; then
  if git rev-parse --abbrev-ref --symbolic-full-name '@{u}' >/dev/null 2>&1; then git push -q; else git push -q -u origin "$branch"; fi
  echo "PUSHED $branch"
else
  echo "NOT PUSHED (--no-push)"
fi
