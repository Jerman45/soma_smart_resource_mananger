# PHASE 2D.8 — Local Backend Recovery & Edge Runtime Compatibility Report
## SOMA SMART Resource Manager

**Date:** 2026-12-23  
**Mode:** LOCAL ONLY. No Supabase deployment, no remote Supabase operations, no DB/migration/RLS/role/account/secret changes, no public website changes. Rollback backup not modified.

**Projects:**
- Backend: `D:\jprojects\soma-smart\soma-smart`
- Flutter: `D:\jprojects\soma_smart_resource_mananger` (not modified)
- Staging ref (context only): `xjouxhpmojxpdjbqmstj`

---

## 1) Initial working-tree state (inspected before recovery)

`git status --short` (at inspection):
- Modified: `deno.lock`, `package-lock.json`, `package.json`, `supabase/functions/_shared/cors.ts`, `supabase/functions/_shared/db.ts`, `supabase/functions/admin-dashboard/index.ts`, `admin-login/index.ts`, `admin-logout/index.ts`, `admin-messages/index.ts`, `admin-profiles/index.ts`, `admin-reports/index.ts`, `admin-resource/index.ts`, `admin-session/index.ts`, `admin-taxonomy/index.ts`, `admin-upload/index.ts`
- Untracked: `supabase/functions/_shared/auth.ts`, `_shared/auth_test.ts`, `_shared/cors_test.ts`, `_shared/session_test.ts`, `_shared/util_test.ts`, `supabase/functions/admin-resource-list/`

**What happened:** Phase 2D.7 rollback copied the custom-auth backup into the working tree (overwriting uncommitted Phase 2D.5 JWT files). During rollback triage I had partially restored some JWT files (`auth.ts`, `db.ts`, login/session/logout/dashboard/messages/reports/profiles/taxonomy/upload) but not all.

**Classification (before full recovery):**
- JWT (already restored/partial): `_shared/auth.ts`, `admin-login`, `admin-session`, `admin-logout`, `admin-dashboard`, `admin-messages`, `admin-profiles`, `admin-reports`, `admin-taxonomy`, `admin-upload`, `_shared/cors_test.ts`, `_shared/session_test.ts`, `_shared/util_test.ts` (untracked), and modified `cors.ts`.
- Old custom-auth still on disk: `admin-resource/index.ts`, `admin-resource-list/index.ts` (overwritten by rollback backup). 
- JWT evidence present on disk: `_shared/auth_test.ts` (untracked, timestamp 2026-12-22 17:17:20, matched Phase 2D.1 creation).
- Unrelated pre-existing changes: `deno.lock`, `package-lock.json`, `package.json`.

---

## 2) Files recovered / restored (with evidence)

### Recovered from verified local disk evidence
- `supabase/functions/_shared/auth_test.ts` — already present on disk (untracked), content verified as the Phase 2D.1 JWT auth test (8 cases: missing token, invalid JWT, expired JWT, student forbidden, missing admin profile, valid admin, untrusted origin, cookie fallback rejected). Timestamp/content matched Phase 2D.1.

### Restored to Phase 2D.5 JWT architecture (mechanical, verified by tests + consistency check)
- `supabase/functions/admin-resource/index.ts` — was rollback custom-auth version (contained `extractSessionToken`/`validateSessionWithConfig`/manual CORS gate). Restored to `requireAdminAuth` JWT pattern; preserved all business validation/allowlist/storage cleanup logic.
- `supabase/functions/admin-resource-list/index.ts` — was rollback custom-auth version. Restored to `requireAdminAuth` JWT pattern; preserved query validation/filter/sort/pagination logic.

### Kept/restored (already consistent JWT)
- `supabase/functions/_shared/auth.ts` (JWT guard)
- `supabase/functions/_shared/db.ts` (restored to known-working static import; see §3)
- `supabase/functions/admin-login/index.ts` (410 legacy disabled)
- `supabase/functions/admin-session/index.ts` (JWT + admin role)
- `supabase/functions/admin-logout/index.ts` (Bearer + server-side verify + admin role + best-effort signOut)
- `supabase/functions/admin-dashboard/index.ts`
- `supabase/functions/admin-messages/index.ts`
- `supabase/functions/admin-profiles/index.ts`
- `supabase/functions/admin-reports/index.ts`
- `supabase/functions/admin-taxonomy/index.ts`
- `supabase/functions/admin-upload/index.ts`

### Not modified (preserved)
- `deno.lock`, `package-lock.json`, `package.json` (unrelated)
- `supabase/functions/_shared/cors.ts`, `cors_test.ts`, `session.ts`, `session_test.ts`, `util.ts`, `util_test.ts`, `ratelimit.ts` (pre-existing/legacy; not used by JWT admin endpoints)
- Flutter project untouched.
- Rollback backup untouched.

---

## 3) Edge Runtime failure investigation

### Observed symptom (Phase 2D.7)
- After deploying JWT functions: `POST /admin-login` => 410 (expected) PASS.
- `GET /admin-session` with no Authorization => 401 `missing_authorization` (expected) PASS.
- `GET /admin-session` or `GET /admin-dashboard` with invalid Bearer token => **500 Internal Server Error** (unexpected; expected 401).

### Code-path evidence
- `requireAdminAuth` returns 401 missing_authorization **before** calling `makeServiceClient()` (auth.ts). This matches the passing no-token smoke test.
- `requireAdminAuth` calls `makeServiceClient()` only after a bearer token is present, then calls `adminClient.auth.getUser(token)`. The 500 occurs only on token-present requests, implicating `makeServiceClient()` or module loading.
- `admin-logout` also calls `makeServiceClient()` after token presence; same risk class.

### Suspected cause (HYPOTHESIS, not log-proven)
Phase 2D.5 changed `_shared/db.ts` from:
```ts
const { createClient } = await import("https://esm.sh/@supabase/supabase-js@2");
```
to:
```ts
const SUPABASE_JS_VERSION = "2.121.0";
const { createClient } = await import(`https://esm.sh/@supabase/supabase-js@${SUPABASE_JS_VERSION}`);
```

This introduced (a) a pinned version and (b) a template-literal dynamic import specifier. The static string import was the previously working deployed form. Template-literal dynamic import specifiers can be problematic for bundlers/edge runtime module resolution. This is the most plausible cause, but **not proven by runtime logs**.

### Local evidence
- `deno eval` (local Deno) successfully imported both `https://esm.sh/@supabase/supabase-js@2.121.0` and `https://esm.sh/@supabase/supabase-js@2` and resolved `createClient` as function.
- `deno check --allow-import supabase/functions/_shared/auth.ts` passed.
- Deno unit tests (mocked `makeServiceClient`) all passed.

### Correction applied (smallest justified)
- Reverted `_shared/db.ts` to the known-working static unpinned import: `https://esm.sh/@supabase/supabase-js@2`.
- No other dependency/version changes.

### Remaining uncertainty
- No Supabase Edge Runtime logs were available via CLI; root cause not log-confirmed.
- The static-unpinned import is the previously deployed working pattern, but a new staging deploy is still required to prove the fix. (No deploy performed.)

---

## 4) Consistency check

- Grep for `extractSessionToken|validateSessionWithConfig` in `admin-*/index.ts`: **no matches**.
- Only `admin-logout/index.ts` calls `makeServiceClient()` directly (expected by design); all other protected endpoints use `requireAdminAuth`.
- All 11 admin endpoints present and use JWT architecture / explicit 410 for login.

---

## 5) Tests executed (exact results)

### Deno tests (run locally)
Command:
```powershell
cd D:\jprojects\soma-smart\soma-smart\supabase\functions
deno test --allow-env --allow-net=deno.land,jsr.io _shared/auth_test.ts _shared/cors_test.ts _shared/util_test.ts _shared/session_test.ts
```

Result:
- `ok | 33 passed | 0 failed (276ms)`
- Includes `auth_test.ts` 8/8: missing token, invalid JWT, expired JWT, student forbidden, missing admin profile, valid admin, untrusted origin, cookie fallback rejected.
- Includes CORS/util/session existing tests.

### Deno type check
Command:
```powershell
cd D:\jprojects\soma-smart\soma-smart
deno check --allow-import supabase/functions/_shared/auth.ts
```
Result: `Check supabase/functions/_shared/auth.ts` (PASS)

### Deno import smoke (local)
- `import('https://esm.sh/@supabase/supabase-js@2.121.0')` => `createClient` function (local Deno)
- `import('https://esm.sh/@supabase/supabase-js@2')` => `createClient` function (local Deno)

### Flutter tests
Not run (no Flutter/shared contract changes in this recovery; Flutter was not modified).

---

## 6) Remaining concerns

- **Root cause not log-proven.** The db.ts template-literal/pin is the prime suspect; fix is evidence-based but requires staged redeploy smoke test.
- **Logout server-side revocation still runtime-unproven** (existing known limitation).
- **admin-logout uses manual auth logic** (duplication, but functionally checks JWT+admin role).
- **Legacy `_shared/session.ts`/`ratelimit.ts` remain unused** (cleanup deferred).
- **Local working tree contains unrelated pre-existing modified files** (`deno.lock`, `package-lock.json`, `package.json`) — untouched.
- **No Supabase Edge Runtime local serve/integration test executed** (not available/attempted here); only Deno unit/type/import checks.

---

## 7) Confirmations

- Staging remains rolled back to custom-auth baseline (Phase 2D.7 rollback completed).
- No remote operations or deployments occurred during Phase 2D.8.
- No DB/migrations/RLS/roles/accounts/secrets/public-website changes.
- Rollback backup not modified.

---

## Recommendation

**Ready for another independent review** (not ready for deployment without review + explicit authorization). Before any redeploy: obtain independent review of recovered files, confirm db.ts static import decision, and plan staged smoke test that includes invalid-token request (expect 401, not 500) immediately after deploy.
