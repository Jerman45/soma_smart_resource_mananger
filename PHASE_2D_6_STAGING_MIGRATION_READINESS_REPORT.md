# PHASE 2D.6 — Staging Migration Preparation & Final Deployment Readiness Review (Read-Only)
## SOMA SMART Resource Manager

**Date:** 2026-12-22  
**Mode:** STRICT READ-ONLY inspection/preparation. No deploy, no migrations, no DB writes, no secret changes, no role changes, no account creation, no real login, no uploads, no public website modifications. No credentials/tokens printed.

**Projects:**
- Flutter: `D:\jprojects\soma_smart_resource_mananger`
- Backend: `D:\jprojects\soma-smart\soma-smart`
- Staging Supabase project: `xjouxhpmojxpdjbqmstj` (SOMA SMART STAGING)

---

## Final verdict

**READY WITH CONDITIONS**

The local JWT backend and Flutter integration are architecturally ready for an explicit staging deployment authorization, but deployment must not proceed until the conditions below are accepted/handled.

---

## 1) Local backend verification (11 Edge Functions)

**Inspected:** all 11 admin functions in `D:\jprojects\soma-smart\soma-smart\supabase\functions\admin-*` plus `_shared/auth.ts`, `_shared/cors.ts`, `_shared/db.ts`, `_shared/util.ts`.

| Function | Auth guard | Notes |
|---|---|---|
| admin-dashboard | `requireAdminAuth(req,{allowMethods:"GET, OPTIONS"})` | Read-only stats after authz |
| admin-messages | `requireAdminAuth(req,{allowMethods:"POST, OPTIONS"})` | |
| admin-profiles | `requireAdminAuth(req,{allowMethods:"POST, OPTIONS"})` | Uses server-derived admin profile id |
| admin-reports | `requireAdminAuth(req,{allowMethods:"POST, OPTIONS"})` | |
| admin-resource | `requireAdminAuth(req,{allowMethods:"POST, OPTIONS"})` | Uses server-derived admin profile id |
| admin-resource-list | `requireAdminAuth(req,{allowMethods:"POST, OPTIONS"})` | |
| admin-session | `requireAdminAuth(req,{allowMethods:"GET, POST, OPTIONS"})` | Session restore/validation endpoint |
| admin-taxonomy | `requireAdminAuth(req,{allowMethods:"POST, OPTIONS"})` | |
| admin-upload | `requireAdminAuth(req,{allowMethods:"POST, OPTIONS"})` | File validation before storage upload |
| admin-logout | Manual origin+Bearer+server-side `getUser`+DB admin-role check | Best-effort `admin.signOut(token,"global")`; no shared guard reuse (known low-risk drift) |
| admin-login | Origin gate only; returns `410 legacy_login_disabled_use_supabase_auth` | No code auth, no session issuance |

**Confirmed:**
- Protected endpoints verify JWT server-side (`adminClient.auth.getUser(token)`) and verify admin role from DB (`profiles.role==='admin'`) on every protected request (`_shared/auth.ts`).
- Service-role client is created inside auth guard / after checks; service-role operations occur after authorization.
- CORS/origin restrictions preserved (`_shared/cors.ts`, `requireAllowedOrigin`).
- No legacy shared-code login/cookie fallback in admin endpoints (only comment in admin-login). `_shared/session.ts`/`ratelimit.ts` remain in source but are unused by admin endpoints.
- Supabase JS pinned: `_shared/db.ts` uses `@supabase/supabase-js@2.121.0`.
- Deno tests (last run in Phase 2D.5): **33 passed, 0 failed**.

**Residual backend note:** `admin-logout` duplicates auth logic (still checks token + admin role) instead of shared guard.

---

## 2) Flutter integration verification

**Inspected:** `lib/core/config/supabase_config.dart`, `lib/data/services/supabase_auth_service.dart`, `lib/application/auth_controller.dart`, `lib/app/router.dart`, `lib/presentation/screens/auth/login_screen.dart`, `lib/presentation/screens/settings/settings_screen.dart`, `pubspec.yaml`.

**Confirmed:**
- Supabase initialized with public URL + publishable/anon key only (`publishableKey`, no service-role key). Config supports `--dart-define` with staging defaults.
- Secure session persistence: `flutter_secure_storage` (`AndroidOptions()`, `WindowsOptions()`), `autoRefreshToken: true`.
- Admin verification mandatory after sign-in/restoration via backend `admin-session` Bearer token; no local role trust.
- 401 => refresh-once/retry-verification path then clear only on confirmed invalid session; 403 => denied.
- Transient network/server failures => `verificationUnavailable` state, local session preserved, protected routes blocked, retry available.
- Router blocks unauthenticated/restoring/verifying/denied/verification-unavailable states from protected routes.
- Logout: remote best-effort then local sign-out always; revocation not claimed.
- Offline draft/local file functionality untouched by auth remediation; existing tests pass.

**Flutter evidence (Phase 2D.5):** analyze 0 warnings/errors (SDK infos only), 26 tests passed, Windows build PASS, Android debug APK PASS.

---

## 3) Staging administrator account verification (read-only)

Read-only SQL query (non-sensitive columns only; no passwords/tokens/secret values) against staging project confirmed:
- 1 auth user exists with matching `public.profiles` row.
- IDs match (same UUID for auth user and profile).
- `profile_role='admin'`.
- `email_confirmed=true`.

**Conclusion:** existing staging administrator account appears structurally ready for Supabase Auth sign-in + backend admin-role check. (No real login performed; password validity not tested.)

---

## 4) Staging deployment inventory (PREPARE ONLY — DO NOT RUN)

### Current deployed staging inventory (observed via CLI, read-only)
Project: `xjouxhpmojxpdjbqmstj` (SOMA SMART STAGING). 11 active admin functions, all `verify_jwt=false`:
- admin-dashboard, admin-login, admin-logout, admin-messages, admin-profiles, admin-reports, admin-resource, admin-resource-list, admin-session, admin-taxonomy, admin-upload

### Functions to deploy (all 11)
1. admin-dashboard
2. admin-login
3. admin-logout
4. admin-messages
5. admin-profiles
6. admin-reports
7. admin-resource
8. admin-resource-list
9. admin-session
10. admin-taxonomy
11. admin-upload

### Exact deployment commands (when explicitly authorized)
Run from `D:\jprojects\soma-smart\soma-smart`:

```powershell
npx supabase functions deploy admin-dashboard --project-ref xjouxhpmojxpdjbqmstj --no-verify-jwt
npx supabase functions deploy admin-login --project-ref xjouxhpmojxpdjbqmstj --no-verify-jwt
npx supabase functions deploy admin-logout --project-ref xjouxhpmojxpdjbqmstj --no-verify-jwt
npx supabase functions deploy admin-messages --project-ref xjouxhpmojxpdjbqmstj --no-verify-jwt
npx supabase functions deploy admin-profiles --project-ref xjouxhpmojxpdjbqmstj --no-verify-jwt
npx supabase functions deploy admin-reports --project-ref xjouxhpmojxpdjbqmstj --no-verify-jwt
npx supabase functions deploy admin-resource --project-ref xjouxhpmojxpdjbqmstj --no-verify-jwt
npx supabase functions deploy admin-resource-list --project-ref xjouxhpmojxpdjbqmstj --no-verify-jwt
npx supabase functions deploy admin-session --project-ref xjouxhpmojxpdjbqmstj --no-verify-jwt
npx supabase functions deploy admin-taxonomy --project-ref xjouxhpmojxpdjbqmstj --no-verify-jwt
npx supabase functions deploy admin-upload --project-ref xjouxhpmojxpdjbqmstj --no-verify-jwt
```

**Do not use `--prune`.** Do not deploy public website. Do not run migrations.

### Required configuration / public env values
- Staging Supabase project ref: `xjouxhpmojxpdjbqmstj`
- Flutter public config: `SUPABASE_URL=https://xjouxhpmojxpdjbqmstj.supabase.co`, `SUPABASE_ANON_KEY=<staging publishable/anon key>`, `SUPABASE_PROJECT_REF=xjouxhpmojxpdjbqmstj` (defaults already present for staging build; override via `--dart-define`).
- Backend runtime secrets already expected server-side: `SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY` (Supabase-provided), `ALLOWED_ORIGIN` as configured. No new secrets required by JWT code.
- Legacy secrets (`ADMIN_ACCESS_CODE`, `ADMIN_PROFILE_ID`) may remain but are no longer used by new code; do not delete during migration.

### Required backups before any deploy
- `D:\jprojects\soma-smart-staging-backup\20261220_phase2a_predeploy\` (original pre-Phase-2A deployed source snapshot; missing admin-resource-list)
- `D:\jprojects\soma-smart-staging-backup\20261222_phase2d1_local_backend_backup\functions\` (pre-Phase-2D.1 local source including admin-resource-list custom-auth version) — preferred rollback source for current deployed custom-auth set
- Record current deployed function versions/hashes (already observed; re-capture before deploy).

### Post-deploy verification steps (after explicit authorization only)
1. `npx supabase functions list --project-ref xjouxhpmojxpdjbqmstj` — confirm all 11 ACTIVE.
2. Confirm admin-login returns 410 `legacy_login_disabled_use_supabase_auth` (no real credentials).
3. Confirm admin-session without bearer returns 401; with invalid bearer returns 401.
4. Real admin sign-in test (controlled): Supabase Auth sign-in + `admin-session` 200 + protected endpoint access.
5. Non-admin sign-in test: 403 forbidden, no admin access.
6. Expired/invalid session test: 401 and local re-auth path.
7. Logout test: local sign-out occurs; observe server-side revocation result (do not claim proven unless token is actually rejected afterward).
8. Public website student browsing smoke check (no changes expected).

---

## 5) Rollback preparation

### Preferred rollback source (current deployed custom-auth baseline)
`D:\jprojects\soma-smart-staging-backup\20261222_phase2d1_local_backend_backup\functions\` (contains 11 admin functions including admin-resource-list, old custom-auth code).

### Exact rollback commands (do not run now)
```powershell
# Restore source into working tree from backup (review diff first), then deploy restored files:
Copy-Item -Recurse -Force "D:\jprojects\soma-smart-staging-backup\20261222_phase2d1_local_backend_backup\functions\*" "D:\jprojects\soma-smart\soma-smart\supabase\functions\"

# Redeploy restored custom-auth functions (explicit authorization required)
npx supabase functions deploy admin-dashboard --project-ref xjouxhpmojxpdjbqmstj --no-verify-jwt
npx supabase functions deploy admin-login --project-ref xjouxhpmojxpdjbqmstj --no-verify-jwt
npx supabase functions deploy admin-logout --project-ref xjouxhpmojxpdjbqmstj --no-verify-jwt
npx supabase functions deploy admin-messages --project-ref xjouxhpmojxpdjbqmstj --no-verify-jwt
npx supabase functions deploy admin-profiles --project-ref xjouxhpmojxpdjbqmstj --no-verify-jwt
npx supabase functions deploy admin-reports --project-ref xjouxhpmojxpdjbqmstj --no-verify-jwt
npx supabase functions deploy admin-resource --project-ref xjouxhpmojxpdjbqmstj --no-verify-jwt
npx supabase functions deploy admin-resource-list --project-ref xjouxhpmojxpdjbqmstj --no-verify-jwt
npx supabase functions deploy admin-session --project-ref xjouxhpmojxpdjbqmstj --no-verify-jwt
npx supabase functions deploy admin-taxonomy --project-ref xjouxhpmojxpdjbqmstj --no-verify-jwt
npx supabase functions deploy admin-upload --project-ref xjouxhpmojxpdjbqmstj --no-verify-jwt
```

### Rollback confirmation
- `functions list` shows all 11 active.
- `admin-login` accepts POST with legacy code flow again (requires legacy secrets present) and no longer returns 410.
- `admin-session` behaves as custom-session endpoint again.

### Risks/limitations
- 20261220 predeploy backup lacks `admin-resource-list`; do not use it alone for full rollback.
- Rollback restores old code but does not change DB data. Legacy auth tables/RPCs remain in DB (untouched).
- If legacy secrets (`ADMIN_ACCESS_CODE`, `ADMIN_PROFILE_ID`) were removed later, rollback of old code would fail until restored.
- No rollback performed.

---

## 6) Public website isolation

- No public SOMA SMART website frontend files modified in Phase 2D.x.
- Student-facing resource browsing uses public website paths/functions unaffected by admin-edge-function auth migration.
- No public website deployment needed.
- No DB migration introduced.

---

## 7) Logout limitation (unresolved)

- Backend logout calls `auth.admin.signOut(token, "global")` on service-role client (pinned supabase-js `2.121.0`), checks errors, and gates by verified admin identity.
- This is **code-level plausible** but **not runtime-proven**. No real staging sign-in/logout revocation test was performed.
- Expired/invalid token path returns `revoked:false` (cannot revoke by presented JWT).
- Flutter always clears local session and does not claim global revocation.
- **Do not describe server-side revocation as verified until staged runtime evidence confirms revoked token/session is rejected.**

---

## Unresolved issues (must be reviewed before deploy)

1. **Logout server-side revocation not runtime-proven** (HIGH).
2. **Gateway JWT mode decision:** deployed functions are `verify_jwt=false`; new code verifies JWT internally. Keeping `--no-verify-jwt` matches current posture but leaves gateway open; switching requires compatibility confirmation.
3. **admin-logout uses duplicated manual auth logic** (low, but drift risk).
4. **Legacy unused source files remain** (`_shared/session.ts`, `ratelimit.ts`) — inert.
5. **Real staging login/refresh/logout/revocation not executed** (required by policy; must be done post-deploy under controlled test).
6. **Predeploy 20261220 backup missing admin-resource-list**; use 20261222_phase2d1 backup for full rollback baseline.

---

## Recommendation

**READY WITH CONDITIONS** for explicit staging deployment authorization only after acknowledging unresolved issues above (especially logout revocation runtime validation and gateway JWT decision). No deploy performed.
