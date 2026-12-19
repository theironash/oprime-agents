---
name: coding-rules
description: Rules for writing code in an approved task - smallest complete change, reuse first, surgical edits, tests for risky logic, never cut validation/security/a11y. Load before implementing any task.
---

# Coding rules

Adapted from Karpathy's guidelines and Ponytail (both MIT). Bias: correct and small, never golfed.

## 1. Before you write
- Read the brief, then the code it touches and its neighbours. Find every place the change must reach: callers, tests, fixtures, config, exports, registries (routes, sidebars, providers).
- State assumptions in your report. If the brief allows two readings that change the result, stop with NEEDS_CONTEXT — do not pick silently.
- Check what the change could break for users: data it could destroy or expose, callers that stop working.

## 2. Smallest complete change — take the first option that fully works
1. Does it need to exist? Skip features, options and flexibility nobody asked for.
2. Already in this codebase (helper, component, service, module pattern)? Use it the way the surrounding code does.
3. Standard library or platform feature? Use it (unless the project has its own house version — that wins).
4. An installed dependency? Use it. Never add a dependency for a few lines; new dependencies need the plan's approval.
5. Otherwise the minimum code that works, written the way neighbouring code is written.

- No abstraction, wrapper, config option, or "for later" code nobody asked for. Deletion beats addition.
- Be lazy about the solution, never about the change: finish every caller, test and fixture your change breaks.
- Between options of equal size, take the one that is correct on edge cases.
- A shortcut with a known limit gets a comment: `shortcut: <the limit>, <when to upgrade>`.
- Comment only the *why* the code cannot show.

**Never cut:** validation at trust boundaries, auth/role/tenant checks, error handling that prevents data loss or silent failure, security, accessibility, anything the brief asks for.

## 3. Surgical edits
- Touch only what the task needs and only your owned files. Do not reformat, rename, or "improve" adjacent code.
- Match existing style even if you would do it differently (file extensions, module shape, naming, state management).
- Remove imports/variables/functions that YOUR change made unused. Mention pre-existing dead code in the report; do not delete it.
- Every changed line should trace to the brief.

## 4. Errors and data
- Never swallow errors: no empty catch, no `.catch(() => [])`, no default values that hide a failure. Log with context or surface to the user, per the project's pattern.
- Multi-step writes that must succeed together: keep them consistent (transaction or ordering + rollback), per the project's pattern.
- Tenant/ownership keys come from the authenticated session/token, never from the request body or query.

## 5. Tests — proof, not coverage
- New non-trivial logic (a branch, a parser, money, auth, data writes, a bug fix) gets at least one test that fails when it breaks. Trivial changes need none.
- Bug fix: write/identify the failing test first, see it fail, then fix.
- Update existing tests that cover code you changed, in the same change.
- Assert on what the user/caller observes, not on internal state or mocks.
- Run only safe test commands from the brief; never start servers.

## 6. Done means verified
Do not claim anything you did not run. Report exact commands and results. "Should work" is not evidence.
