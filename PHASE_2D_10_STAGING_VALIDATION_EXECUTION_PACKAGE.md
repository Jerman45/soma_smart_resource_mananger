# PHASE 2D.10 — Staging Validation Execution Package (Preparation Only)
## SOMA SMART Resource Manager

**Date:** 2026-12-23  
**Mode:** READ-ONLY preparation. No deployment, no remote Supabase operations, no secrets access, no DB/RLS/account/role changes, no public website changes, no backup modification, no source-code modifications.

**Projects:**
- Backend: `D:\jprojects\soma-smart\soma-smart`
- Flutter: `D:\jprojects\soma_smart_resource_mananger`
- Staging ref: `xjouxhpmojxpdjbqmstj`

**Reports reviewed:** Phase 2D.7, 2D.8, 2D.9 (+ Phase 2D.6.1 context).

---

## 1) Source/backup verification (local evidence)

### Reviewed implementation (current source)
- All 11 admin endpoints present under `supabase/functions/admin-*/index.ts`.
- 9 protected endpoints + `admin-session` use `requireAdminAuth` (server-side `getUser` + DB `profiles.role==='admin'`, service-role only after authz).
- `admin-logout` uses manual but equivalent checks (origin, Bearer, server-side `getUser`, DB admin-role check) then `admin.signOut(token,'global')` best-effort.
- `admin-login` returns `410 legacy_login_disabled_use_supabase_auth` (no shared-code fallback).
- No `extractSessionToken`/`validateSessionWithConfig` in admin endpoints.
- `_shared/db.ts` uses static import: `import("https://esm.sh/@supabase/supabase-js@2")` (template-literal/pin removed).

### Rollback backup verified
`D:\jprojects\soma-smart-staging-backup\20261222_phase2d1_local_backend_backup\functions\` contains all 11 admin functions + 8 shared files:
- Shared: `cors_test.ts`, `cors.ts`, `db.ts`, `ratelimit.ts`, `session_test.ts`, `session.ts`, `util_test.ts`, `util.ts`
- Functions: `admin-dashboard`, `admin-login`, `admin-logout`, `admin-messages`, `admin-profiles`, `admin-reports`, `admin-resource`, `admin-resource-list`, `admin-session`, `admin-taxonomy`, `admin-upload` (each `index.ts`)

Backup not modified.

---

## 2) Exact deployment commands (STAGING ONLY — DO NOT RUN without explicit authorization)

Run from `D:\jprojects\soma-smart\soma-smart`. Deploy one function at a time. No `--prune`. No production.

```powershell
cd D:\jprojects\soma-smart\soma-smart

# Preconditions (read-only)
npx supabase projects list
npx supabase functions list --project-ref xjouxhpmojxpdjbqmstj
Test-Path "D:\jprojects\soma-smart-staging-backup\20261222_phase2d1_local_backend_backup\functions\admin-dashboard\index.ts"

# Deploy (explicit authorization required before each command batch)
npx supabase functions deploy admin-dashboard --project-ref xjouxhpmojxpdjbqmstj --no-verify-jwt --yes
npx supabase functions deploy admin-login --project-ref xjouxhpmojxpdjbqmstj --no-verify-jwt --yes
npx supabase functions deploy admin-logout --project-ref xjouxhpmojxpdjbqmstj --no-verify-jwt --yes
npx supabase functions deploy admin-messages --project-ref xjouxhpmojxpdjbqmstj --no-verify-jwt --yes
npx supabase functions deploy admin-profiles --project-ref xjouxhpmojxpdjbqmstj --no-verify-jwt --yes
npx supabase functions deploy admin-reports --project-ref xjouxhpmojxpdjbqmstj --no-verify-jwt --yes
npx supabase functions deploy admin-resource --project-ref xjouxhpmojxpdjbqmstj --no-verify-jwt --yes
npx supabase functions deploy admin-resource-list --project-ref xjouxhpmojxpdjbqmstj --no-verify-jwt --yes
npx supabase functions deploy admin-session --project-ref xjouxhpmojxpdjbqmstj --no-verify-jwt --yes
npx supabase functions deploy admin-taxonomy --project-ref xjouxhpmojxpdjbqmstj --no-verify-jwt --yes
npx supabase functions deploy admin-upload --project-ref xjouxhpmojxpdjbqmstj --no-verify-jwt --yes

# Post-deploy inventory
npx supabase functions list --project-ref xjouxhpmojxpdjbqmstj
```

---

## 3) Immediate smoke-test plan (run after deploy, STOP on any unexpected 500)

**Rules:** do not print tokens/secrets. Store tokens in local shell variables only; do not echo them. Use disposable test accounts already controlled by the owner.

### 3.0 Acquire tokens safely (no secret printing)
```powershell
# Set locally in shell only (do not paste into logs/chat). Do NOT echo values.
$SUPABASE_URL = "https://xjouxhpmojxpdjbqmstj.supabase.co"
$ANON = "<STAGING_PUBLISHABLE_ANON_KEY_FROM_LOCAL_ENV>"   # read from local .env.staging.local manually; do not print

# Admin sign-in (interactive/secure local use only) - capture access_token into variable without printing
$adminBody = @{ email = "<ADMIN_EMAIL>"; password = "<ADMIN_PASSWORD>" } | ConvertTo-Json
$adminResp = Invoke-RestMethod -Method Post -Uri "$SUPABASE_URL/auth/v1/token?grant_type=password" -Headers @{ apikey=$ANON; "Content-Type"="application/json" } -Body $adminBody
$ADMIN_TOKEN = $adminResp.access_token

# Non-admin sign-in (separate non-admin test account)
$nonAdminBody = @{ email = "<NONADMIN_EMAIL>"; password = "<NONADMIN_PASSWORD>" } | ConvertTo-Json
$nonAdminResp = Invoke-RestMethod -Method Post -Uri "$SUPABASE_URL/auth/v1/token?grant_type=password" -Headers @{ apikey=$ANON; "Content-Type"="application/json" } -Body $nonAdminBody
$NONADMIN_TOKEN = $nonAdminResp.access_token

# Confirm variables exist without printing token values
("admin_token_set=" + [bool]$ADMIN_TOKEN) ; ("nonadmin_token_set=" + [bool]$NONADMIN_TOKEN)
```

### 3.1 Missing Bearer token => 401
```powershell
curl.exe -s -o - -w "`nHTTP:%{http_code}" -X GET "https://xjouxhpmojxpdjbqmstj.supabase.co/functions/v1/admin-session"
curl.exe -s -o - -w "`nHTTP:%{http_code}" -X POST "https://xjouxhpmojxpdjbqmstj.supabase.co/functions/v1/admin-resource-list" -H "Content-Type: application/json" -d "{\"action\":\"list\"}"
```
Expected: `401`, body error `missing_authorization`. **Any 500 = STOP + rollback.**

### 3.2 Invalid Bearer token => 401 (never 500)
```powershell
curl.exe -s -o - -w "`nHTTP:%{http_code}" -X GET "https://xjouxhpmojxpdjbqmstj.supabase.co/functions/v1/admin-session" -H "Authorization: Bearer invalid.token.value"
curl.exe -s -o - -w "`nHTTP:%{http_code}" -X GET "https://xjouxhpmojxpdjbqmstj.supabase.co/functions/v1/admin-dashboard" -H "Authorization: Bearer invalid.token.value"
```
Expected: `401` with `invalid_token` (or `session_expired` only if actually expired). **Any 500 = STOP + rollback immediately.**

### 3.3 Valid administrator token => authorized
```powershell
curl.exe -s -o - -w "`nHTTP:%{http_code}" -X GET "https://xjouxhpmojxpdjbqmstj.supabase.co/functions/v1/admin-session" -H "Authorization: Bearer $ADMIN_TOKEN"
curl.exe -s -o - -w "`nHTTP:%{http_code}" -X POST "https://xjouxhpmojxpdjbqmstj.supabase.co/functions/v1/admin-resource-list" -H "Authorization: Bearer $ADMIN_TOKEN" -H "Content-Type: application/json" -d "{\"action\":\"list\",\"page\":0,\"pageSize\":1}"
```
Expected: `200` with `"ok":true` and admin context / resource list payload.

### 3.4 Valid non-administrator token => 403
```powershell
curl.exe -s -o - -w "`nHTTP:%{http_code}" -X GET "https://xjouxhpmojxpdjbqmstj.supabase.co/functions/v1/admin-session" -H "Authorization: Bearer $NONADMIN_TOKEN"
```
Expected: `403` with `forbidden` or `admin_profile_not_found`.

### 3.5 Expired token => correct rejection/refresh behavior
- Preferred: obtain a valid token, wait for expiry (not practical), OR use an already-expired token captured locally without printing.
- Minimum check: backend returns `401` (`session_expired` or `invalid_token`) for expired token; never 500.
- Flutter-side refresh behavior is validated in app manual test (token refresh via Supabase SDK, then retry verification). Do not claim server revocation/refresh behavior beyond observed response.

### 3.6 Logout
```powershell
curl.exe -s -o - -w "`nHTTP:%{http_code}" -X POST "https://xjouxhpmojxpdjbqmstj.supabase.co/functions/v1/admin-logout" -H "Authorization: Bearer $ADMIN_TOKEN" -H "Content-Type: application/json" -d "{}"
```
Expected: `200` with `ok:true` and `revoked:true|false` (`reason` may be `server_signout_failed` or `session_already_invalid`). **Do not claim global revocation unless 3.7 proves session rejection.**

### 3.7 Protected endpoint after logout => rejected (revocation proof)
```powershell
curl.exe -s -o - -w "`nHTTP:%{http_code}" -X GET "https://xjouxhpmojxpdjbqmstj.supabase.co/functions/v1/admin-session" -H "Authorization: Bearer $ADMIN_TOKEN"
```
Expected for proven revocation: `401`. If still `200`, server-side revocation is NOT proven (local sign-out still required in Flutter). Record actual result.

---

## 4) Rollback conditions and commands

### Rollback trigger (immediate)
- Any unexpected `HTTP 500` on authentication path (missing/invalid/expired token checks, admin-session, protected endpoint auth).
- Any deployment command failure leaving inconsistent state.
- Any evidence of auth bypass / wrong authorization result.

### Exact rollback commands (no --prune)
```powershell
# Restore backup source into working tree (backup not modified)
Copy-Item -Recurse -Force "D:\jprojects\soma-smart-staging-backup\20261222_phase2d1_local_backend_backup\functions\*" "D:\jprojects\soma-smart\soma-smart\supabase\functions\"

cd D:\jprojects\soma-smart\soma-smart
npx supabase functions deploy admin-dashboard --project-ref xjouxhpmojxpdjbqmstj --no-verify-jwt --yes
npx supabase functions deploy admin-login --project-ref xjouxhpmojxpdjbqmstj --no-verify-jwt --yes
npx supabase functions deploy admin-logout --project-ref xjouxhpmojxpdjbqmstj --no-verify-jwt --yes
npx supabase functions deploy admin-messages --project-ref xjouxhpmojxpdjbqmstj --no-verify-jwt --yes
npx supabase functions deploy admin-profiles --project-ref xjouxhpmojxpdjbqmstj --no-verify-jwt --yes
npx supabase functions deploy admin-reports --project-ref xjouxhpmojxpdjbqmstj --no-verify-jwt --yes
npx supabase functions deploy admin-resource --project-ref xjouxhpmojxpdjbqmstj --no-verify-jwt --yes
npx supabase functions deploy admin-resource-list --project-ref xjouxhpmojxpdjbqmstj --no-verify-jwt --yes
npx supabase functions deploy admin-session --project-ref xjouxhpmojxpdjbqmstj --no-verify-jwt --yes
npx supabase functions deploy admin-taxonomy --project-ref xjouxhpmojxpdjbqmstj --no-verify-jwt --yes
npx supabase functions deploy admin-upload --project-ref xjouxhpmojxpdjbqmstj --no-verify-jwt --yes
npx supabase functions list --project-ref xjouxhpmojxpdjbqmstj
```

### Post-rollback smoke tests (custom-auth baseline restored)
```powershell
curl.exe -s -o - -w "`nHTTP:%{http_code}" -X POST "https://xjouxhpmojxpdjbqmstj.supabase.co/functions/v1/admin-login" -H "Content-Type: application/json" -d "{}"
```
Expected: **not 410**; old custom-auth behavior (e.g. `400 invalid_request` for missing fields) confirms rollback.
Also confirm admin-session old behavior responds (protected without legacy session => 401 unauthorized).

---

## 5) Flutter manual validation sequence (after backend smoke passes)

1. **Admin sign-in:** launch app, sign in with valid admin account. Expect login success only after server-side `admin-session` verification; land on dashboard.
2. **Session restoration:** close/reopen app. Expect restoring state then authenticated dashboard (no re-login) if session valid.
3. **Non-admin denial:** sign in with valid non-admin account. Expect denial state, no protected management access, sign-out available.
4. **Network interruption/recovery:** with valid local session, disable network and trigger verification/restore. Expect `verification unavailable` state, session preserved, no admin access granted; re-enable network and retry verification => authenticated.
5. **Logout:** sign out from settings/menu. Expect local session cleared and return to login; app restart requires sign-in.
6. **Protected navigation:** while signed out/denied/verification-unavailable, attempt direct navigation to protected routes. Expect redirect to login/blocking screen.

Record actual results; do not claim pass before execution.

---

## 6) Verification checklist

- [ ] Preconditions confirmed (staging ref, backup present, 11 local functions present).
- [ ] All 11 deploy commands executed one-by-one, no `--prune`.
- [ ] `functions list` shows all 11 ACTIVE.
- [ ] Missing bearer => 401 (no 500).
- [ ] Invalid bearer => 401 (no 500).
- [ ] Valid admin token => 200 authorized.
- [ ] Valid non-admin token => 403.
- [ ] Expired token => 401 (no 500).
- [ ] Logout response recorded.
- [ ] Post-logout token rejection checked (revocation proof or noted).
- [ ] Flutter manual sequence completed.
- [ ] No secrets/tokens printed or committed.
- [ ] Rollback executed only if trigger condition met.

---

## 7) Unresolved risks

- **Edge Runtime 500 root cause not log-proven.** Static-import fix is plausible but unverified on Supabase Edge Runtime until smoke test 3.2 passes.
- **Logout server-side revocation not runtime-proven.**
- **admin-logout manual auth path** duplicates guard (low drift risk).
- **Legacy session/ratelimit source files remain unused**.
- **No `supabase functions serve`/edge-runtime integration test executed.**
- Real credentials/accounts needed for admin/non-admin runtime validation (operator-controlled).

---

## Recommendation

**READY FOR EXPLICIT DEPLOYMENT AUTHORIZATION** — but only with the immediate smoke-test gate in §3 and rollback trigger in §4 treated as mandatory. If any invalid/missing-token auth path returns 500, stop and rollback immediately.

Stop. No deployment performed.
