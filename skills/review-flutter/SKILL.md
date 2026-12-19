---
name: review-flutter
description: Review checklist for Flutter/Dart app code - Riverpod/state management, async + BuildContext lifecycle, offline storage and sync, permissions, secure storage, networking, widget performance, accessibility, l10n. Load when the diff touches .dart files.
---

# Flutter / Dart review

Adapted from ecc `flutter-reviewer` (MIT). Use with `review-core`. Read pubspec.yaml (versions, state management, router) and analysis_options.yaml first, and adapt to the project's chosen patterns — do not flag idiomatic use of its own state/routing approach.

## Critical
- **Secrets / tokens:** hardcoded keys; tokens or PII in plaintext `shared_preferences` / Hive instead of secure storage; tokens/PII in `print`/`debugPrint`/analytics/crash logs.
- **Networking:** cleartext HTTP; auth header sent to non-backend hosts; server error bodies shown raw to users.
- **Data loss in offline flows:** queued actions dropped on failure, overwritten, duplicated on retry without an idempotency key, or lost on app kill; local cache cleared before the server confirmed.
- **Auth/session:** expired/invalid token not handled (no logout/refresh path); protected routes reachable without a session (router redirect/guard).
- **Contract drift:** request/response fields that do not match the backend contract file (check the sync/contract doc when the diff touches API calls).

## Important
- **Async + lifecycle:** `BuildContext` used after `await` without `context.mounted`; `setState` after dispose; controllers, streams, timers, location/camera subscriptions not disposed/cancelled; futures ignored without `unawaited`.
- **State management (Riverpod etc.):** mutable state mutated in place; missing loading/error states (use the solution's async type and handle every variant); `ref.read` where reactivity is needed (or `ref.watch` in callbacks); providers not disposed/auto-disposed when they hold resources; business logic or API calls inside `build()`/widgets; generated code (`*.g.dart`) out of date with annotations.
- **Permissions & platform:** location/camera/biometric/notification permission denied or permanently denied paths handled; Android manifest / iOS Info.plist entries present for new capabilities; background/foreground transitions (app resume) handled for timers and location.
- **Device reality:** GPS accuracy/timeouts, slow or no network, low-end devices — retries bounded, timeouts set, user sees clear status.
- **Errors:** broad `catch (e)` swallowing errors; non-fatal errors reported to the crash reporter the app already uses; user-facing messages localized and friendly.
- **Tests:** changed providers/services/parsers have unit tests; changed widgets with existing widget tests updated.

## Minor
- Missing `const`; oversized `build()` (> ~80 lines) or `_buildX()` helpers instead of widgets; `ListView` instead of `.builder` for long lists; hardcoded colors/text styles instead of `Theme`; tap targets < 48px; missing semantic labels; hardcoded user-facing strings when the project uses l10n; `!` overuse; relative imports where the project uses `package:` imports.
