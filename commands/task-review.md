---
description: Sonnet review of the current uncommitted changes (or the given paths) without running the full flow. Usage /task-review [what it should do] [paths]
agent: orchestrator
---
Review-only run. Do not dispatch coders. Steps:
1. `ledger.sh init .agents/runs/<YYYYMMDD-HHMM>-review "<title>"`.
2. Snapshot HEAD's tree as S0: write `git rev-parse HEAD^{tree}` into `<run>/snapshots/S0`. Take `snapshot.sh <run> T1-R1`.
3. Build the review package with `review-package.sh <run> S0 T1-R1 <run>/review-T1-R1.diff <paths or '**'>`.
4. Write `<run>/task-1-brief.md` from the user's description below (if none, the brief is "Review these changes for correctness, security and tests; infer intent from the diff").
5. Dispatch `reviewer` (FULL mode, stack skills by file type). Show the user the findings verbatim.
6. Do not fix anything unless the user asks; if they do, continue with the normal coder + fix-loop flow for task 1.

User input: $ARGUMENTS
