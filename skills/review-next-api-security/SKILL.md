---
name: review-next-api-security
description: Review checklist for Next.js API routes, server code, middleware, NextAuth sessions, MongoDB access, multi-tenant scoping, cron jobs and payment webhooks. Load when the diff touches app/api, lib/, middleware, auth, or DB modules.
---

# Next.js API / server / data security review

Use with `review-core`. Read the project's CLAUDE.md auth section if the diff touches auth or roles — project rules there override this list. Read the installed Next.js / NextAuth versions from package.json before judging API usage.

## Critical — tenant isolation & access control
- **Tenant key from the session only.** The org/tenant key (e.g. `orgId` / owner id) and the acting user/worker id must come from `getServerSession` / the verified JWT / the verified bearer token — never from the request body, query, or headers the client controls. Every query on tenant data filters by it.
- **Both role layers checked.** Coarse `role` routing (middleware) is not enough: API routes and server actions must check the fine-grained role (e.g. a business role field, or the project's equivalent) for the operation. A new route without the same guard as its siblings is Critical.
- **IDOR:** fetching/updating by an id from the client without also matching tenant/owner → cross-tenant read/write.
- **Mobile/worker endpoints** use their own bearer-token verification helper; any route that trusts a `workerId`/`userId` from body/query instead of the verified token is Critical.
- **Middleware matchers:** new protected pages/routes actually covered by the matcher; onboarding/role redirects not bypassable.

## Critical — injection & data
- **Mongo operator injection:** request values passed straight into a filter/update (`{ email: body.email }` where `body.email` can be `{ "$ne": null }`). Require type checks / schema validation / explicit casting at the boundary. No `$where`, no string-built queries.
- **Mass assignment:** spreading the request body into an insert/update (`{ ...body }`) lets clients set role, tenant, status, amounts. Whitelist fields.
- **Secrets:** no keys/tokens in code, logs, error responses, or `NEXT_PUBLIC_*` vars.
- **Payments/webhooks (e.g. Stripe, Razorpay):** signature verified with the raw body and a constant-time compare before trusting the payload; amounts computed server-side, never taken from the client; idempotent handling of repeated webhooks.

## Important — correctness & robustness
- **Errors:** no swallowed errors (`catch {}` / returning `[]` or `null` on failure without logging); error responses do not leak stack traces or internal ids; consistent status codes with sibling routes.
- **Input validation** at the route boundary: required fields, types, enums, ranges, dates/time zones (IST vs UTC math), file type/size for uploads.
- **Multi-document writes** that must be consistent (ledger + balance, attendance + payroll) use the project's transaction or safe-ordering pattern; partial failure is handled.
- **Race conditions:** check-then-insert without a unique index or atomic upsert (duplicate attendance, double credits). Name the missing index; note indexes are often created manually — the change must document it where the project documents indexes.
- **N+1 / unbounded:** a query per item in a loop; list endpoints without limits/pagination where data grows.
- **DB module pattern:** new DB access goes through the project's module pattern (e.g. `lib/mongo/*` with its init/connection shape), not ad-hoc clients in routes.
- **Cron jobs:** idempotent (safe to re-run), test-mode scoping respected, no fixed-time assumptions that can corrupt running state.
- **Email/notifications:** sent after the write succeeds, not before; failures logged, not crashing the request.
- **Server-only code** (`server-only`, DB clients, secrets) never imported into client components.

## Evidence to request when missing
- A test proving the tenant/role guard rejects another tenant or a lower role (Important if absent on a new route).
- A test for each new validation rule on money, dates, or limits.
