---
description: Fix a bug with root-cause debugging, a failing test first, and a Sonnet review. Usage /fix <bug description, error, or failing test>
agent: orchestrator
---
Run the orchestrator flow for a bug fix. Treat it as SMALL only if the cause is obvious and local; otherwise LARGE (scout + planner). The plan must name the reproduction (failing test or command) and the root cause hypothesis. Coders must load the `debugging` skill. Do not commit or push.

Bug: $ARGUMENTS
