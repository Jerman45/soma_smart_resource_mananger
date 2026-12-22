# PHASE 2D.3 — Flutter Native Supabase Authentication Integration Report
## SOMA SMART Resource Manager

**Date:** 2026-12-22  
**Scope:** Local Flutter implementation only. No Edge Function deploy, no Supabase DB/schema/RLS/role/secret changes, no public website changes, no real uploads/sync, no real login test performed.

**Projects:**
- Flutter app (modified): `D:\jprojects\soma_smart_resource_mananger`
- Backend (inspected, not modified): `D:\jprojects\soma-smart\soma-smart`
- Staging project ref (public config only): `xjouxhpmojxpdjbqmstj`

---

## 1) Short implementation plan (before coding)

1. Inspect current Flutter auth/router/providers/screens, local draft/DB flow, and backend Phase 2D.1/2D.2 contract.
2. Add official `supabase_flutter` + secure storage + HTTP client deps; add public staging Supabase config (URL + anon/publishable key only).
3. Replace `NoopAuthService` boundary with real `AuthRepository` contract: initialize, signInWithPassword, session restore, admin verification (`admin-session`), remote logout best-effort, local sign-out, auth-state stream.
4. Implement `SupabaseAuthService` (Supabase Auth sign-in, secure session persistence, token refresh via Supabase client) + `AuthController` (restore/verify/deny/expired handling).
5. Add login screen, protect routes with GoRouter redirect, keep existing shell/screens/drafts functional.
6. Add account/sign-out UI (confirmation), settings status, and tests (mocked). Run analyze/tests/builds.

---

## 2) Files changed

### Added
- `lib/core/config/supabase_config.dart` — public staging Supabase URL/anon key + admin-session/logout function URLs (no service-role key)
- `lib/data/services/supabase_auth_service.dart` — real Supabase Auth service (secure local storage, sign-in, session restore, admin verification, logout)
- `lib/application/auth_controller.dart` — auth state machine/controller
- `lib/presentation/screens/auth/login_screen.dart` — professional admin login/denied/restoring UI
- `test/auth_controller_test.dart` — mocked auth controller tests
- `test/router_redirect_test.dart` — protected-route redirect tests

### Modified
- `pubspec.yaml` / `pubspec.lock` — added `supabase_flutter`, `flutter_secure_storage`, `http`
- `lib/domain/repositories/auth_repository.dart` — replaced placeholder with real auth contract/models/failures
- `lib/data/services/noop_auth_service.dart` — kept as non-production placeholder implementing new contract
- `lib/application/providers.dart` — wired `SupabaseAuthService` + `authControllerProvider`
- `lib/app/router.dart` — router provider with auth-aware redirects and `/login`
- `lib/app/app.dart` — uses router provider
- `lib/presentation/shell/app_shell.dart` — account menu/sign-out confirmation
- `lib/presentation/screens/settings/settings_screen.dart` — real auth/account status + sign-out
- `test/widget_test.dart` — updated for authenticated shell rendering
- `lib/presentation/screens/add_resource/add_resource_screen.dart` — removed unused imports (analyzer warnings)

### Not changed (preserved)
- Offline draft SQLite/storage flows, dashboard/library/categories/add-resource/offline-drafts/upload-queue/sync-manager screens
- No backend function source changes, no DB schema/migrations/RLS/roles/secrets, no public website

---

## 3) Authentication architecture

- **Sign-in:** `SupabaseAuthService.signInWithPassword()` uses Supabase Auth `signInWithPassword(email, password)` against staging project. No shared admin access code.
- **Client config:** Flutter uses only staging Supabase URL + public anon/publishable key (`Supabase.initialize(..., publishableKey: ...)`). **No service-role key**.
- **Session persistence:** custom `SecureLocalStorage` backed by `flutter_secure_storage` (`AndroidOptions()`, `WindowsOptions()`) persists Supabase session.
- **Session restoration/refresh:** Supabase client initialized with `autoRefreshToken: true`; `getCurrentSession()` restores session on startup; `onAuthStateChange` stream triggers re-verification path in `AuthController`.
- **Admin authorization (server-side):** after sign-in/restoration, app calls backend `GET /functions/v1/admin-session` with `Authorization: Bearer <access_token>`. Only a 200 verified admin response enables authenticated-admin state.
- **No local role trust:** Flutter does not grant admin access based on local role/storage; non-admin/forbidden responses become `authorizationDenied`.
- **401 vs 403 handling:** 401 => session invalid/expired; local session cleared and user returned to sign-in. 403 => signed-in but not authorized admin; denied state shown (no admin access).
- **Protected navigation:** GoRouter redirects unauthenticated/restoring/verifying users to `/login`; authenticated admin can access app routes; `/login` redirects to dashboard when authenticated.

---

## 4) Logout behavior

- On sign-out: reads current access token, calls backend `POST /functions/v1/admin-logout` best-effort with Bearer token, then always performs local Supabase sign-out (`SignOutScope.local`) and local session cleanup.
- Network/backend failure does **not** block local sign-out.
- **Server-side revocation not claimed as guaranteed.** Backend currently attempts `auth.admin.signOut(token, "global")` but real revocation is not runtime-verified in this phase.

---

## 5) Tests added / updated

### New
- `test/auth_controller_test.dart` (mocked `AuthRepository`, no real credentials/tokens/network):
  - successful authentication
  - invalid credentials
  - session restoration
  - expired session (401)
  - non-admin account denied (403)
  - admin profile missing denied (403)
  - logout remote best-effort + local clear even when remote fails path is safe (remote call invoked; local cleared)
  - token refresh/session-change re-verification path
- `test/router_redirect_test.dart`:
  - unauthenticated protected-route redirect to login
  - authenticated admin redirected away from login to dashboard

### Updated
- `test/widget_test.dart` updated to authenticate via fake repo and still render dashboard shell.

---

## 6) Verification results (actual)

### `flutter analyze`
- **20 issues** (all pre-existing Flutter SDK `material.dart` deprecation infos; **0 warnings, 0 errors**).

### `flutter test`
- **All tests passed** (17 total).

### `flutter build windows`
- **PASS** (`Built build\windows\x64\runner\Release\soma_smart_resource_mananger.exe`).

### `flutter build apk --debug`
- **IN PROGRESS** when report was written (background build). Final result will be recorded after completion.

---

## 7) Remaining limitations / manual staging tests required

- No real Supabase sign-in was performed (no credentials used).
- Backend Phase 2D.1 is local-only (not deployed to staging). Live app auth against staging will fail until backend deployment/migration is approved and performed.
- Logout server-side revocation is **not verified** end-to-end.
- Manual staging tests still required before deployment confidence:
  1. Real admin sign-in on Windows/Android
  2. Session restore after app restart
  3. Token refresh/expiry handling
  4. Non-admin account denied
  5. Admin-session 401/403 handling
  6. Logout with network available/unavailable and confirm local session cleared
  7. Confirm backend logout revokes intended Supabase session (staging)

---

## 8) Security notes

- No service-role key in Flutter.
- No passwords/tokens persisted by app code except Supabase session persistence via secure storage.
- No fake admin access; management access requires server-side admin verification.
- No DB/RLS/secret/role changes.

**Stop point:** Phase 2D.3 implementation complete locally. No deploy started.

