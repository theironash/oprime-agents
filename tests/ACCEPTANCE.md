# Acceptance checks

Run these live checks in a throwaway sandbox, with the kit loaded into an isolated config:

```bash
XDG_CONFIG_HOME=/tmp/kit-xdg ./install.sh
cd /tmp && XDG_CONFIG_HOME=/tmp/kit-xdg opencode serve --hostname 127.0.0.1 --port 47812
# password is printed in the log; then:
opencode run --server "http://opencode:<pw>@127.0.0.1:47812" --agent <agent> --format json "<prompt>"
```
Use a sandbox git repo that has a local bare remote, so a push never reaches a real deploy.

## Results (2026-12-19, OpenCode 2.6.4)
| # | Check | Result |
|---|---|---|
| 1 | Config loads: 6 agents, 8 commands, 10 skills; orchestrator is the default | PASS |
| 2 | Agent models: coder/scout/shipper/orchestrator `opencode-go/kimi-k3.1-pro#high`; planner/reviewer `claude-agent/sonnet#medium` (checked in session messages) | PASS |
| 3 | Reviewer: no edit or shell tool exposed; file unchanged | PASS |
| 4 | Coder: `git commit`, `git push`, `npm run dev` denied; `npm test` allowed | PASS |
| 5 | Planner: write to `.agents/runs/**` allowed, write to `b.txt` denied | PASS |
| 6 | End-to-end `/feature` (SMALL): plan → approval → Kimi coder → Sonnet review (APPROVED) → tests 7/7 → summary; no commit | PASS |
| 7 | Ship without approval: `ship.sh` permission rejected, nothing committed | PASS |
| 8 | Ship with approval: ledger verify OK, one commit of exactly the run's files, pushed to the local remote | PASS |
| 9 | Fix loop: planted bug → Sonnet found 6 Important → Kimi coder fixed all in round 1 → re-review got only the fix diff (`T1-R1..T1-R2`) + the 6 findings → APPROVED; tests 13/13; no commit | PASS |
| 13 | Tester: writing to `lib/a.js` denied; writing to `test/a.test.js` and `test/new.spec.js` allowed | PASS |
| 10 | Script tests (`tests/scripts.test.sh`, includes the session-record checks via a fake `opencode`) | 21/21 PASS |
| 11 | Session-record ship gate on a real run (installed kit): real Sonnet reviewer read the exact diff → `verify_reviews.py` OK → `/ship` committed 2 files and pushed | PASS |
| 12 | Same run, negative: code edited after review → BLOCK; unreviewed new file → BLOCK; forged ledger "APPROVED" for a task with no reviewer session → ledger said OK but the session check BLOCKED it | PASS |

## Not yet tested live
- Parallel coders (2+ independent tasks in one run).
- A real Claude limit error (couldn't be triggered on purpose). The orchestrator treats any error text with limit, 429, overloaded or quota as `REVIEW_PENDING`.
- Cross-repo sync on and off (needs two real paired repos).
- External-directory write prompt for the sync outbox (`../<peer-repo>/...`).

## Issues found and fixed during testing
- Prompts hard-coded `$HOME/.config/opencode/kit`; they now use `${XDG_CONFIG_HOME:-$HOME/.config}`.
- Shipper shell patterns didn't match quoted script paths (`ledger.sh" verify`), and `printf` was blocked. Patterns are now `*kit/scripts/ledger.sh*verify*`, and `printf` and `echo` are allowed.
- The ship gate trusted the orchestrator-written ledger, so a fake "approved" was possible. ship.sh now also runs `verify_reviews.py`, which checks OpenCode's own reviewer session records; orchestrator and coder are blocked from the `opencode` CLI/API.
- The orchestrator once retyped a subagent sessionID incorrectly when resuming. The ledger records sessionIDs, and run-ledger tells it to start a fresh coder with brief + report + findings when a resume fails.
