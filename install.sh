#!/usr/bin/env bash
# Install the agent kit globally for OpenCode by symlinking it into the OpenCode
# config directory. Re-run after `git pull` or after moving/renaming this folder.
# Never overwrites files it did not create; existing opencode.jsonc is not rewritten.
#
# Usage: ./install.sh [--dry-run]
set -euo pipefail

DRY=0; [ "${1:-}" = "--dry-run" ] && DRY=1
KIT_DIR=$(cd "$(dirname "$0")" && pwd)
CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}/opencode"

run() { if [ $DRY -eq 1 ]; then echo "[dry-run] $*"; else "$@"; fi; }
say() { echo "• $*"; }
problems=0

# --- prerequisites ---------------------------------------------------------
command -v git >/dev/null || { echo "git is required" >&2; exit 1; }
command -v opencode >/dev/null || say "WARNING: opencode not found on PATH"
command -v python3 >/dev/null || { echo "python3 is required" >&2; exit 1; }
say "OpenCode: $(opencode --version 2>/dev/null || echo unknown) · kit: $KIT_DIR · config: $CONFIG"

# --- symlink helper --------------------------------------------------------
link() { # link <source> <target>
  local src=$1 dst=$2
  if [ -L "$dst" ]; then
    local cur; cur=$(readlink "$dst")
    if [ "$cur" = "$src" ]; then return 0; fi
    case "$cur" in
      */agent-kit|*/agent-kit/*|*/agent-prime-kit|*/agent-prime-kit/*|*/oprime-agents|*/oprime-agents/*|"$KIT_DIR"/*) run ln -sfn "$src" "$dst"; say "relinked $dst";;
      *) say "SKIP $dst (symlink to $cur, not ours)"; problems=$((problems+1));;
    esac
  elif [ -e "$dst" ]; then
    say "SKIP $dst (a real file/dir exists; move it away to let the kit install it)"; problems=$((problems+1))
  else
    run ln -s "$src" "$dst"; say "linked $dst"
  fi
}

run mkdir -p "$CONFIG/agents" "$CONFIG/commands" "$CONFIG/skills"
link "$KIT_DIR" "$CONFIG/kit"
# Agents are rendered (not symlinked) so models come from kit.config.json / kit.config.local.json.
render_agent() { # render_agent <source.md> <target.md>
  local src=$1 dst=$2
  if [ -e "$dst" ] && [ ! -L "$dst" ] && ! grep -qE '^# (oprime-agents|agent-prime-kit|agent-kit):rendered' "$dst"; then
    say "SKIP $dst (a file not created by the kit exists)"; problems=$((problems+1)); return
  fi
  if [ -L "$dst" ]; then case "$(readlink "$dst")" in "$KIT_DIR"/*|*/agent-kit/*|*/agent-prime-kit/*|*/oprime-agents/*) ;; *) say "SKIP $dst (symlink not ours)"; problems=$((problems+1)); return;; esac; fi
  local name; name=$(basename "$src" .md)
  if [ $DRY -eq 1 ]; then echo "[dry-run] render $dst (model: $(python3 -I "$KIT_DIR/scripts/kitconfig.py" model "$name"))"; return; fi
  rm -f "$dst"
  python3 -I - "$src" "$dst" "$KIT_DIR" "$name" <<'PY'
import sys, os
src, dst, kit, name = sys.argv[1:5]
sys.path.insert(0, os.path.join(kit, "scripts"))
import kitconfig
provider, model, variant = kitconfig.split(kitconfig.models()[name])
lines = open(src).read().split("\n")
assert lines[0] == "---", "agent file must start with frontmatter"
out, in_fm = [lines[0], "# oprime-agents:rendered from %s - edit the source or kit.config.json, then re-run install.sh" % src], True
for i, ln in enumerate(lines[1:], 1):
    if in_fm and ln == "---":
        in_fm = False
    if in_fm and ln.startswith("model:"):
        ln = "model: %s/%s" % (provider, model)
    elif in_fm and ln.startswith("variant:"):
        ln = "variant: %s" % variant if variant else None
    if ln is not None:
        out.append(ln)
open(dst, "w").write("\n".join(out))
PY
  say "rendered $dst ($(python3 -I "$KIT_DIR/scripts/kitconfig.py" model "$name"))"
}
for f in "$KIT_DIR"/agents/*.md; do render_agent "$f" "$CONFIG/agents/$(basename "$f")"; done
for f in "$KIT_DIR"/commands/*.md; do link "$f" "$CONFIG/commands/$(basename "$f")"; done
for d in "$KIT_DIR"/skills/*/;     do d=${d%/}; link "$d" "$CONFIG/skills/$(basename "$d")"; done
run chmod +x "$KIT_DIR"/scripts/*.sh

# --- default agent ---------------------------------------------------------
cfg=""
for c in opencode.jsonc opencode.json; do [ -f "$CONFIG/$c" ] && { cfg="$CONFIG/$c"; break; }; done
if [ -z "$cfg" ]; then
  if [ $DRY -eq 1 ]; then echo "[dry-run] create $CONFIG/opencode.jsonc with default_agent=orchestrator"
  else
    cat > "$CONFIG/opencode.jsonc" <<'JSON'
{
  "$schema": "https://opencode.ai/config.json",
  // Set by oprime-agents install.sh. Remove this line to go back to the built-in "build" agent.
  "default_agent": "orchestrator"
}
JSON
    say "created $CONFIG/opencode.jsonc (default_agent: orchestrator)"
  fi
elif grep -q '"default_agent": *"orchestrator"' "$cfg"; then
  say "default_agent is already orchestrator"
elif grep -q '"default_agent"' "$cfg"; then
  say "$cfg already sets default_agent — left unchanged (set it to \"orchestrator\" yourself if you want the kit as default)"
else
  say "ACTION NEEDED: add  \"default_agent\": \"orchestrator\"  to $cfg (not edited automatically to preserve your settings)"
  problems=$((problems+1))
fi

# --- global git ignore for run files ----------------------------------------
gi=$(git config --global core.excludesfile 2>/dev/null || true)
gi=${gi/#\~/$HOME}
[ -n "$gi" ] || gi="${XDG_CONFIG_HOME:-$HOME/.config}/git/ignore"
if [ -f "$gi" ] && grep -qxF '.agents/' "$gi"; then :; else
  if [ $DRY -eq 1 ]; then echo "[dry-run] append '.agents/' to $gi"
  else mkdir -p "$(dirname "$gi")"; printf '\n# oprime-agents run files\n.agents/\n' >> "$gi"; say "added .agents/ to global git ignore $gi"; fi
fi

echo
if [ $problems -gt 0 ]; then echo "Installed with $problems item(s) needing attention (see above)."; else echo "Installed."; fi
echo "Restart OpenCode (or run: opencode reload), then check: opencode debug agents | grep -E '\"id\": \"(orchestrator|scout|planner|coder|tester|reviewer|shipper)\"'"
echo "In each project run /kit-init once."
