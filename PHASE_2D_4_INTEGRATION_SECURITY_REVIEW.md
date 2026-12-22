# PHASE 2D.4 — Independent Flutter/Backend Integration Security Review (Read-Only)
## SOMA SMART Resource Manager

**Date:** 2026-12-22  
**Mode:** STRICT READ-ONLY review. No source/config/dependency/DB/secret/RLS/role/remote-function changes. No deploy. No real authentication. No expensive builds/tests rerun.

**Reviewed:**
- Flutter: `D:\jprojects\soma_smart_resource_mananger`
- Backend: `D:\jprojects\soma-smart\soma-smart\supabase\functions`
- Staging ref (context): `xjouxhpmojxpdjbqmstj`

**Inputs reviewed:** Phase 2D.1/2D.2/2D.3 reports and current source.

---

## Final verdict

**PASS WITH CONDITIONS**

Core auth architecture is substantially aligned: Flutter uses Supabase Auth (no service-role key, no shared code), sends Bearer token to backend `admin-session`, and backend protected endpoints enforce server-side JWT verification + DB admin-role check before service-role operations. However, logout revocation is not runtime-proven, and Flutter's verification error handling can sign out users on transient network failures.

---

## Findings (by severity)

### HIGH — Logout server-side revocation is not runtime-proven (code-level only)

**Files/evidence**
- `D:\jprojects\soma-smart\soma-smart\supabase\functions\admin-logout\index.ts:14-53` — verifies JWT (`getUser`), checks `profiles.role==='admin'`, then calls `adminClient.auth.admin.signOut(token, "global")`; returns `revoked:true/false`.
- `D:\jprojects\soma-smart\soma-smart\supabase\functions\_shared\db.ts:8-18` — creates service-role client using `https://esm.sh/@supabase/supabase-js@2` (unpinned major-version import).
- `D:\jprojects\soma_smart_resource_mananger\lib\data\services\supabase_auth_service.dart:96-114` — Flutter treats remote logout as best-effort and ignores response/body.

**Impact**
- Actual revocation of the intended Supabase session is unproven. If `admin.signOut` semantics differ for the deployed supabase-js/runtime version, token/session may remain valid server-side until expiry.
- Expired/invalid token path returns `{ok:true, revoked:false, reason:"session_already_invalid"}` with no revocation attempt (`admin-logout/index.ts:31-36`).

**Recommendation**
- Runtime-validate on staging with real admin sign-in: confirm post-logout token is rejected by `admin-session` and Supabase session is revoked. Pin supabase-js version in Edge Functions. Consider explicit revocation strategy for already-expired-token cases (if required by policy). Surface/log revocation=false in Flutter telemetry (no secrets).

### HIGH — Transient verification/network failure clears valid local session

**Files/evidence**
- `D:\jprojects\soma_smart_resource_mananger\lib\application\auth_controller.dart:92-130` — `_verifyCurrentSession` catches any non-`AuthFailure` exception (`catch (e)`) and then calls `signOutLocal()` and sets unauthenticated.
- `D:\jprojects\soma_smart_resource_mananger\lib\data\services\supabase_auth_service.dart:124-173` — `verifyAdministrator()` throws generic `AuthFailure('Could not verify administrator access (...)', code:'verification_failed')` for non-401/403 responses; HTTP timeouts/network exceptions propagate as exceptions.

**Impact**
- Offline startup or temporary backend/network outage during session restoration/refresh verification can wipe a previously valid persisted Supabase session, forcing unnecessary re-login and poor reliability.

**Recommendation**
- Distinguish unauthorized/forbidden from transient failures. For transient verification failures, keep local session and move to a recoverable "verification unavailable/offline" state (or retry) without local sign-out.

### MEDIUM — Authorization-denied state retains local Supabase session (by design) but has limited recovery controls

**Files/evidence**
- `D:\jprojects\soma_smart_resource_mananger\lib\application\auth_controller.dart:105-116` — 403/forbidden sets `authorizationDenied` without local sign-out (commented/tested as intentional).
- `D:\jprojects\soma_smart_resource_mananger\lib\app\router.dart:69-86` — `authorizationDenied` is not authenticated, so router redirects to `/login`; login screen shows denied state and sign-out button (`login_screen.dart:96-109`).

**Impact**
- Acceptable UX for explicit sign-out, but local session remains until user clicks sign out. If UI flow changes, risk of confusing state. Also denied users still hold a Supabase session locally (not admin-authorized by backend).

**Recommendation**
- Keep explicit sign-out UX but document this decision; ensure all protected actions remain server-verified (they are). Consider auto-clearing local session on 403 for least persistence.

### MEDIUM — Logout endpoint duplicates auth logic and uses service-role before admin authz completes

**Files/evidence**
- `D:\jprojects\soma-smart\soma-smart\supabase\functions\admin-logout\index.ts:14-45` — manual origin/bearer check, `makeServiceClient()`, `getUser()`, then profile role check.
- Compare with shared guard: `D:\jprojects\soma-smart\soma-smart\supabase\functions\_shared\auth.ts:35-107`.

**Impact**
- Logic drift risk (error mapping/behavior differences). Service-role client is created before role check (after token presence). No business data operation occurs before token verification, but this is less consistent than `requireAdminAuth`.

**Recommendation**
- Refactor logout to reuse shared guard pattern (or shared helper) for consistency; keep explicit revoked/invalid-token semantics.

### MEDIUM — Flutter remote logout ignores backend response

**Files/evidence**
- `D:\jprojects\soma_smart_resource_mananger\lib\data\services\supabase_auth_service.dart:96-114` — posts to `/admin-logout` and ignores response status/body; catches all exceptions.

**Impact**
- App cannot distinguish "revoked", "session_already_invalid", or "server_signout_failed" for diagnostics; may give false confidence in logs/debugging (none currently).

**Recommendation**
- Parse response when available; record non-sensitive outcome for diagnostics; still always local-sign-out.

### LOW — Supabase public config is hardcoded in source (public key, but environment-coupled)

**Files/evidence**
- `D:\jprojects\soma_smart_resource_mananger\lib\core\config\supabase_config.dart:1-10` — hardcoded staging URL/project ref/function URLs and public publishable key.
- `D:\jprojects\soma_smart_resource_mananger\lib\data\services\supabase_auth_service.dart:56-65` — uses `publishableKey: SupabaseConfig.anonKey`.

**Impact**
- Public anon/publishable key is not a service-role secret, but hardcoding staging config risks accidental staging/prod misconfiguration and makes environment switching harder.

**Recommendation**
- Move public config to build-time/env config per flavor (dev/staging/prod) without embedding service-role secrets.

### LOW — Potential auth-state verification race / duplicate verification

**Files/evidence**
- `D:\jprojects\soma_smart_resource_mananger\lib\application\auth_controller.dart:55-87` — bootstrap subscribes to auth changes then awaits `_refreshFromCurrentSession()`; listener also triggers `_refreshFromCurrentSession()` on authenticated/denied states.

**Impact**
- Duplicate verification calls/race on rapid auth events (token refresh/sign-in). No privilege escalation observed, but can cause flicker/unnecessary requests.

**Recommendation**
- Add in-flight guard/debounce for verification.

### LOW — Service/route tests do not cover real HTTP contract and some edge cases

**Files/evidence**
- `D:\jprojects\soma_smart_resource_mananger\test\auth_controller_test.dart` — mocks `AuthRepository` only; does not test `SupabaseAuthService` HTTP parsing/headers/timeouts.
- `D:\jprojects\soma_smart_resource_mananger\test\router_redirect_test.dart` — covers unauthenticated redirect and login->dashboard; no denied-state routing assertion, no restoring-state route guard assertion.

**Impact**
- Contract regressions (endpoint path/method/header/response parsing) may slip through.

**Recommendation**
- Add service tests with mocked `http.Client` for 200/401/403/500/network timeout; add router tests for denied/restoring states.

### INFORMATIONAL — Backend protected endpoints consistently use shared auth guard

**Evidence**
- `admin-dashboard/index.ts:6` GET, requires `requireAdminAuth`.
- `admin-messages/index.ts:6` POST.
- `admin-profiles/index.ts:8` POST.
- `admin-reports/index.ts:6` POST.
- `admin-resource/index.ts:17` POST.
- `admin-resource-list/index.ts:33` POST.
- `admin-session/index.ts:7` GET/POST.
- `admin-taxonomy/index.ts:6` POST.
- `admin-upload/index.ts:14` POST.
- `admin-login/index.ts:9-16` origin-gated, POST only, returns `410 legacy_login_disabled_use_supabase_auth`.
- `admin-logout/index.ts` has manual but present server-side token + admin-role checks.

### INFORMATIONAL — No service-role/shared-code/cookie fallback found in Flutter

**Evidence**
- No matches for `service_role/SERVICE_ROLE/ADMIN_ACCESS_CODE/admin_session_cookie/set-cookie` in `lib/**/*.dart`.
- Auth uses only Supabase public config + Bearer token to admin-session/admin-logout.

### INFORMATIONAL — Offline draft/local-file functionality not touched by auth changes

**Evidence (inspection)**
- Auth changes were limited to auth/router/app/shell/settings/tests and new auth files. Draft/data/local screens (`add_resource`, `offline_drafts`, `local_draft_repository`, `app_database`) were not modified except unused-import cleanup in `add_resource_screen.dart`.
- Existing draft model/migration tests still passed in reported Phase 2D.3 run (17 total tests passed).

---

## Backend integration contract check

- **Bearer token expected:** backend guard reads `Authorization: Bearer <token>` (`_shared/auth.ts:24-31`, `admin-logout/index.ts:7-12`). Flutter sends `Authorization: Bearer <accessToken>` for session verification and logout (`supabase_auth_service.dart:139-145`, `101-107`). ✅
- **admin-session path/method:** Flutter GET `/functions/v1/admin-session` (`supabase_config.dart`, `supabase_auth_service.dart:138-146`); backend allows GET/POST/OPTIONS (`admin-session/index.ts:7`) and returns `{ok:true,user_id,email,admin_profile_id,role:"admin"}` (`admin-session/index.ts:10-16`). ✅
- **admin-logout path/method:** Flutter POST `/functions/v1/admin-logout` with JSON `{}` (`supabase_auth_service.dart:100-109`); backend allows POST/OPTIONS (`admin-logout/index.ts:19-20`). ✅
- **401/403 semantics:** backend returns 401 for missing/invalid/expired token; 403 for forbidden/missing admin profile/blocked origin (`_shared/auth.ts:47-84`, `cors.ts:96-123`). Flutter maps 401/403 separately (`supabase_auth_service.dart:162-172`, `auth_controller.dart:105-120`). ✅
- **Role source:** DB `profiles.role` server-side (`_shared/auth.ts:69-84`, `admin-logout/index.ts:38-45`). Flutter never trusts local role. ✅
- **Service-role use:** created server-side via `makeServiceClient()` (`db.ts`), used after auth gate in protected endpoints / after checks in logout. ✅
- **Origin restrictions:** `requireAllowedOrigin`/`optionsResponse` used across endpoints; blocked origins return 403 `origin_not_allowed`. ✅
- **Legacy fallback:** no admin endpoint uses `session.ts`/cookie/code auth; `admin-login` returns 410. ✅

---

## Logout verification (inspection only)

- **Code-level confidence:** Medium. Implementation uses admin API `auth.admin.signOut(token, "global")` with error check and admin-role gate; this is not local-only client sign-out.
- **Runtime-proven:** **No.** No real staging login/logout/revocation test evidence. supabase-js is unpinned (`@supabase/supabase-js@2`), and expired-token path cannot revoke by presented JWT.
- **Claim:** Do **not** claim logout revocation is guaranteed until staged runtime verification confirms revoked session/token rejection.

---

## Tests/build review (reported, not rerun)

Reported by Phase 2D.3:
- `flutter analyze`: 0 warnings/errors (20 SDK deprecation infos)
- `flutter test`: 17 passed
- `flutter build windows`: pass
- `flutter build apk --debug`: pass

Assessment: good smoke coverage for controller/router basics, but missing service HTTP-contract tests and transient-network/session-recovery cases (see findings).

---

## Required conditions before production deployment

1. Runtime staging validation of admin login/restore/refresh/logout revocation (real account, no secrets logged).
2. Fix transient verification failure handling so offline/network errors do not clear valid local sessions.
3. Pin/confirm Supabase JS version used by Edge Functions and confirm `admin.signOut(jwt, scope)` behavior.
4. Add service-level HTTP contract tests and router denied/restoring-state tests.

**Review complete. Read-only. No files modified.**
