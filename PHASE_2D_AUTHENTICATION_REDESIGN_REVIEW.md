# PHASE 2D — Authentication Redesign Review (Read-Only)
## SOMA SMART Resource Manager

**Date:** 2026-12-22  
**Mode:** STRICT READ-ONLY review. No source files modified, no Supabase secrets/config/roles/DB/policies changed, no functions deployed, no existing auth system deleted, no real login attempted.

**Projects inspected (read-only):**
- Flutter app: `D:\jprojects\soma_smart_resource_mananger`
- Website/backend: `D:\jprojects\soma-smart\soma-smart`
- Staging project ref (context): `xjouxhpmojxpdjbqmstj`

---

## 1) Current authentication architecture (as implemented)

### 1.1 Components
**Edge Functions (11 deployed):** `_shared`, `admin-dashboard`, `admin-login`, `admin-logout`, `admin-messages`, `admin-profiles`, `admin-reports`, `admin-resource`, `admin-resource-list`, `admin-session`, `admin-taxonomy`, `admin-upload`.

**Shared backend modules:**
- `supabase/functions/_shared/cors.ts` — origin evaluation/gate. Browser requests require exact `ALLOWED_ORIGIN` allowlist match (or localhost/127.0.0.1 only when unset). Missing Origin is treated as `native_no_origin` (transport-allowed, **not authenticated**). Blocked browser origins get 403.
- `supabase/functions/_shared/util.ts` — JSON/error helpers, constant-time compare, SHA-256 hex, secure token generator, conservative IP hash extraction.
- `supabase/functions/_shared/db.ts` — creates Supabase service-role client from `SUPABASE_URL` + `SUPABASE_SERVICE_ROLE_KEY` (`persistSession:false`, `autoRefreshToken:false`).
- `supabase/functions/_shared/session.ts` — custom session extraction/validation.

### 1.2 Login flow (`admin-login`)
1. Origin gate via `evaluateOrigin`; blocked browser origins rejected.
2. Accepts POST JSON `{ code }` only.
3. Hashes client IP (trusted platform headers only; conservative fallback hash) and performs read-only lockout check (`admin_login_lockouts`). Locked => 429.
4. Compares submitted code to `ADMIN_ACCESS_CODE` secret using constant-time comparison.
5. Records real outcome once via `admin_login_attempt(p_ip_hash,p_success)` RPC (5th failure triggers lockout server-side).
6. On success: calls `admin_login_reset`, requires `ADMIN_PROFILE_ID` secret, reads `admin_access_config.code_version`, generates random 256-bit token, stores SHA-256 hash in `admin_sessions` (8h expiry, profile id, code version, UA/IP hash), returns 200.
7. Response transport: sets `HttpOnly; Secure; SameSite=None; Max-Age=28800` cookie `admin_session` for browser flow. For `native_no_origin` requests only, also returns raw `session_token` + `token_type` + `expires_at` + `admin_profile_id` in JSON. Browser-originated requests receive no raw token.

### 1.3 Session validation (`_shared/session.ts`)
- Token source: `admin_session` cookie preferred; fallback `Authorization: Bearer <token>`.
- `validateSession`: hashes token, looks up `admin_sessions` by `token_hash`; rejects missing/invalid/revoked/expired.
- `validateSessionWithConfig`: also requires current `admin_access_config.code_version` match and confirms `profiles.id == session.admin_profile_id` has `role == 'admin'`.
- Any failure => unauthorized (generic).

### 1.4 Protected endpoint pattern (all admin functions except login/logout special case)
- `admin-dashboard`, `admin-messages`, `admin-profiles`, `admin-reports`, `admin-resource`, `admin-resource-list`, `admin-session`, `admin-taxonomy`, `admin-upload`: `requireAllowedOrigin` -> `makeServiceClient()` (service role) -> extract token -> `validateSessionWithConfig` -> reject 401 if invalid -> perform privileged operation with service-role client.
- `admin-logout`: origin gate + service role; revokes session by token hash best-effort and clears cookie (does not require valid session).
- `admin-login`: origin gate + service role; issues session.
- No function uses Supabase Auth JWT (`auth.getUser`/`getClaims`) or anon/user-context client.

### 1.5 DB/RLS model relevant to admin auth
- `public.profiles`: includes `id uuid` (auth user id FK), `role` check (`student|admin`). `is_admin()` returns true when current `auth.uid()` has profile role `admin`.
- RLS policies (initial schema) gate admin management/read access using `public.is_admin()` for profiles/categories/subjects/resources/reports/messages/downloads/storage. Public/student access remains limited (published/active/read rules as defined).
- Admin access foundation migration (`202612160001_admin_access_foundation.sql`) created:
  - `admin_sessions` (token hash unique, admin_profile_id FK to profiles, expires/revoked/code_version/IP/UA). RLS enabled, **no anon/authenticated policies**; grants revoked from public/anon/authenticated.
  - `admin_login_attempts`, `admin_login_lockouts` (RLS enabled, no policies, revoked from public/anon/authenticated).
  - `admin_access_config` (id=1 code_version metadata only; no code/hash). RLS enabled, no policies.
  - RPCs `admin_login_attempt`, `admin_login_reset` SECURITY DEFINER, locked down to `service_role` only.
- Service-role Edge Functions bypass RLS and operate by design.

### 1.6 Current Flutter auth boundary
- `lib/domain/repositories/auth_repository.dart`: minimal interface (`isAuthenticated()`, `signOut()`, `statusLabel`) with explicit note: no fake admin access; real Supabase Edge Function auth to be connected after staging ADMIN_PROFILE_ID issue.
- `lib/data/services/noop_auth_service.dart`: always unauthenticated, no backend calls.
- `pubspec.yaml`: no `supabase_flutter`, no HTTP client package, no `flutter_secure_storage`/secure storage dependency. Current app is offline-first/local-only.

### 1.7 Deployment/runtime context (from Phase 2A evidence)
- All 11 functions deployed to staging `xjouxhpmojxpdjbqmstj` with `--no-verify-jwt` (remote inventory showed `verify_jwt:false` for all 11). JWT verification is not enforced at gateway for these functions.
- Staging secret-name inspection (names only) previously found `ADMIN_ACCESS_CODE` present, `ADMIN_PROFILE_ID` absent, `SUPABASE_URL` present, `SUPABASE_SERVICE_ROLE_KEY` present, `ALLOWED_ORIGIN` present.
- Staging admin profile verification (read-only) found exactly 1 profile with `role='admin'` (id `f777de6b-c117-46ee-b3ce-8cffba00c6bd`).

---

## 2) Proposed Supabase Auth architecture (native admin account)

### 2.1 Target design
1. **Admin sign-in (Flutter):** administrator signs in with existing Supabase Auth account (email/password) via Supabase Auth (`supabase_flutter` / GoTrue). No shared access code.
2. **Supabase Auth verifies account:** Supabase issues access/refresh tokens (and session) according to project Auth settings.
3. **Flutter stores session securely:** `supabase_flutter` session persistence uses secure local storage (platform-appropriate; on mobile secure storage; on desktop needs explicit secure/local storage adapter choice). App keeps only Supabase session; never service-role key.
4. **Backend verifies authenticated user:** each protected admin Edge Function extracts bearer access token and verifies it server-side with Supabase Auth (`auth.getUser(token)` or JWT claims verification using project JWT secret/JWKS as appropriate). Do not trust client-provided role/profile IDs.
5. **Backend verifies admin role server-side:** after token verification, resolve user id and confirm admin authorization using server-side trusted data (`profiles.role='admin'` for that user id, via service-role query or a tightly scoped SQL/RPC). Deny if missing/not admin.
6. **Protected operations only for authorized admins:** only after steps 4-5 pass may function use service-role client for privileged DB/storage operations.

### 2.2 Suggested trust boundary
- **Flutter (untrusted):** may hold user session tokens only; sends bearer token. No service-role key, no admin decision.
- **Supabase Auth (trusted identity provider):** authenticates credentials and issues JWT/session.
- **Edge Function (trusted enforcement point):** verifies JWT, checks admin role on every request, then performs privileged action.
- **Database (trusted data/policy):** profiles/RLS remain source of role truth; service role bypasses RLS only inside trusted backend.

### 2.3 Role-check source of truth
- Continue using existing `public.profiles.role` (`admin`/`student`) as role source, but checked server-side against the authenticated `user.id` from verified JWT. Do not accept role from client payload.
- `public.is_admin()` remains useful for RLS policies based on `auth.uid()`; this aligns naturally with real Supabase Auth sessions.

---

## 3) Security implications

### 3.1 Improvements
- Removes shared secret code (`ADMIN_ACCESS_CODE`) and shared-profile binding (`ADMIN_PROFILE_ID`) from admin authentication path.
- Eliminates custom session-token issuance/storage/rotation complexity for admin auth.
- Uses per-user identity (auditable user id/email) instead of shared code.
- Supabase Auth provides standard password verification, token expiry/refresh, and session revocation primitives.
- Aligns backend identity with DB `auth.uid()`/RLS model.

### 3.2 Risks / security requirements
- **Do not trust Flutter role claims.** Role must be resolved server-side from DB/profile after JWT verification.
- **Do not expose service-role key** to Flutter/mobile/desktop.
- **Verify on every protected request.** Every admin function must verify JWT and admin role before any privileged service-role operation.
- **Gateway JWT setting:** currently functions are deployed with `verify_jwt:false`. If kept false, functions MUST perform full JWT verification internally. If switched to true, confirm Supabase gateway verification behavior for the project’s JWT/JWKS setup and still perform server-side admin-role check. Defense in depth is preferred (gateway + internal verification/claims handling), but role check is mandatory either way.
- **Unauthorized authenticated users:** any logged-in non-admin Supabase user must get 401/403 and no service-role action.
- **CORS/origin:** keep strict browser-origin allowlist for browser calls; do not use Origin as auth. Native no-Origin requests remain possible transport but still require valid bearer JWT and admin role.
- **Session storage:** desktop secure storage must be chosen carefully (`supabase_flutter` persistence adapters differ by platform). Tokens must not be logged.
- **Account safety:** existing admin account must have known recovery path/MFA/password policy as appropriate; otherwise migration can lock out admin.
- **RLS unchanged:** keep existing RLS policies; do not weaken them. Edge Functions should continue using service role only after authorization.

---

## 4) Required backend changes (for future implementation phase; NOT performed)

1. **Auth verification primitive (shared):**
   - Add shared helper to extract bearer token and verify Supabase user server-side (e.g., `admin.auth.getUser(token)` using service-role client, or verified claims). Return authenticated `user.id`/email only as needed.
   - Add shared helper `requireAdminUser(req)` that: origin gate -> token present -> verified Supabase user -> profile role is `admin` -> returns admin context (`userId`, profile id = userId, optional session metadata).

2. **Protect all admin endpoints:**
   - Replace `extractSessionToken + validateSessionWithConfig` custom-session checks in `admin-dashboard/messages/profiles/reports/resource/resource-list/session/taxonomy/upload` with Supabase-JWT + admin-role check.
   - Keep `requireAllowedOrigin` (or equivalent strict CORS gate).
   - Keep service-role client only after authorization.

3. **Login/logout/session endpoints redesign:**
   - `admin-login`: remove access-code comparison/rate-limit/session issuance logic. Either remove endpoint and let Flutter use Supabase Auth directly, or convert to a thin “whoami/admin check” endpoint.
   - `admin-session`: convert to return verified Supabase user/admin profile status (no custom session table). Useful for Flutter bootstrap.
   - `admin-logout`: either remove (Flutter signs out via Supabase Auth) or keep as no-op/revocation helper; server-side token revocation depends on Supabase Auth capabilities/policy.

4. **Secrets/config cleanup (after migration):**
   - Remove dependency on `ADMIN_ACCESS_CODE` and `ADMIN_PROFILE_ID` once new auth is live.
   - Keep `SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY`, `ALLOWED_ORIGIN`.
   - Revisit `admin_access_config`/`admin_sessions`/`admin_login_attempts`/`admin_login_lockouts`/RPCs: retire only after confirmed no longer used.

5. **JWT verification deployment mode:**
   - Decide per-function JWT enforcement. Preferred: enforce JWT at gateway where compatible (`verify_jwt=true`) and still verify user/role internally. If any endpoint must remain no-verify at gateway, internal verification becomes mandatory.
   - Update deployment docs/commands accordingly.

6. **Audit/logging (recommended):**
   - Log admin actions by authenticated user id (server-derived), not shared admin profile secret.

---

## 5) Required Flutter changes (for future implementation phase; NOT performed)

1. **Dependencies:** add `supabase_flutter` (or supabase client) and a secure session persistence strategy; add HTTP client only if not using Supabase functions invoke helpers.
2. **AuthRepository redesign:** implement real methods (e.g., `signIn(email,password)`, `signOut()`, `currentSession()`, `isAuthenticated()`, `isAdmin()`, `authStateChanges()`). No fake admin access.
3. **NoopAuthService replacement:** real SupabaseAuthService implementing interface; keep interface boundary.
4. **Secure storage/session restore:** initialize Supabase client with secure storage/persisted session; restore session on startup; handle expired refresh tokens.
5. **Admin role check in UI:** after sign-in, call backend/admin-session (or query profile through authorized path) to confirm admin role before enabling admin operations. UI check is convenience only; backend remains authority.
6. **API calls to Edge Functions:** include `Authorization: Bearer <supabase_access_token>` on protected requests; handle 401 refresh/re-login.
7. **Login UX:** email/password form for existing admin account; clear errors; no shared access code.
8. **Logout/expiry:** sign out from Supabase Auth and clear local session; handle token refresh/expiry gracefully.
9. **Config:** staging/prod Supabase URL/anon key configuration (anon key is public client key; never service-role key).

---

## 6) Migration sequence (safe, no lockout)

1. **Preparation (read-only/verification):** confirm existing admin can authenticate via Supabase Auth (known email/password, email confirmed/reset path available). Confirm admin `profiles.role='admin'` for that auth user id (staging already has exactly 1 admin profile).
2. **Design/implement in code (not deployed):** add new JWT+role auth path in backend shared code and Flutter auth service behind feature flag/parallel endpoint.
3. **Staging secret/config readiness:** ensure no new secrets expose service role; keep existing secrets during transition.
4. **Deploy transitional backend:** deploy new auth-verifying functions while keeping old login path temporarily available but not used by new app build; or add parallel `admin-session-v2`/compatibility layer. Avoid big-bang removal.
5. **Test staging with real admin account:** sign-in, session restore, admin check, protected function calls, non-admin denial, expired-session/logout behavior.
6. **Deploy Flutter admin app update:** switch app to Supabase Auth flow.
7. **Observe:** verify logs/errors; confirm no admin lockout.
8. **Cleanup after stability window:** remove ADMIN_ACCESS_CODE/ADMIN_PROFILE_ID dependency, custom admin_sessions/login endpoints/RPCs/tables only after rollback window and data/export review.

**Lockout prevention controls:**
- Do not delete/rotate old auth until new auth proven.
- Keep documented admin recovery (password reset/email access).
- Have one tested rollback build/deploy ready.

---

## 7) Rollback plan

- Keep existing custom-auth code path and secrets (`ADMIN_ACCESS_CODE`, `ADMIN_PROFILE_ID`) intact until migration verified.
- If new flow fails, revert Flutter to prior release and redeploy previous Edge Function bundle (backup already exists for Phase 2A deployment set: `D:\jprojects\soma-smart-staging-backup\20261220_phase2a_predeploy\`).
- Do not drop admin session tables/RPCs during migration.
- Because no DB schema changes are required for initial Supabase Auth adoption (profiles/auth users already exist), rollback is primarily app + function redeploy.

---

## 8) Risks and recommendations

### Risks
- **Admin account readiness unknown:** admin may not know password or email confirmation state; could cause lockout.
- **JWT verification mode mismatch:** leaving `verify_jwt:false` without robust internal verification would be unsafe; enabling gateway verification without accounting for function invocation patterns can break clients.
- **Desktop token storage:** must ensure secure/persistent storage choice for Windows.
- **Partial migration:** mixing old custom session and new Supabase JWT across endpoints can create confusing auth failures.
- **Service-role blast radius:** protected functions still use service role; missing role check would be critical.
- **CORS/native behavior:** must preserve existing native Bearer support while changing token type.

### Recommendations
- Prefer **Supabase Auth JWT + server-side admin role check** on every protected endpoint.
- Make backend the sole authority: verify JWT, resolve user id, check `profiles.role='admin'` server-side per request.
- Keep origin gate (`ALLOWED_ORIGIN`) and existing CORS model.
- Use a dedicated shared auth guard to avoid per-function drift.
- Add explicit non-admin test case (authenticated but not admin => denied).
- Keep rollout staged: staging first, then production.
- Do not remove old auth components until new flow passes real staging sign-in and protected-action tests.

---

## 9) Inspection evidence (read-only)

- Backend functions inspected: `admin-login`, `admin-session`, `admin-logout`, `admin-resource-list`, `admin-resource`, and pattern-confirmed across all `admin-*` via grep; shared `session.ts`, `cors.ts`, `db.ts`, `util.ts`; `supabase/config.jsonc`.
- Migrations inspected: `202611040001_initial_schema.sql` (profiles/roles/RLS/is_admin), `202612160001_admin_access_foundation.sql` (custom session/rate-limit/lockout tables + RPCs).
- Flutter inspected: `lib/domain/repositories/auth_repository.dart`, `lib/data/services/noop_auth_service.dart`, `pubspec.yaml` (no Supabase/HTTP/secure-storage deps).
- Prior Phase 2A evidence referenced: staging deployment `verify_jwt:false` inventory, secret-name presence (names only), admin profile count/ID verification.

**No changes made. Review only.**
