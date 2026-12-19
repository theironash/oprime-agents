---
name: run-ledger
description: How a run is recorded and resumed - run directory layout, ledger.sh events, snapshots, statuses, resume after compaction or limits, and what /ship verifies. Load at the start of every run and on /resume.
---

# Run ledger

KIT = `${XDG_CONFIG_HOME:-$HOME/.config}/opencode/kit`. Every run lives in `<repo>/.agents/runs/<YYYYMMDD-HHMM>-<slug>/` (git-ignored globally; never committed).

## Files
| File | Written by | Purpose |
|---|---|---|
| `events.tsv` | `KIT/scripts/ledger.sh` only | machine state; `/ship` verifies it |
| `ledger.md` | orchestrator | human log: decisions, rulings, sessionIDs, deferred minors, errors |
| `context.md` | scout | facts for the planner |
| `plan.md` | planner (LARGE) / orchestrator (SMALL) | approved plan |
| `task-N-brief.md` | orchestrator | task section verbatim + global constraints |
| `task-N-report.md` | coder | implementation + test evidence (+ fix rounds appended) |
| `task-N-tests.md` | tester | requirement → test map, tests added, results, failing tests |
| `review-T<N>-R<r>.diff` | review-package.sh | what the reviewer reads |
| `review-T<N>-R<r>.md` | orchestrator | reviewer output saved verbatim |
| `snapshots/<label>` | snapshot.sh | tree SHAs: `S0`, `T<N>-R<r>`, `FINAL` |
| `commit-msg.txt` | shipper | commit message |

## Commands
```
KIT/scripts/ledger.sh init   <run> "<title>"
KIT/scripts/ledger.sh task   <run> <N> PLANNED|CODING|TESTING|REVIEWING|FIXING|REVIEW_PENDING|APPROVED|BLOCKED|USER_ACCEPTED ["note"]
KIT/scripts/ledger.sh review <run> <N> APPROVED|CHANGES <crit> <imp> claude-agent/sonnet <round>
KIT/scripts/ledger.sh tests  <run> PASS|FAIL "<commands>"
KIT/scripts/ledger.sh note   <run> "<text>"
KIT/scripts/ledger.sh status <run>
KIT/scripts/ledger.sh verify <run>
KIT/scripts/snapshot.sh <run> <label>
KIT/scripts/review-package.sh <run> <from> <to> <out.diff> <owned paths...>
```
`USER_ACCEPTED` only when the user explicitly accepted open findings (write their reason). Never set it on your own.

## ledger.md conventions
- Header: request, run type (SMALL/LARGE), dirty files declared off-limits, sync on/off.
- Per task: owned paths, coder sessionID, each review round's verdict line, fix-round line `Task N: fix round R/3 (X addressed, Y open — <one-liners>)`.
- `Ruling: <decision> — <why> — <cost if wrong>` for every judgment call you made for the user.
- `Task N: minor (deferred): <one-liner>` for Minor findings.
- Errors: exact message + time + reset time if given.

## Resume (/resume, after compaction, after a limit stop)
1. Pick the newest run without a `SHIPPED` line in `events.tsv` (or the one the user names).
2. Trust `events.tsv`, `ledger.md`, snapshots and `git status` over memory. Run `ledger.sh status`.
3. Continue per task status: PLANNED → dispatch coder; CODING with a report file → tester (if `Tester: yes`) else review; TESTING with a test report → handle its status; REVIEW_PENDING → snapshot + review package + reviewer; FIXING → continue the fix loop (resume the recorded coder sessionID; if it no longer exists, dispatch a fresh coder with brief + report + open findings); BLOCKED → read the note and ask the user if needed.
4. Never redo an APPROVED task.

## What /ship requires (enforced by ship.sh)
1. `ledger.sh verify`: every task APPROVED (or USER_ACCEPTED), last tests PASS recorded after the last change.
2. `verify_reviews.py` (does NOT trust the ledger): OpenCode session records show `reviewer` sessions on claude-agent/sonnet that read each `review-T<N>-R<r>.diff`; the diff hash in what they read matches git; rounds chain from S0 to the reviewed tree; FINAL equals the last reviewed tree on owned paths; last verdict APPROVED (crit=0, imp=0) unless the user passes `--accept T<N>`; every file changed S0→FINAL is in some reviewed task's owned paths.
3. `FINAL` equals the current tree, no pre-existing user edits in shipped files, nothing else staged.
