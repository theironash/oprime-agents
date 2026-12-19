---
name: testing
description: How the tester writes independent tests from a task brief - requirement-to-test mapping, edge cases, test layers, project test style, no weakening of tests. Load before writing or running tests as the tester.
---

# Testing (tester)

Goal: catch what the coder's own tests miss. Tests written by the author of the code share its blind spots; yours start from the brief.

## 1. Requirements first
Make a checklist from the brief before reading the implementation: every stated behaviour, every value, every error path. Add the implied ones:
- **Inputs:** empty, null/undefined, wrong type, zero, negative, very large, unicode, whitespace.
- **Limits:** the value at each limit, just below, and just above it.
- **Collections:** none, one, many, duplicates, ordering.
- **Time:** time zones and day boundaries, when dates appear.
- **Money:** rounding, when money appears.
- **Access:** another tenant's data and a lower role, when auth appears (API/integration layer, only if a safe layer exists).
- **Failures:** the network/DB/dependency failing, if the code handles it; the error is surfaced, not swallowed.

## 2. Match the project
- Use the existing framework, folder, naming and helpers (find a neighbouring test and copy its shape).
- Pick the lowest layer that proves the behaviour: pure logic → unit; component behaviour → the project's UI/widget test layer; route/DB → only if the safe test list includes that layer.
- Assert on what a caller or user observes (return values, rendered text, response bodies), not on internals or mocks.
- Keep tests deterministic: no real time/network/random without control; no sleeps.

## 3. Rules
- Never edit source code. Never weaken, skip, delete, or rewrite existing tests or expectations to get a pass.
- One behaviour per test, descriptive names ("returns '' for whitespace-only input").
- Don't duplicate a test the coder already wrote; extend coverage instead.
- If a requirement can't be tested at a safe layer, list it as "not covered (needs <layer>)" in the report.

## 4. Failing tests
A failing test is a result, not a problem to hide. Report expected (quote the brief) vs actual, and where you think the bug is. If the brief is ambiguous and your test encodes one reading, report BLOCKED with the question instead of FAIL.
