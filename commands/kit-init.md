---
description: Set up this project for the agent kit - asks a few questions and writes .ai-agents.jsonc (tests, integration tests, cross-repo sync).
agent: orchestrator
---
Create or update `.ai-agents.jsonc` in the repository root (template: `${XDG_CONFIG_HOME:-$HOME/.config}/opencode/kit/templates/ai-agents.jsonc`). Do not change anything else.

1. Detect: stack and versions (package.json / pubspec.yaml), test scripts, lint command, whether CLAUDE.md/AGENTS.md exist, sync-looking files (`*SYNC*.md`, `*CONTRACT*.md`) here and in sibling repos.
2. Classify every test command you found as SAFE (no DB writes, no server needed) or ASK (hits a database, needs a running server, sends email, real accounts). Never classify anything that uses real accounts or live email as SAFE; list those under `never`.
3. Ask the user, in one message:
   a. Confirm the SAFE / ASK / NEVER test lists.
   b. Integration tests: does this project need them at all? (`"ask"` = allowed but asked before every run, `"off"` = never run). If the project has none and they want them, note it as a follow-up task (do not build it now).
   c. Cross-repo sync: is another repo connected? If yes: peer name, inbox file (here), outbox file (in the peer), contract file, trigger paths (API paths the peer uses). Default: sync disabled.
4. Write the file, show it, and tell the user it will be included in the next `/ship` (or they can commit it themselves).

Extra instructions from the user: $ARGUMENTS
