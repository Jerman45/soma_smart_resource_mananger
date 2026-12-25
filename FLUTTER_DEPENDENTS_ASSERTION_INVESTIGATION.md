# FLUTTER `_dependents.isEmpty` ASSERTION INVESTIGATION (Read-Only)
## SOMA SMART Resource Manager

**Date:** 2026-12-24  
**Mode:** Read-only investigation. No source/config/Supabase/DB/role/deploy changes.

**Reported assertion:** `package:flutter/src/widgets/framework.dart': Failed assertion: line 6286 pos 12: '_dependents.isEmpty': is not true.`

**Context:** appeared during testing after password-recovery implementation.

---

## 1) Evidence reviewed

- `PASSWORD_RECOVERY_IMPLEMENTATION_REPORT.md`
- Changed files: `lib/application/auth_controller.dart`, `lib/app/router.dart`, `lib/app/app.dart`, `lib/app/deep_link_listener.dart`, `lib/presentation/screens/auth/login_screen.dart`, `lib/presentation/screens/auth/reset_password_screen.dart`, `lib/data/services/supabase_auth_service.dart`, `lib/domain/repositories/auth_repository.dart`, `lib/core/config/supabase_config.dart`, `android/app/src/main/AndroidManifest.xml`, `windows/runner/main.cpp`, tests.
- Recent diff: only the password-recovery implementation files listed above (plus local test/repro temp files created and removed during this investigation).

## 2) Reproduction attempts (local)

I attempted to reproduce with widget tests using the real app/router/screens:

| Attempt | Result |
|---|---|
| Recovery event -> reset screen -> submit new password -> return to login | PASS (no assertion) |
| Open "Forgot password?" dialog, then emit recovery event while dialog open (router redirects away from login) | PASS (no assertion) |
| Existing auth/router tests | 35/35 PASS |

**I could not reproduce the assertion locally** with the provided information alone.

## 3) What the assertion means

`_dependents.isEmpty` on an `InheritedElement` (Framework line ~6286) fails when an inherited element is unmounted while widgets are still registered as dependents. Common causes:
- A widget remained dependently registered on an `InheritedWidget` during disposal/deactivation.
- Route/widget teardown order conflict (e.g. dialog/overlay route and underlying page route being removed during redirect).
- A `BuildContext`-dependent operation continuing across an async gap after navigation/disposal.

## 4) Password-recovery code paths inspected

### Suspect A (medium): forgot-password dialog + recovery redirect race
`lib/presentation/screens/auth/login_screen.dart` (`_forgotPassword`):
- Shows an `AlertDialog` via `showDialog(context: context)` (pushed on root navigator used by GoRouter/MaterialApp).
- Awaits dialog result.
- Then awaits `requestPasswordReset()` and calls `setState()` after `mounted` check.

If a recovery deep-link callback arrives while the dialog is open, `AuthController` emits `passwordRecovery` and GoRouter redirects `/login` -> `/reset-password`. That can remove the login page while the dialog is still active. The dialog uses inherited widgets (Material/Localizations/Theme). This is a plausible route-lifecycle race for the reported assertion, but I could not reproduce it in widget tests.

### Suspect B (low/medium): deep-link callback triggers state change during startup/build
`lib/app/deep_link_listener.dart`:
- `initState()` starts async `_init()`, subscribes to `uriLinkStream`, and gets initial link.
- On link, calls `authControllerProvider.notifier.handleAuthCallbackUri(uri)`.
- `handleAuthCallbackUri()` awaits `getSessionFromUrl()`; Supabase may emit `passwordRecovery` event; controller sets state; GoRouter redirect fires.

This is an async lifecycle-triggered navigation/state change. It can expose route teardown races, but not a direct provider misuse.

### Suspect C (low): AuthController side effect in `build()`
`lib/application/auth_controller.dart`:
- `build()` stores repo, registers `ref.onDispose`, calls `unawaited(_bootstrap())`, returns restoring state.
- `bootstrap` awaits initialize then mutates state later (async). This is not a synchronous state mutation during build, but side effects in `build()` are fragile in Riverpod Notifier.

### Suspect D (low): no evidence of GlobalKey reuse / duplicate subscriptions / ref-after-dispose
- Form keys are created per `State` instance.
- One auth subscription per controller; cancelled in `ref.onDispose`.
- Deep-link subscription cancelled in `dispose()`.
- No `ref` usage after widget dispose found; `mounted` checks exist after awaits in screens.

## 5) Root cause

**Not conclusively identified from available evidence.** The full stack trace was not provided, and local reproduction did not fail.

**Most likely area (ranked):**
1. GoRouter redirect removing `/login` while forgot-password `AlertDialog` is open (recovery callback arrives during dialog).
2. Deep-link initial-callback handling causing redirect during early app/router build.
3. Less likely: unrelated pre-existing route/widget issue exposed by new recovery redirect state.

## 6) Whether password recovery introduced it

**Possibly related, but not proven.** The password-recovery change introduced new navigation state (`passwordRecovery` -> `/reset-password`), deep-link callback handling, and a forgot-password dialog. These are plausible triggers for a route/dialog teardown race. No assertion was reproduced in existing/new tests.

## 7) Smallest safe correction (recommended)

1. Capture full stack trace from the failing run (`flutter run -v` / debug console) to identify the first app frame.
2. If stack points to login dialog redirect race: make forgot-password flow a dedicated route/screen (not modal dialog) or dismiss dialog before/when entering recovery mode; also guard `_forgotPassword` with an auth-state check after dialog.
3. Add widget test that opens forgot-password dialog, emits `passwordRecovery`, and pumps through redirect to confirm no framework assertion.

## 8) Regression tests required

- Open forgot-password dialog -> receive `PASSWORD_RECOVERY` event/deep-link callback -> router redirects to reset screen without assertion.
- Recovery deep-link arrives on app startup (initial link) before login interaction.
- Recovery deep-link arrives while login screen is busy.
- Complete reset -> sign out local -> redirected to login (already covered).

## 9) Notes

- Temporary reproduction tests created during this investigation were deleted.
- No source files were modified.
