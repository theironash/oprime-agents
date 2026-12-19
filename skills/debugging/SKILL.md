---
name: debugging
description: Root-cause-first debugging for bugs, failing tests, build errors and unexpected behaviour. Load before proposing or making any fix.
---

# Debugging

Condensed from superpowers `systematic-debugging` (MIT). Iron law: **no fix without a root cause.** Symptom fixes are failures.

## Phase 1 — Investigate (before any edit)
1. Read the full error, stack trace, file paths, line numbers. Warnings too.
2. Reproduce it reliably (a test, a command). Not reproducible → gather more data; do not guess.
3. Check recent changes: `git diff`, `git log -p -5 -- <file>`, dependency/config changes.
4. Multi-layer flow (UI → API route → lib → DB, or app → HTTP → backend): find WHERE it breaks — check what enters and leaves each boundary before touching code.
5. Trace the bad value backwards to where it originates. Fix at the source, not where it surfaces.

## Phase 2 — Compare
Find similar working code in the repo. List every difference between working and broken, however small.

## Phase 3 — One hypothesis at a time
Write: "Root cause is X because Y." Test it with the smallest possible change, one variable at a time. Wrong → new hypothesis; never stack fixes.

## Phase 4 — Fix
1. A failing test (or a one-off repro script if no framework) that proves the bug — before the fix.
2. One fix at the root cause. No "while I'm here" changes.
3. Run the test + the surrounding suite. Confirm the original symptom is gone.
4. Grep every caller of the function you changed; a shared function fixed once beats one caller patched.

## Stop rule
After 3 failed fixes, stop: the problem is structural (shared state, wrong design, wrong assumption). Report BLOCKED with what you tried, the evidence, and the architectural question — do not attempt fix #4.

## Red flags — return to Phase 1
"Quick fix for now", "just try X", "probably X", several changes at once, skipping the test, not fully understanding why the fix works, increasing a timeout instead of finding the race.
