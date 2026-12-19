---
name: cross-repo-sync
description: File-based sync protocol between two repos that share an API (e.g. backend dashboard <-> mobile app) - inbox/outbox logs with NEW/SEEN markers, CURRENT STATUS, and a contract file. Load only when .ai-agents.jsonc has sync.enabled = true.
---

# Cross-repo sync

Two separate agent sessions (one per repo) share no memory. They stay in sync through files:
- **inbox** (in this repo): written by the peer repo's sessions, read here.
- **outbox** (in the peer repo): written here, read by the peer.
- **contract** (usually in the backend repo): the API contract both sides build against.

Paths come from `.ai-agents.jsonc` → `sync` (`inbox`, `outbox`, `contract`, `triggerPaths`, `peerName`). If `sync` is missing or `enabled` is not `true`: do nothing — never read or write sync files.

## Protocol (must match the existing files exactly)
- Entries are appended at the **top, newest first**, below the header and `## CURRENT STATUS`. **Never delete or reorder history.**
- Entry header: `## YYYY-MM-DD HH:MM — <title> — 🆕 NEW` (local time).
- When this side has read and acted on (or decided no action for) an inbox entry, edit ONLY its marker in place: `🆕 NEW` → `✅ SEEN` (if the file's convention adds a short resolution, use `✅ SEEN — resolved: <one line>`).
- `## CURRENT STATUS`: update the 1–2 line summary **in place** when something material changes (do not append a second status block). Full detail always goes in a dated entry.
- Decisions only the human can make: ask the user in this session, then write the outcome into the outbox so it survives restarts.
- Follow any additional rules written at the top of the actual files; they win over this summary.

## Token discipline (the files are long)
Never read a sync file whole. Read:
1. the protocol header + `## CURRENT STATUS` section: `sed -n '1,/^---$/p'` style range or read the first ~60 lines,
2. only the `🆕 NEW` entries: `grep -n '🆕 NEW' <file>` then read each entry's range,
3. contract: only the sections for the endpoints involved (`grep -n '^##\|^###' <contract>` then read ranges).

## Who does what
- **Orchestrator (start of run):** if any inbox `🆕 NEW` entries exist, summarise them to the user and pass them to the planner; they may change the plan.
- **Planner:** when a change touches `triggerPaths` (or the API the peer uses), the plan includes a **Sync** section: contract changes (exact request/response fields, status codes, backward compatibility) and the exact outbox entry text; assigns it to one task's ownership (outbox, contract, and inbox markers).
- **Coder (sync task):** writes the outbox entry at the top, updates CURRENT STATUS in place, edits the contract, flips handled inbox entries to `✅ SEEN`. Writing the outbox is outside this repo → the permission prompt is expected.
- **Reviewer:** checks that the outbox entry and contract match the real code in the diff (field names, types, optional/required, error codes, deployment status claims like "not deployed / uncommitted"). Mismatch = Important.

## Entry content checklist
What changed and why · exact endpoint + fields (new/changed/removed, optional vs required) · backward compatibility for old app builds · what the peer must do (or "no action") · deployed or not (code is uncommitted until /ship) · open questions.
