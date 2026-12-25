# PHASE 2D.9 — Independent Security & Edge Runtime Review (Read-Only)
## SOMA SMART Resource Manager

**Date:** 2026-12-23  
**Mode:** STRICT READ-ONLY review. No source/config/DB/secret/RLS/role/remote/deploy changes.

**Reviewed (actual source):**
- Backend: `D:\jprojects\soma-smart\soma-smart\supabase\functions`
- Flutter: `D:\jprojects\soma_smart_resource_mananger\lib` (auth-related files)
- Staging ref (context): `xjouxhpmojxpdjbqmstj`

**Reports read:** `PHASE_2D_8_LOCAL_BACKEND_RECOVERY_REPORT.md`, `PHASE_2D_7_STAGING_DEPLOYMENT_REPORT.md`, `PHASE_2D_6_1_FINAL_PREDEPLOYMENT_AUTHORIZATION_PACKAGE.md`, `PHASE_2D_5_AUTH_RELIABILITY_REMEDIATION_REPORT.md`.

---

## Overall verdict

**PASS WITH CONDITIONS**

The recovered JWT implementation is consistent in source and passes local Deno tests/type checks. However, the exact Phase 2D.7 HTTP 500 failure was **not log-proven**, and the proposed fix (reverting `db.ts` to static import) has **not been validated on Supabase Edge Runtime**. Another staging deployment should not be considered until a runtime smoke test plan is explicitly authorized and executed.

---

## 1) All 11 endpoint verification

| Endpoint | Guard/auth path | Method gate | Service-role use | Result |
|---|---|---|---|---|
| `admin-dashboard/index.ts` | `requireAdminAuth` | `GET, OPTIONS` | `adminClient` only after `auth.ok` | PASS |
| `admin-login/index.ts` | `requireAllowedOrigin` only; returns `410 legacy_login_disabled_use_supabase_auth` | POST/OPTIONS | None | PASS (disabled by design) |
| `admin-logout/index.ts` | Manual: origin gate + Bearer required + `adminClient.auth.getUser(token)` + DB `profiles.role==='admin'` + `admin.signOut(token,'global')` | POST/OPTIONS | `makeServiceClient()` after token present; admin API after role check | PASS WITH CONDITION (manual duplicate path) |
| `admin-messages/index.ts` | `requireAdminAuth` | `POST, OPTIONS` | after `auth.ok` | PASS |
| `admin-profiles/index.ts` | `requireAdminAuth` | `POST, OPTIONS` | after `auth.ok`; uses server-derived `admin.profileId` | PASS |
| `admin-reports/index.ts` | `requireAdminAuth` | `POST, OPTIONS` | after `auth.ok` | PASS |
| `admin-resource/index.ts` | `requireAdminAuth` | `POST, OPTIONS` | after `auth.ok`; uses server-derived `admin.profileId` | PASS |
| `admin-resource-list/index.ts` | `requireAdminAuth` | `POST, OPTIONS` | after `auth.ok` | PASS |
| `admin-session/index.ts` | `requireAdminAuth` | `GET, POST, OPTIONS` | no DB mutation; returns verified context | PASS |
| `admin-taxonomy/index.ts` | `requireAdminAuth` | `POST, OPTIONS` | after `auth.ok` | PASS |
| `admin-upload/index.ts` | `requireAdminAuth` | `POST, OPTIONS` | storage upload after `auth.ok` and file validation | PASS |

**Consistency evidence:** grep showed no `extractSessionToken`/`validateSessionWithConfig` in `admin-*/index.ts`. Only `admin-logout` imports/calls `makeServiceClient()` directly.

---

## 2) Security findings (evidence)

### S1 — PASS: JWT validation is server-side
- `_shared/auth.ts:24-58` extracts Bearer token and calls `adminClient.auth.getUser(token)`; invalid/missing user => 401 (`invalid_token`/`session_expired`).
- No client-supplied identity/role is trusted.

### S2 — PASS: Admin role is DB-verified per protected request
- `_shared/auth.ts:60-84` reads `profiles.id,role` by verified `user.id`; missing profile => 403 `admin_profile_not_found`; non-admin => 403 `forbidden`; DB error => 500 `authorization_check_failed`.

### S3 — PASS: Service-role operations gated
- `requireAdminAuth` creates service client only after origin/method/token presence checks (`auth.ts:52-58`), then verifies token+role before returning `ok:true`.
- Protected handlers return immediately on `!auth.ok` and use `auth.adminClient` only after.
- `admin-login` has no service-role business operation.
- `admin-logout` creates service client after token presence and performs role check before `admin.signOut` privileged call.

### S4 — PASS: No shared-code / cookie / custom-session fallback in active admin endpoints
- No `ADMIN_ACCESS_CODE`, `ADMIN_PROFILE_ID`, `admin_sessions`, `code_version`, `extractSessionToken`, `validateSessionWithConfig` in admin endpoints.
- `auth.ts` only accepts `Authorization: Bearer`.
- Legacy `_shared/session.ts` and `ratelimit.ts` remain in source but are not imported by admin endpoints (maintenance residue, not active path).

### S5 — PASS WITH CONDITION: logout duplication
- `admin-logout/index.ts` manually reimplements auth checks instead of shared guard. Checks are present (origin, bearer, getUser, DB role). Risk is drift, not current bypass.
- It also returns `200 revoked:false, reason:"session_already_invalid"` for invalid/expired token (intentional contract) — differs from guard's 401.

### S6 — PASS WITH CONDITION: logout revocation not runtime-proven
- Uses `adminClient.auth.admin.signOut(token, "global")` and checks error (`admin-logout/index.ts:47-52`). Not local-only sign-out.
- No runtime evidence that Supabase JS / GoTrue deployment actually revokes the intended session for this call shape. Expired-token path cannot revoke.

### S7 — INFO: CORS/native requests
- `cors.ts` allows missing Origin as `native_no_origin` (native transport, not authentication). Browser Origin must be allowlisted. Blocked browser origins return 403.
- Flutter does not send browser Origin; uses Bearer header. Compatible.

---

## 3) Edge Runtime compatibility assessment (critical)

### Observed Phase 2D.7 symptom
- No bearer => `401 missing_authorization` (PASS).
- Invalid bearer => `500 Internal Server Error` on `admin-session` and `admin-dashboard` (FAIL).
- `admin-login` => 410 (PASS).

### Code-path analysis
- Missing-token response occurs in `auth.ts` before `makeServiceClient()` (line ~52-58). Matches 401 pass.
- Token-present path calls `makeServiceClient()` (line ~55-56), then `getUser()`. 500 implicates this region.
- Phase 2D.5 changed `db.ts` from static import to template literal dynamic import + version pin:
  - before: `await import("https://esm.sh/@supabase/supabase-js@2")`
  - Phase 2D.5: `` await import(`https://esm.sh/@supabase/supabase-js@${SUPABASE_JS_VERSION}`) `` with `2.121.0`
- Phase 2D.8 reverted to static unpinned import.

### Assessment
- **Static import is the normal/previously deployed pattern.** Prior custom-auth staging deployment used static `@supabase/supabase-js@2` and was active. This supports compatibility.
- **Template-literal dynamic specifier is a plausible bundler/runtime failure mode.** But not proven.
- **No Supabase Edge Runtime execution/log evidence** was obtained. Local Deno imported both URLs and `deno check` passed; these do not prove Supabase Edge Runtime bundling/execution.
- **Therefore the 500 risk is reduced but NOT eliminated/proven fixed.**

### Required before deployment confidence
A staged smoke test (explicitly authorized) must confirm: invalid bearer => 401 (not 500), expired bearer => 401, missing bearer => 401, valid admin => 200, non-admin => 403.

---

## 4) Flutter/backend contract compatibility

Inspected `supabase_auth_service.dart` / `auth_controller.dart` / `router.dart` / `login_screen.dart`.

- Flutter calls `GET /functions/v1/admin-session` with `Authorization: Bearer <accessToken>` — matches backend (`admin-session` allows GET/POST). ✅
- Flutter calls `POST /functions/v1/admin-logout` with Bearer and JSON body `{}` — matches backend. ✅
- Backend responses: 200 `{ok:true,user_id,email,admin_profile_id,role}`; 401 missing/invalid/expired; 403 forbidden/admin_profile_not_found. Flutter maps 401=>unauthorized (refresh once then clear), 403=>denied, 5xx/network=>transient verification unavailable (no access granted). ✅
- Login is via Supabase Auth SDK directly (no admin-login code endpoint). ✅
- Local sign-out always attempted regardless of remote logout result. ✅
- Router blocks non-authenticated-admin states from protected routes. ✅

**Contract caveat:** Flutter does not consume `admin-logout` response body (`revoked` flag); acceptable because it treats remote as best-effort.

---

## 5) Missing tests

- **No Edge Runtime integration test** for invalid-bearer-token path (the exact Phase 2D.7 failure). Highest priority.
- **No test with real `makeServiceClient()` env/import path** (unit tests mock deps, so they cannot catch db.ts import/runtime failures).
- **No logout endpoint tests** (invalid token -> 200 revoked:false, non-admin -> 403, admin -> revoked true/false, signOut error path).
- **No endpoint-level wiring tests** proving each handler uses `requireAdminAuth`.
- **No Flutter HTTP contract tests against real response shapes** for admin-session/logout (controller tests mock repository; service is not directly tested due to Supabase init).
- **No staged runtime revocation test**.

---

## 6) Required corrections before another staging deployment

1. **Mandatory runtime smoke gate (authorization required):** deploy only after an explicit plan that tests invalid bearer => 401, missing bearer => 401, valid admin => 200, non-admin => 403 on staging immediately after deploy; rollback on 500.
2. **Keep `db.ts` static import** (do not reintroduce template-literal/pinned dynamic specifier) unless proven safe in Edge Runtime.
3. **Add a minimal predeploy compatibility check**: Deno script/test that imports `db.ts` module shape and `auth.ts` invalid-token path with mocked env-less failure isolated; plus local `supabase functions serve` smoke if available.
4. Consider refactoring `admin-logout` to shared guard pattern without changing invalid-token contract (low priority).
5. Do not claim logout revocation verified.

---

## 7) Can another staging deployment reasonably be considered?

**Conditionally, but not yet recommended as "safe to deploy now".**

Reasonable only after:
- independent review acceptance of this report,
- explicit user authorization,
- a deploy plan with immediate invalid-token smoke test and rollback trigger on any 500.

The core auth logic is sound in source and local tests pass, but the exact production-like runtime failure mode (500 on invalid token) has no log-proven root cause and no Edge Runtime verification.

**Read-only review complete. No files modified. No remote operations.**
