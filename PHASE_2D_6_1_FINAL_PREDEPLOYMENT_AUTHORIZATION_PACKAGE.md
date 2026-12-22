# PHASE 2D.6.1 — Final Predeployment Corrections & Authorization Package
## SOMA SMART Resource Manager

**Date:** 2026-12-22  
**Mode:** Read-only inspection/preparation + no runtime/deploy actions. No deploy, no real login, no secrets/DB/RLS/role changes, no account creation, no public website changes, no backup modification.

**Projects:**
- Flutter: `D:\jprojects\soma_smart_resource_mananger`
- Backend: `D:\jprojects\soma-smart\soma-smart`
- Staging ref: `xjouxhpmojxpdjbqmstj`

---

## Verdict

**READY FOR EXPLICIT DEPLOYMENT AUTHORIZATION** (with required post-deploy runtime validation conditions listed below)

The code-level migration is ready for an explicitly authorized staging deployment. Server-side logout revocation remains unproven by runtime evidence and must be validated after deployment.

---

## 1) Logout implementation review

**Inspected:** `supabase/functions/admin-logout/index.ts`, `supabase/functions/_shared/auth.ts`.

**Decision:** **Do NOT refactor logout to reuse `requireAdminAuth` now.** Existing implementation left unchanged.

**Why reuse is unsafe / not clean:**
- `requireAdminAuth` returns 401 (`invalid_token`/`session_expired`/`missing_authorization`) for missing/invalid/expired JWTs. Current logout intentionally returns `200 {ok:true, revoked:false, reason:"session_already_invalid"}` when the presented token is invalid/expired, so client local sign-out can proceed with an explicit server response. Reusing the guard would change this contract.
- `requireAdminAuth` does not expose the raw bearer token. Logout needs the exact presented JWT for `adminClient.auth.admin.signOut(token, "global")`.
- Forcing reuse would require guard API changes or behavioral changes to logout semantics. Both are unnecessary risk before migration.

**Preserved by current logout:** origin gate, POST-only, Bearer-token-only, server-side `getUser` verification, DB admin-role verification before privileged admin API, best-effort remote revocation attempt, explicit error handling (`server_signout_failed`), local Flutter sign-out still always performed by client.

---

## 2) Gateway JWT configuration

**Decision (initial migration): retain `verify_jwt=false` for all 11 functions.**

**Rationale:**
- Matches current deployed staging posture (all 11 currently deployed with `verify_jwt=false`).
- Avoids gateway/JWT-setting incompatibility during migration.
- The mandatory auth/authz boundary is **server-side `requireAdminAuth`** (or equivalent explicit server checks in logout): Bearer JWT verified via Supabase Auth server-side + DB `profiles.role==='admin'` check on every protected request.
- No protected function relies solely on gateway configuration. Service-role operations happen only after server-side authz.

**Post-migration hardening (separate, after validation):** consider enabling gateway JWT verification as defense-in-depth once Supabase JWT settings are confirmed compatible.

---

## 3) Rollback verification

**Backup inspected (not modified):** `D:\jprojects\soma-smart-staging-backup\20261222_phase2d1_local_backend_backup\functions\`

### Contents verified
All 11 admin functions present:
- admin-dashboard/index.ts
- admin-login/index.ts
- admin-logout/index.ts
- admin-messages/index.ts
- admin-profiles/index.ts
- admin-reports/index.ts
- admin-resource/index.ts
- admin-resource-list/index.ts
- admin-session/index.ts
- admin-taxonomy/index.ts
- admin-upload/index.ts

Shared files present (8): `_shared/cors_test.ts`, `_shared/cors.ts`, `_shared/db.ts`, `_shared/ratelimit.ts`, `_shared/session_test.ts`, `_shared/session.ts`, `_shared/util_test.ts`, `_shared/util.ts`.

### Integrity (SHA-256 recorded, first 16 hex chars shown)
Shared:
- cors_test.ts `290E276FC80993BD`
- cors.ts `9C6FDC73216DE691`
- db.ts `043EEE884B4FA2B0`
- ratelimit.ts `BA5F26A87B3FA1DA`
- session_test.ts `E9257AF800792C3D`
- session.ts `0DE8D2002FBBD10A`
- util_test.ts `B27493B9F318DAFB`
- util.ts `02D13FB256CD48D9`

Functions:
- admin-dashboard/index.ts `E7449681DC3BD6BB`
- admin-login/index.ts `67D1FC15FFF4E2EB`
- admin-logout/index.ts `4224A0565E220F48`
- admin-messages/index.ts `BCA9E00EE8179BF6`
- admin-profiles/index.ts `6A352ED2E2139D69`
- admin-reports/index.ts `A32D5C4AFBBF8A4D`
- admin-resource/index.ts `09CE07ED930F290B`
- admin-resource-list/index.ts `2E38DEF4C34722D6`
- admin-session/index.ts `91338AB641436AC3`
- admin-taxonomy/index.ts `F76E1773102D64E6`
- admin-upload/index.ts `B884A8B12BF9E3BB`

**Sanity check:** backup `admin-login` contains legacy `ADMIN_ACCESS_CODE` flow (expected). Backup not modified.

### Exact rollback commands (DO NOT RUN unless explicitly authorized)
```powershell
# 1) Restore backup source into working tree (review diff first)
Copy-Item -Recurse -Force "D:\jprojects\soma-smart-staging-backup\20261222_phase2d1_local_backend_backup\functions\*" "D:\jprojects\soma-smart\soma-smart\supabase\functions\"

# 2) Redeploy restored custom-auth functions (no --prune)
cd D:\jprojects\soma-smart\soma-smart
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

Rollback uses no `--prune`. Rollback requires legacy secrets (`ADMIN_ACCESS_CODE`, `ADMIN_PROFILE_ID`) to remain available.

---

## 4) Deployment command review (DO NOT EXECUTE)

Run from `D:\jprojects\soma-smart\soma-smart` (reviewed source). Every command targets staging ref and includes `--no-verify-jwt`; none uses `--prune`.

```powershell
cd D:\jprojects\soma-smart\soma-smart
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

---

## 5) Final security checklist

- [x] No service-role key in Flutter (public URL/anon key only).
- [x] No shared-code authentication fallback active in admin endpoints (admin-login returns 410).
- [x] Every protected function verifies JWT and admin role server-side; service-role ops after authz.
- [x] Public website source unchanged by this phase.
- [x] Existing administrator account untouched (read-only verification only).
- [x] Offline draft functionality untouched.
- [x] No deploy executed. No real login. No secrets/DB/RLS/role changes.

---

## Required post-deploy runtime validation (after explicit authorization)

1. Real admin sign-in (Supabase Auth) + `admin-session` 200.
2. Non-admin denied (403).
3. Invalid/expired token rejected (401) and Flutter re-auth path.
4. Logout: local sign-out works; confirm server-side revocation by proving post-logout token/session is rejected (runtime evidence required).
5. Public website student browsing unaffected.

**Stop point:** Phase 2D.6.1 complete. Awaiting explicit user authorization for staging deployment.
