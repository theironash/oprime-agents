---
description: Turn cross-repo sync on or off for this project, or show its status. Usage /sync on|off|status
agent: orchestrator
---
Argument: $ARGUMENTS

- `status` (or empty): show the `sync` block of `.ai-agents.jsonc` and, if enabled, the inbox CURRENT STATUS line and the count of 🆕 NEW entries (do not read the files whole).
- `on`: set `sync.enabled` to true. If the sync block has no inbox/outbox/contract paths yet, ask the user for them first (or suggest running /kit-init).
- `off`: set `sync.enabled` to false. Keep the paths so it can be turned back on.
Edit only `.ai-agents.jsonc`.
