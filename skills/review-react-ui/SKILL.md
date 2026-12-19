---
name: review-react-ui
description: Review checklist for React / Next.js client UI (.jsx/.tsx components, pages, hooks, forms) - hooks correctness, server/client boundary, rendering state, accessibility, React security. Load when the diff touches UI components or pages.
---

# React / Next.js UI review

Adapted from ecc `react-reviewer` (MIT) for JavaScript projects. Use with `review-core`. Read the React/Next versions from package.json; judge APIs against those versions.

## Critical
- **XSS:** `dangerouslySetInnerHTML` (or markdown rendering with raw HTML enabled) on user-controlled content without a sanitizer at the same call site; `href`/`src` from user data without blocking `javascript:` / `data:`.
- **Secrets in the client bundle:** `NEXT_PUBLIC_*` holding a private key/token; server-only modules (DB client, `server-only`, AWS/R2 credentials) imported into a `"use client"` file.
- **Hook rules:** hooks called conditionally, in loops, after an early return, or outside components/custom hooks.
- **Session tokens in localStorage/sessionStorage.**
- **Server Action / route handler called from UI without server-side auth** (UI hiding a button is not access control).

## Important
- **State mutation:** mutating arrays/objects then setting them (`arr.push(x); setArr(arr)`) — no re-render, stale UI.
- **Effects:** missing deps (or `exhaustive-deps` disabled without reason); effect used for derived state; missing cleanup (intervals, listeners, subscriptions, fetch without abort); stale closures in async handlers/intervals; effect chains that set state that triggers more effects.
- **Data loading states:** loading, empty, error all handled; the empty state is not shown before loading finishes; errors are shown to the user, not swallowed.
- **Lists:** `key={index}` on lists that reorder/insert/delete; duplicated state that can drift.
- **Props → state without reset:** state initialised from a prop that later changes (needs `key` or derivation).
- **Forms:** real `<form>` with submit handling; validation messages next to the field; disabled/pending state prevents double submit; values sent match what the user sees (assert on rendered value, not internal state).
- **Accessibility:** clickable `div`/`span` instead of `button`/`a`; inputs without labels; icon-only buttons without `aria-label`; images without `alt`; focus not trapped/restored in custom modals (Radix primitives handle this — flag only custom ones); color as the only signal; `target="_blank"` without `rel="noopener noreferrer"`.
- **Role-gated UI:** UI that hides actions by role must match the server-side checks (data-driven nav/sidebar entries carry the same role lists).
- **Tests:** changed components with existing UI tests have those tests updated; new interactive behaviour has a test at the project's UI test layer when one exists.

## Minor
- Over-memoization without a measured win; inline objects defeating `React.memo`; heavy work in render; components > ~200 lines that mix jobs; prop drilling > 3 levels; hardcoded colors/spacing instead of the project's Tailwind tokens/shadcn components; new UI primitives duplicating existing `components/ui/*`.
