# Changelog

## v0.1.0 — 2026-12-20
First release of oprime-agents.
- Agents: orchestrator, scout, planner, coder, tester, reviewer, shipper (models set in `kit.config.json`; default Kimi K3.1 Pro for coding/testing, Claude Sonnet for planning/review).
- Commands: `/feature`, `/fix`, `/resume`, `/task-review`, `/ship`, `/kit-init`, `/sync`, `/kit-config`.
- Skills: coding-rules, debugging, testing, review-core, review-next-api-security, review-react-ui, review-flutter, ui-ux, plan-architecture, cross-repo-sync, run-ledger.
- Commit gate: `ship.sh` verifies real reviewer session records (exact diff, full chain, final code = reviewed code, every file covered) before one-approval commit + push.
- No-commit snapshots during runs, per-task review packages, scoped re-reviews, 3-round fix cap, limit-aware `/resume`, optional cross-repo API sync.
