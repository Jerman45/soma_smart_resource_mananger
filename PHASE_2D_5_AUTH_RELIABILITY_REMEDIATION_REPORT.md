# PHASE 2D.5 — Authentication Reliability and Security Remediation Report
## SOMA SMART Resource Manager

**Date:** 2026-12-22  
**Scope:** Local implementation only. No deploy, no real staging login, no Supabase secrets/DB schema/migration/RLS/role changes, no public website changes, no real uploads, no legacy DB object deletion.

**Projects:**
- Flutter: `D:\jprojects\soma_smart_resource_mananger`
- Backend (local source): `D:\jprojects\soma-smart\soma-smart`
- Staging ref (context): `xjouxhpmojxpdjbqmstj`

---

## Findings addressed

### 1) HIGH — Transient verification/network failure cleared valid local session

**Problem:** `AuthController._verifyCurrentSession` signed out locally on any non-`AuthFailure`/generic failure, so offline/network errors could wipe a valid persisted session.

**Correction:**
- Added `AuthFailure.isTransient` and transient classification in `SupabaseAuthService` (SocketException/TimeoutException/http.ClientException, 5xx as `server_unavailable`).
- `AuthController` now distinguishes:
  - **401 unauthorized/expired**: attempt Supabase SDK session refresh once (`refreshSession()`), retry verification once; if refresh fails definitively, clear local session and require sign-in.
  - **403 forbidden**: set `authorizationDenied` (no admin access), keep local session for explicit sign-out UX.
  - **Transient/network/server-unavailable/unknown verification failure**: set `verificationUnavailable`, **preserve local session**, block admin access, allow retry.
- Added `AuthFlowStatus.verificationUnavailable` + retry action.
- Router still blocks non-authenticated-admin states (including verificationUnavailable) from protected routes.
- Login screen shows verification-unavailable state with Retry / Sign out (no admin access granted).

**Files:** `lib/domain/repositories/auth_repository.dart`, `lib/data/services/supabase_auth_service.dart`, `lib/application/auth_controller.dart`, `lib/presentation/screens/auth/login_screen.dart`, `lib/presentation/screens/settings/settings_screen.dart`, `lib/app/router.dart` (existing guard behavior retained).

**Tests:** network failure during startup preserves session; retry after connectivity returns succeeds; expired token refresh+retry succeeds; expired token with failed refresh clears session; verification unavailable/forbidden blocked by router.

### 2) HIGH — Logout revocation not runtime-proven / dependency unpinned

**Problem:** backend used unpinned `https://esm.sh/@supabase/supabase-js@2` and logout revocation was not runtime-proven.

**Correction (local):**
- Pinned Supabase JS in backend service client to exact resolved version `2.121.0` (`supabase/functions/_shared/db.ts`).
- Kept explicit admin sign-out call `auth.admin.signOut(token, "global")` with error check and admin-role gate (`admin-logout/index.ts` already enforced; unchanged except prior Phase 2D.2/2D.5 context).
- Flutter logout remains best-effort remote call + **always local sign-out**; UI/state does not claim global revocation.
- Remote response is not treated as proof of revocation.

**Files:** `D:\jprojects\soma-smart\soma-smart\supabase\functions\_shared\db.ts`, existing `supabase/functions/admin-logout/index.ts` (reviewed), `lib/data/services/supabase_auth_service.dart`, `lib/application/auth_controller.dart`.

**Limitation:** runtime revocation still **not proven** (no deploy, no real staging login). Pin is based on currently resolved `@2` version.

### 3) MEDIUM — Race conditions / stale async verification overwriting newer state

**Problem:** older async verification could overwrite newer auth state.

**Correction:**
- Added operation generation guard (`_opGeneration`) and `_isCurrent` checks.
- Bootstrap no longer preempts user-initiated sign-in/sign-out.
- Sign-out invalidates pending operations and sets unauthenticated immediately; stale verification results cannot resurrect admin state.
- Listener-triggered refresh uses current-generation checks.

**Files:** `lib/application/auth_controller.dart`.

**Tests:** stale async result after logout does not grant admin access; logout clears local session.

### 4) LOW — Hardcoded staging config

**Problem:** staging URL/key hardcoded.

**Correction:**
- `SupabaseConfig` now reads public config from `--dart-define` (`SUPABASE_URL`, `SUPABASE_ANON_KEY`, `SUPABASE_PROJECT_REF`) with staging defaults to keep current staging behavior working.
- Service fails clearly when required public config is missing.
- No service-role key added. Public publishable key remains public config only.

**Files:** `lib/core/config/supabase_config.dart`, `lib/data/services/supabase_auth_service.dart`, `test/auth_service_contract_test.dart`.

**Build config docs (Windows/Android):**
- Windows: `flutter run/build windows --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=... --dart-define=SUPABASE_PROJECT_REF=...`
- Android: `flutter run/build apk --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=... --dart-define=SUPABASE_PROJECT_REF=...`
- If omitted, staging defaults are used (current behavior preserved).

### 5) Tests added/updated

**Updated:** `test/auth_controller_test.dart`, `test/router_redirect_test.dart`, `test/widget_test.dart`.

**Added/covered cases:**
- Network failure during startup preserves local session and blocks access (`verificationUnavailable`)
- Successful verification after connectivity returns (retry)
- Expired/invalid token triggers refresh then verifies successfully
- Expired token with failed refresh clears session
- Forbidden/non-admin and missing admin profile denied
- Logout remote best-effort + local clear
- Concurrent/stale async result does not overwrite newer logout state
- Router blocks unauthenticated, denied, verification-unavailable states; authenticated admin redirected away from login
- Config contract smoke test (URLs/https/no service_role string)

**Mocking:** fake repositories/mocked states only; no real credentials/tokens/network.

---

## Verification results (actual)

### Deno (backend source changed)
- Command: `deno test --allow-env --allow-net=deno.land,jsr.io _shared/auth_test.ts _shared/cors_test.ts _shared/util_test.ts _shared/session_test.ts`
- Result: **PASS** (`ok | 33 passed | 0 failed`)

### Flutter
- `flutter analyze`: **34 issues found** (all pre-existing SDK `material.dart` deprecation infos; **0 warnings, 0 errors**)
- `flutter test`: **PASS** (`26 tests passed`)
- `flutter build windows`: **PASS** (`Built build\windows\x64\runner\Release\soma_smart_resource_mananger.exe`)
- `flutter build apk --debug`: **PASS** (`Built build\app\outputs\flutter-apk\app-debug.apk`)

---

## Remaining limitations

- No real staging login/session refresh/logout revocation performed.
- Server-side logout revocation remains unproven at runtime.
- `admin-logout` still uses manual auth logic (role-checked) rather than shared `requireAdminAuth` helper; behavior is consistent but duplicated.
- Service HTTP contract tests are limited by Supabase platform-channel initialization in unit tests; controller/router tests cover state/contract behavior with mocks.
- Supabase public staging defaults remain in source for build continuity (public publishable config only; no service-role key).

**Stop point:** Phase 2D.5 complete locally. No deploy, no next phase started.
