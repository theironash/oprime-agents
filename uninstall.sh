#!/usr/bin/env bash
# Remove the kit's symlinks from the OpenCode config directory.
# Leaves opencode.jsonc, the global git ignore line, and project files untouched (prints what to clean manually).
set -euo pipefail

DRY=0; [ "${1:-}" = "--dry-run" ] && DRY=1
KIT_DIR=$(cd "$(dirname "$0")" && pwd)
CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}/opencode"
run() { if [ $DRY -eq 1 ]; then echo "[dry-run] $*"; else "$@"; fi; }

for p in "$CONFIG"/agents/*.md; do
  [ -f "$p" ] && [ ! -L "$p" ] && grep -qE '^# (oprime-agents|agent-prime-kit|agent-kit):rendered' "$p" && { run rm "$p"; echo "removed $p"; }
done
for p in "$CONFIG/kit" "$CONFIG"/agents/*.md "$CONFIG"/commands/*.md "$CONFIG"/skills/*; do
  [ -L "$p" ] || continue
  t=$(readlink "$p")
  case "$t" in "$KIT_DIR"|"$KIT_DIR"/*) run rm "$p"; echo "removed $p";; esac
done
echo
echo "Manual cleanup if wanted:"
echo "  - remove \"default_agent\": \"orchestrator\" from $CONFIG/opencode.jsonc"
echo "  - remove the '.agents/' line from your global git ignore"
echo "  - delete .ai-agents.jsonc / .agents/ in projects"
