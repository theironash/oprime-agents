---
name: plan-architecture
description: Architecture checklist for LARGE plans - data model and flow, reuse vs new, auth/roles/tenant impact, indexes and migrations, failure modes, test strategy, task split. Load when planning changes to data models, API routes, auth, cron jobs, sync contracts, or multiple modules.
---

# Plan architecture checklist

Ideas from gstack autoplan's engineering review and addyosmani's planning skill (MIT). Answer each point in the plan's Architecture section, briefly. "n/a" is fine when it does not apply.

## 1. Scope challenge (do this first)
- Map each sub-problem to existing code. What already exists that solves part of this? Reuse beats new.
- What is the smallest version that delivers the user-visible outcome? Cut speculative parts (options, abstractions, plumbing for later). Never cut real requirements, validation, auth, or tests.
- What is explicitly NOT in scope?

## 2. Data
- Collections/tables/fields added or changed; shape (flat vs embedded) following the project's existing conventions.
- Indexes needed (unique constraints for check-then-write races); how the project creates them (often manual — the plan must say where it is documented).
- Backward compatibility for existing documents and for older mobile builds (optional fields, defaults).
- Migrations/backfills: needed? idempotent? who runs them?

## 3. Flow & boundaries
- Draw the flow in 3–6 lines: UI → API route → lib module → DB (→ cron / email / push / peer app).
- New modules vs extending existing ones; no feature logic in shared modules.
- Server/client boundary for web; provider/service/repository boundary for Flutter.

## 4. Access control
- Which roles (coarse + fine-grained) may do what; where each check lives (middleware, route, UI). UI hiding is never the control.
- Tenant key source (session/token only) for every new query.

## 5. Failure modes registry
For each new path: what fails (network, DB, partial write, duplicate request, permission denied, GPS timeout, expired token) → what the user sees → what is logged → is data safe? Any "silent failure" row is a gap the plan must close.

## 6. Tests
Map each new branch/flow to a test layer the project already uses (unit / integration / UI / e2e / widget). Name the commands. Integration/e2e runs need user permission — say so.

## 7. Task split
Vertical slices where possible; ≤ ~300 changed lines per task; shared files (package.json, pubspec.yaml, registries, PROGRESS.md, sync files) owned by exactly one task; dependencies explicit; parallel-safe only when ownership and runtime behaviour are independent.

## 8. Rollout
Deploy order (backend before app when the app depends on new fields), feature flags only if requested, what the user must do manually (indexes, env vars, store builds).
