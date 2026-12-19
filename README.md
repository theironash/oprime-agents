# oprime-agents

**A ready-to-install multi-agent coding workflow for [OpenCode](https://opencode.ai).** A cheap, fast model writes the code. A stronger model plans and reviews every change. Nothing reaches your repo until a real review of the exact diff has passed and you've approved it once.

Default setup: **Kimi K3.1 Pro** (OpenCode Go) codes, **Claude Sonnet** (via Claude Code) plans and reviews. Both can be changed in `kit.config.json`.

```
/feature <request>
  → scout collects context → planner writes the plan → YOU APPROVE THE PLAN
  → up to 3 coders in parallel, each owning its own files
  → a tester per finished task writes independent tests from the plan (test files only)
  → reviewer reviews each task's exact diff (code + tests)
  → fix loop: the same coder fixes, the reviewer re-checks only the flagged findings (max 3 rounds, then asks you)
  → final tests → summary
/ship
  → verifies the review records → ONE approval from you → commit + push
```

## What this builds on

This kit is an extended, integrated version of 7 open-source agent projects. It combines their best ideas into one workflow and adds the parts none of them enforce on their own.

| Project | What we took | What this kit adds |
|---|---|---|
| [obra/superpowers](https://github.com/obra/superpowers) | per-task implement → review → fix loop, report files, review packages, run log, root-cause debugging | parallel coders with file ownership, re-reviews limited to the flagged findings, a commit gate checked against real review records |
| [dietrichgebert/ponytail](https://github.com/dietrichgebert/ponytail) | "smallest complete change" coding rules; every finding needs a concrete failing case | applied to both coder and reviewer, inside the gated loop |
| [multica-ai/andrej-karpathy-skills](https://github.com/multica-ai/andrej-karpathy-skills) | think first, keep it simple, surgical changes, goal-driven work | part of the coding rules every coder loads |
| [addyosmani/agent-skills](https://github.com/addyosmani/agent-skills) | five review axes, change sizing, planning and task breakdown | per-stack checklists (Next.js API security, React UI, Flutter) |
| [garrytan/gstack](https://github.com/garrytan/gstack/tree/main/autoplan) (autoplan) | scope gate, capped review rounds, engineering plan checklist | planning by a stronger model, with your approval before any code |
| [affaan-m/ecc](https://github.com/affaan-m/ecc) | React and Flutter reviewer checklists, silent-failure checks | condensed into skills the reviewer loads per file type |
| [nextlevelbuilder/ui-ux-pro-max-skill](https://github.com/nextlevelbuilder/ui-ux-pro-max-skill) | UI/UX design data and search tool (included in `skills/ui-ux`) | used by the planner and by coders on UI work |

What none of them provides on its own, and this kit does:
- **Two models, two jobs:** a cheap model codes, a stronger model plans and reviews.
- **Enforced permissions:** the reviewer is read-only, coders can't commit, and dev servers and deploys are blocked.
- **A commit gate tied to real review records.** Before committing, `ship.sh` checks OpenCode's own session records: a real reviewer read the exact diff, the reviewed code is the code being committed, and every changed file was reviewed. A model can't fake this by writing "approved".
- **No commits during a run:** snapshots are taken without touching your git index, and only the run's own files get committed.
- **Resume after usage limits**, with **cross-repo API sync** for backend ↔ mobile pairs.

All 7 are MIT-licensed; see `NOTICE.md`.

---

## 1. Requirements

| Need | Check with |
|---|---|
| OpenCode **v2.6.4** or newer (V2) | `opencode --version` |
| The models in `kit.config.json` (default: OpenCode Go plan for **Kimi K3.1 Pro**, and Claude Code connected as the `claude-agent` provider for **Sonnet**) | `opencode models \| grep -E 'kimi-k3.1-pro\|claude-agent/sonnet'` |
| `git`, `bash`, `python3` (macOS or Linux) | `git --version; python3 --version` |

If a model isn't available to you, choose others. Copy `kit.config.json` to `kit.config.local.json`, change the models you need (format `provider/model#variant`, names from `opencode models`), and run `./install.sh` again. The commit gate automatically checks for whichever reviewer model you configure. Use a different, stronger model for the planner and reviewer than for the coders.

## 2. Install (once per machine)

```bash
git clone <this-repo-url> oprime-agents && cd oprime-agents
./install.sh --dry-run    # shows what it will do; changes nothing
./install.sh              # installs
opencode reload           # or quit and restart OpenCode
```

What `install.sh` does:
- Generates the 7 agents with the models from `kit.config.json` (plus `kit.config.local.json`). Symlinks `commands/*.md` and `skills/*` into `~/.config/opencode/` (or `$XDG_CONFIG_HOME/opencode/`). Everything stays in this folder, so `git pull` updates every project at once.
- Links this folder as `~/.config/opencode/kit`; the agents run the scripts from there.
- If `~/.config/opencode/opencode.jsonc` doesn't exist, creates it with `"default_agent": "orchestrator"`. If it already exists, it is **not** edited; the script tells you to add that line yourself.
- Adds `.agents/` to your global git ignore, so run files never get committed.
- Never overwrites a file it didn't create. Anything it skips is listed.

Check the install:
```bash
opencode debug agents | grep -E '"id": "(orchestrator|scout|planner|coder|tester|reviewer|shipper)"'   # 7 lines
```
Open OpenCode in any project: the default agent should be **orchestrator**, and typing `/` should list the commands in section 4.

## 3. Set up each project (once per project)

Open OpenCode in the project folder and run:
```
/kit-init
```
It detects the stack and test scripts, then asks you:
1. **Which test commands are SAFE** (agents may run them anytime), which must **ASK** first (database writes, need a running server), and which must **NEVER** run (real accounts, live email).
2. **Integration tests:** `ask` (allowed, but you're asked before every run) or `off`.
3. **Cross-repo sync:** whether another repo is connected (see section 7). The default is off.

It writes **`.ai-agents.jsonc`** in the repo root. Commit it (or let the next `/ship` include it). Your existing `CLAUDE.md` / `AGENTS.md` are loaded automatically, so all your project rules still apply.

Example answers:

| Project type | SAFE | ASK | NEVER | Sync |
|---|---|---|---|---|
| Next.js + Jest, with DB integration tests | `npm run test:unit` | `npm run test:integration` (and `npm test` if it also runs integration) | — | off |
| Next.js + Vitest, layered tests | `npm run test`, `npm run test:ui` | `npm run test:integration`, `npm run test:e2e` | scripts that use real accounts or send email | on, if a mobile app uses its API |
| Flutter app | `flutter test`, `flutter analyze` | — | — | on, if paired with a backend repo |

## 4. Daily use

### Build a feature
```
/feature Add a CSV export to the orders report page
```
1. **Preflight.** If you have uncommitted changes, it asks whether you want to commit or stash them first, or continue with those files off-limits.
2. **Plan.**
   - Small change (about 3 files or fewer, no auth, payments, DB schema or mobile API): Kimi writes a short plan.
   - Anything bigger: the scout (Kimi) collects context, then Sonnet writes `plan.md` with tasks, owned files, tests, risks and what's out of scope.
   - If Sonnet has open questions, you get them all at once.
3. **You approve the plan.** Nothing is coded before that.
4. **Coding.** Up to 3 Kimi coders work in parallel, each only on its own files. They run the safe tests and write a report.
5. **Testing.** When a coder finishes, a Kimi tester for that task writes extra tests based on the plan, not the code: edge cases, limits and error paths. It runs them and can edit test files only. If tests fail, the task goes back to the same coder. Testers run for tasks marked `Tester: yes` (the default in big plans) and are skipped for tiny changes.
6. **Review.** Sonnet reviews each task's exact diff, code and tests together, in one call. Critical or Important findings go back to the same coder; Minor ones are only noted.
7. **Fix loop.** Up to 3 rounds. Each re-review checks only the flagged findings and the fix. After round 3 it stops and asks you.
8. **Summary.** Files changed, test results, decisions made for you, and deferred minor findings.

Optional: `/feature ... --claude-left 30%` (a number you read from Claude's `/usage`). With little quota left it groups small tasks into one review and tells you how many Claude calls it expects.

### Fix a bug
```
/fix Invoice total is wrong when a discount and tax apply together, see test/unit/invoice.test.js
```
Same flow, but the plan must include a reproducing test and the root cause, and coders follow the debugging skill (no fix without a root cause).

### Review changes you made yourself
```
/task-review the new approvals filter should only show pending items for the current organization
```
Sonnet reviews your uncommitted changes. If you then say "fix it", the coder + fix loop runs as usual.

### Commit and push
```
/ship                # commit + push (if your host deploys on push, this deploys)
/ship --no-push      # commit only
```
The shipper checks everything (section 6), shows you the branch, files, test result and commit message, and then asks **one** permission prompt. Approve it to commit and push; reject it and nothing happens.

### After a Claude/Kimi limit, a restart, or a long pause
```
/resume
```
It reads the run log (`.agents/runs/<run>/`), shows the status, does any pending Sonnet reviews first, and continues. Finished tasks are never redone.

### Settings
```
/sync status | on | off     # cross-repo sync for this project
/kit-config                 # show settings
/kit-config make npm run test:ui safe
```

## 5. What you'll be asked, and when
- **Plan approval:** every run.
- **Planner questions:** only real decisions, each with a recommended answer.
- **Dirty working tree:** at the start.
- **Integration/e2e tests, builds, package installs:** each time (permission prompt).
- **Writing the sync file in the other repo:** permission prompt, because it's outside the project.
- **After 3 fix rounds with open findings:** more rounds, accept the findings, or drop the task.
- **Claude/Kimi limit:** the run stops and tells you to `/resume` after the reset time.
- **`/ship`:** one approval (if your host deploys on push, this is your deploy approval).

Agents never start or stop your dev server (`npm run dev`), never run `e2e:real-walkthrough`, never run `flutter run`, and never deploy.

## 6. Safety: what is enforced

**By OpenCode permissions (tested live):**
- The reviewer can only read; it has no edit or shell tools.
- The planner and scout can write only inside `.agents/runs/`. The tester can write only test files (`test/`, `tests/`, `__tests__/`, `*.test.*`, `*.spec.*`, `*_test.*`).
- Coders and the orchestrator can't `git commit`, `push`, `add`, `reset`, `clean`, `checkout` or `rebase`, can't start dev servers or deploy, and can't call the `opencode` CLI or API (so they can't create fake review records).
- Builds, integration/e2e tests and installs ask first. `.env` files can't be read.
- Only the shipper can run `ship.sh`, and doing so asks you.

**By `ship.sh` at commit time.** It does not trust the run log. It checks OpenCode's own session records:
1. A real `reviewer` session, running on the configured reviewer model, read each task's review diff.
2. The diff it read is the complete, real `git diff`. Its fingerprint and full text are compared with git, so a tampered or truncated diff fails.
3. The reviews chain from the start of the run to the final code, and the last verdict is APPROVED with 0 Critical and 0 Important findings.
4. The final code is identical to what Sonnet reviewed, and every changed file belongs to a reviewed task.
5. The working tree hasn't changed since the final tests. Files you had already edited before the run are refused. Only this run's files are committed.

If a task still has open findings that you decided to accept, it ships only with `--accept T<N>`, which you see in the approval prompt.

**Still advisory (instructions to the model):** that parallel coders stay inside their own files (any file outside ownership shows up in the review diff and blocks shipping if no reviewed task owns it), the 3-round cap, and how good the plan is. The quality of the review itself depends on Sonnet.

## 7. Cross-repo sync (for example backend ↔ mobile app)

Two repos that share an API stay in sync through files: each repo has an inbox written by the other side (`🆕 NEW` → `✅ SEEN`) with a `CURRENT STATUS` block, plus one API contract file. Example settings for the backend repo (`backend/.ai-agents.jsonc`):
```jsonc
"sync": {
  "enabled": true,
  "peerName": "mobile-app",
  "inbox": "MOBILE_SYNC.md",
  "outbox": "../mobile-app/BACKEND_SYNC.md",
  "contract": "API_CONTRACT.md",
  "triggerPaths": ["app/api/mobile/**", "lib/db/users.js"]
}
```
The mobile repo is the mirror image: inbox `BACKEND_SYNC.md`, outbox `../backend/MOBILE_SYNC.md`, contract `../backend/API_CONTRACT.md`. If your repos already have sync files, `/kit-init` asks for their names, and the protocol rules written at the top of those files take priority.

- **At the start of a run:** only `CURRENT STATUS` and `🆕 NEW` entries are read; the long files are never read whole.
- **During planning:** when a change touches `triggerPaths`, Sonnet's plan includes the contract change and the exact outgoing entry.
- **During coding:** a Kimi coder writes the entry, updates the contract, and marks handled inbox entries `✅ SEEN`.
- **During review:** Sonnet checks the entry against the real code.

Turn it off anytime with `/sync off`. If `.ai-agents.jsonc` is missing, sync is off.

## 8. Where things live

```
oprime-agents/
  install.sh, uninstall.sh, kit.config.json (models)
  agents/      orchestrator, scout, planner, coder, tester, reviewer, shipper (prompt + model + permissions)
  commands/    feature, fix, resume, task-review, ship, kit-init, sync, kit-config
  skills/      coding-rules, debugging, testing, review-core, review-next-api-security, review-react-ui,
               review-flutter, ui-ux, plan-architecture, cross-repo-sync, run-ledger
  scripts/     snapshot.sh, review-package.sh, ledger.sh, verify_reviews.py, kitconfig.py, ship.sh
  templates/   ai-agents.jsonc
  tests/       scripts.test.sh (no models needed), ACCEPTANCE.md (live results)
```
In each project:
- `.ai-agents.jsonc`: settings. Commit it.
- `.agents/runs/<date>-<slug>/`: plan, briefs, coder reports, review diffs and results, run log, snapshots. Ignored globally. Keep it for history or delete old runs anytime.

## 9. Update, move, rename, uninstall

```bash
git pull && ./install.sh                         # update
mv oprime-agents new-name && cd new-name && ./install.sh   # move or rename, then re-link
./uninstall.sh                                   # remove the links (prints the manual cleanup steps)
tests/scripts.test.sh                            # check the scripts after changes (no models needed; also runs in CI)
```

## 10. Troubleshooting

| Problem | Fix |
|---|---|
| Agents or commands don't show up | `opencode reload`, then `opencode debug agents`. Re-run `./install.sh` and read the SKIP lines. |
| Default agent is still `build` | add `"default_agent": "orchestrator"` to `~/.config/opencode/opencode.jsonc` |
| `/ship` says `CANNOT VERIFY` | the OpenCode background service isn't reachable. Run `opencode service restart` (or restart OpenCode) and try `/ship` again. |
| `/ship` says a task "did not see the full, real diff" | the diff was edited or too large to read in one go. Ask the orchestrator to rebuild the review package and re-review (and split very large tasks). |
| `/ship` says "code changed after its last review" | something was edited after review. Run `/resume`; that task needs a re-review. |
| A Claude limit stopped the run | wait for the reset, then `/resume` |
| A coder says `NEEDS_CONTEXT` / `BLOCKED` | the orchestrator either answers or asks you; reply in the chat |
| Want plain OpenCode back | switch to the `build` agent in OpenCode, or remove `default_agent` from `opencode.jsonc` |

## 11. License and credits
MIT (see `LICENSE`). Built on the 7 projects listed under "What this builds on"; their licenses are in `NOTICE.md` and `skills/ui-ux/LICENSE-ui-ux-pro-max`.
