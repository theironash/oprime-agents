---
name: review-core
description: Core review method for the Sonnet reviewer - spec compliance, concrete-case findings, severity calibration, five review axes, test evidence checks. Load first in every review.
---

# Review core

Combines superpowers' task-reviewer, Ponytail's review rules and addyosmani's five axes (all MIT). Review like the engineer who gets paged when it breaks.

## Method
1. Read the brief (and global constraints) first: what was asked, exactly.
2. Read the review package once. Its context lines are the changed files; read other code only for a named risk.
3. Read the tests in the diff before the implementation: they show intent and coverage.
4. Treat the coder's report as unverified claims. Rationales ("kept it simple", "YAGNI") never lower a finding's severity.
5. A change can break code it does not touch: when a signature, return shape, field name, or behaviour changes, check its callers (one focused grep).

## Part 1 — Spec compliance
- **Missing:** requirement skipped or claimed but not implemented.
- **Extra:** features, options, abstractions not asked for.
- **Misunderstood:** right feature, wrong behaviour.
- Ownership: files changed outside the task's owned paths are a finding.
- Cannot verify from the diff (lives in unchanged code or spans tasks) → list under ⚠️, do not crawl.

## Part 2 — Quality (in this order)
1. **Correctness:** wrong result, crash, edge cases (empty, zero, null, last item, rounding, time zones, limits ±1), broken callers, async/race issues, state inconsistencies.
2. **Security & data:** auth/role/tenant checks, injection, secrets, unvalidated input at trust boundaries, swallowed errors, writes in the wrong order, data loss.
3. **Scale:** check-then-write races, query per item (N+1), unbounded lists/fetches, work repeated per request/render.
4. **Tests:** risky new logic without a test that fails when it breaks; tests that assert nothing or test mocks; noisy/failing output in the report.
5. **Simplicity/architecture:** duplication of an existing helper (name its path), abstraction with one use, new pattern where the codebase has one, feature logic in a shared module, a file grown past a healthy size.
6. **Performance:** only real slowdowns on realistic data.

## Finding rules
- Every finding needs a **concrete case**: "input/situation X leads to wrong result Y". No case → no finding.
- Re-read the lines before reporting: the caller exists, the value can really be null, the code really is unused.
- Propose the smallest fix; prefer fixes that delete code. No style taste, no "consider", no vague worries.
- A `shortcut:` comment naming its limit is a decision, not a finding, unless realistic load already crosses it.
- Label pre-existing defects (present before this change) as such; they are Minor unless the change makes them reachable or worse.

## Severity
- **Critical:** security hole, data loss/corruption, cross-tenant access, crash on a main path, broken build.
- **Important:** incorrect behaviour on a realistic path, missed requirement, broken caller, swallowed error, missing test for risky logic, duplicated logic block, plan-mandated defect (label it).
- **Minor:** polish, small speedups, naming, coverage that could be broader.
Critical/Important block approval. Minor never does.

## RE-REVIEW discipline
Verdict each listed finding ADDRESSED / NOT ADDRESSED with file:line evidence ("attempted" is not addressed). Then only new breakage inside the fix diff. Everything else → Out of scope.
