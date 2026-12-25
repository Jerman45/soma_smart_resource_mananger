# PHASE 2D.7 — Controlled Staging Deployment Report
## SOMA SMART Resource Manager

**Date:** 2026-12-23  
**Scope:** Deployment attempt + safe smoke tests + rollback. No DB/RLS/migration/secret/role/account changes. No public website changes. No `--prune`.

**Target staging project (confirmed):**
- `xjouxhpmojxpdjbqmstj` — SOMA SMART STAGING (ACTIVE_HEALTHY, linked)

**Preconditions verified before deployment:**
- Active linked project confirmed (`supabase projects list`): `xjouxhpmojxpdjbqmstj` linked=true.
- All 11 local function directories present (`supabase/functions/admin-*/index.ts`).
- Rollback backup present: `D:\jprojects\soma-smart-staging-backup\20261222_phase2d1_local_backend_backup\functions\` (11 functions + 8 shared files, hashes recorded in Phase 2D.6.1).
- Reviewed source matched Phase 2D.5/2D.6.1 local implementation.
- No secrets displayed/requested/exposed.

---

## Deployment execution

Deployment was executed under explicit user authorization using verified commands (`--project-ref xjouxhpmojxpdjbqmstj --no-verify-jwt --yes`, no `--prune`, one function at a time).

| Function | Deploy command result | Deployed version (staging) | verify_jwt |
|---|---|---:|---:|
| admin-dashboard | SUCCESS | 18 | false |
| admin-login | SUCCESS | 19 | false |
| admin-logout | SUCCESS | 19 | false |
| admin-messages | SUCCESS | 18 | false |
| admin-profiles | SUCCESS | 18 | false |
| admin-reports | SUCCESS | 18 | false |
| admin-resource | SUCCESS | 18 | false |
| admin-resource-list | SUCCESS | 2 | false |
| admin-session | SUCCESS | 19 | false |
| admin-taxonomy | SUCCESS | 18 | false |
| admin-upload | SUCCESS | 18 | false |

All 11 reported `Deployed Functions.` and were ACTIVE in `functions list`.

---

## Safe smoke tests (no real credentials)

### Initial smoke tests after JWT deployment
- `POST /functions/v1/admin-login` body `{}` → **410** `{"error":"legacy_login_disabled_use_supabase_auth"}` (PASS)
- `GET /functions/v1/admin-session` (no Authorization) → **401** `{"error":"missing_authorization"}` (PASS)
- `GET /functions/v1/admin-dashboard` with invalid Bearer token → **500 Internal Server Error** (**FAIL**)
- `GET /functions/v1/admin-session` with invalid Bearer token → **500 Internal Server Error** (**FAIL**)

### Failure assessment
- Missing-token path worked (guard returns before service client creation).
- Any path requiring token verification failed with 500.
- Most likely cause: pinned ESM import in `_shared/db.ts` (`https://esm.sh/@supabase/supabase-js@2.121.0`) failing at runtime in Supabase Edge Runtime during `makeServiceClient()`/module import, causing unhandled exception before auth response. (Not runtime-proven by logs; diagnosis based on observed behavior and code path.)
- Because protected auth flow was broken, rollback was executed.

---

## Rollback (executed)

Per verified rollback plan (no `--prune`):
1. Restored backup source from `D:\jprojects\soma-smart-staging-backup\20261222_phase2d1_local_backend_backup\functions\` into local `supabase/functions/` (backup itself not modified).
2. Redeployed all 11 restored custom-auth functions to staging with `--no-verify-jwt`.

Rollback deploy results: **all 11 SUCCESS**.

### Post-rollback smoke check
- `POST /functions/v1/admin-login` body `{}` → **400** `{"error":"invalid_request"}` (matches old custom-auth behavior; endpoint responsive)

Staging returned to previous custom-auth function deployment baseline.

---

## Important side effect

Restoring backup source into the local working tree overwrote uncommitted Phase 2D.5 JWT local source files in `D:\jprojects\soma-smart\soma-smart\supabase\functions\`. The rollback backup was not modified. The Phase 2D.5 implementation must be reconstructed/restored in local working tree before any further migration attempt (code exists in prior reports/conversation context; no DB/secret changes were made).

---

## Confirmations

- Target project: `xjouxhpmojxpdjbqmstj` (SOMA SMART STAGING) only.
- Production was **not** modified.
- Public website was **not** modified.
- No DB schemas/migrations/RLS/roles/accounts/secrets changed.
- No `--prune` used.

---

## Remaining required work / live tests (blocked until fix+redeploy)

- Fix Edge Runtime import/runtime issue causing 500 on JWT verification path (investigate `makeServiceClient`/pinned supabase-js import; validate in local Deno/edge-compatible test).
- Redeploy fixed JWT functions only after explicit authorization.
- Real admin sign-in (Supabase Auth) + admin-session 200.
- Non-admin denial (403).
- Invalid/expired token handling (401).
- Logout server-side revocation proof (runtime evidence).
- Flutter end-to-end staging validation.

**Stop:** Phase 2D.7 ended after deployment, smoke testing, and rollback. No next phase started.
