# PHASE 2D.2 — Independent Native Auth Security Verification (Read-Only)
## SOMA SMART Resource Manager

**Date:** 2026-12-22  
**Mode:** Read-only security verification (inspection only). No source files modified during this review pass; no dependencies/DB/secrets/RLS/roles/remote functions changed; no deploy; no real login attempts.

**Reviewed source:** `D:\jprojects\soma-smart\soma-smart\supabase\functions` (current local implementation)  
**Flutter app context:** `D:\jprojects\soma_smart_resource_mananger` (no Flutter Supabase auth implementation yet; `NoopAuthService` still present)

**Note:** Current local code differs from the original Phase 2D.1 snapshot because `admin-logout` was modified locally after the previous review (per user instruction). This report reflects the **current** code.

---

## 1) Scope reviewed

Inspected all 11 admin Edge Functions:
- `admin-login/index.ts`
- `admin-session/index.ts`
- `admin-logout/index.ts`
- `admin-dashboard/index.ts`
- `admin-messages/index.ts`
- `admin-profiles/index.ts`
- `admin-reports/index.ts`
- `admin-resource/index.ts`
- `admin-resource-list/index.ts`
- `admin-taxonomy/index.ts`
- `admin-upload/index.ts`

Inspected shared modules:
- `_shared/auth.ts`, `_shared/auth_test.ts`
- `_shared/cors.ts`, `_shared/cors_test.ts`
- `_shared/db.ts`, `_shared/util.ts`, `_shared/util_test.ts`
- `_shared/session.ts`, `_shared/session_test.ts` (legacy/unused by endpoints)

Searched admin endpoints for leftover: `ADMIN_ACCESS_CODE`, `ADMIN_PROFILE_ID`, `admin_sessions`, `code_version`, `validateSessionWithConfig`, `extractSessionToken`.

---

## 2) Findings by severity

### MEDIUM — Logout server-side revocation is still not proven end-to-end

**Evidence:** `admin-logout/index.ts`
- Uses origin gate, POST-only, bearer token extraction.
- Verifies token server-side via `adminClient.auth.getUser(token)`.
- Checks admin profile role in DB before privileged admin API call.
- Calls `adminClient.auth.admin.signOut(token, "global")` and checks for error.
- Returns `revoked:true/false` status.

**Remaining uncertainty:**
- Actual Supabase `auth.admin.signOut(jwt, scope)` behavior/version compatibility was **not runtime-verified** (no real login/deploy). Supabase JS reference indicates `jwt` and `scope` parameters; local code passes `"global"`.
- For expired/invalid tokens, code returns `ok:true, revoked:false, reason:"session_already_invalid"` and makes **no revocation attempt** (because token cannot be verified). This is safe but means expired-token server-side revocation is not performed by this endpoint.
- No automated tests cover logout.

**Impact:** Server-side revocation may work, but is not proven. Client-local sign-out remains mandatory.

### LOW — Logout does not use shared `requireAdminAuth` helper

**Evidence:** `admin-logout/index.ts` implements its own auth/role checks.
- Checks are present (token + admin role), which is good.
- But logic is duplicated and can drift from `_shared/auth.ts` (e.g., error-code mapping, future fixes).

### LOW — Legacy/unused auth code remains in source

**Evidence:** `_shared/session.ts`, `_shared/session_test.ts`, `_shared/ratelimit.ts` exist; no admin endpoint imports session validator.
- `admin-login` contains only a comment mentioning `ADMIN_ACCESS_CODE` is not accepted.

**Impact:** No current reachability from updated endpoints; maintenance/reuse risk only.

### LOW — `requireAdminAuth` minor cleanup

**Evidence:** `_shared/auth.ts` includes unused `requireJson` option; no functional impact.

---

## 3) Verified security properties (current code)

1. **All 11 admin endpoint files inspected.**
2. **Protected business endpoints use `requireAdminAuth`:** `admin-dashboard`, `admin-messages`, `admin-profiles`, `admin-reports`, `admin-resource`, `admin-resource-list`, `admin-session`, `admin-taxonomy`, `admin-upload`.
3. **Admin-session uses `requireAdminAuth`** (JWT + admin role required) and returns verified admin context only.
4. **JWT authentication is server-side:** `_shared/auth.ts` extracts Bearer token and verifies via `adminClient.auth.getUser(token)`; no client identity/role claims trusted.
5. **Administrator role is DB-derived:** `_shared/auth.ts` queries `public.profiles` by verified `user.id` and requires `role === "admin"`.
6. **No protected service-role business operation before authorization in protected endpoints:** service-role client is obtained from `requireAdminAuth` result only after `auth.ok`; handlers return immediately on auth failure.
7. **Admin-login cannot issue legacy sessions:** returns `410 legacy_login_disabled_use_supabase_auth` after origin/method checks; no code comparison, no session token issuance, no `ADMIN_ACCESS_CODE` / `ADMIN_PROFILE_ID` usage.
8. **No cookie fallback / shared access-code fallback in new guard:** `_shared/auth.ts` accepts Bearer token only; test confirms old `admin_session` cookie is rejected. No admin endpoint uses legacy session extractor.
9. **Origin restrictions remain effective:** all endpoints use `requireAllowedOrigin` directly or via `requireAdminAuth`; CORS tests cover blocked browser origin, exact allowlist, localhost dev behavior, and native no-origin transport.
10. **Untrusted origin blocked before auth work:** `requireAdminAuth` checks origin before token/service-role auth (covered by test where `makeServiceClient` would throw).
11. **Old custom session code not reachable by updated endpoints:** no endpoint imports/uses `validateSessionWithConfig` or `extractSessionToken`; leftover legacy files exist but are not wired into endpoints.

### Endpoint-by-endpoint summary

| Endpoint | Auth/AuthZ before privileged work | Notes |
|---|---|---|
| admin-login | Origin + method only | 410 legacy disabled; no service-role auth business op |
| admin-session | `requireAdminAuth` (JWT + admin role) | Session restoration/validation response |
| admin-logout | Origin + bearer + `getUser` + DB admin-role check | Server-side signOut attempted; revocation not runtime-proven |
| admin-dashboard | `requireAdminAuth` | Service role after authz |
| admin-messages | `requireAdminAuth` | Service role after authz |
| admin-profiles | `requireAdminAuth` | Server-derived profile id |
| admin-reports | `requireAdminAuth` | Service role after authz |
| admin-resource | `requireAdminAuth` | Server-derived profile id |
| admin-resource-list | `requireAdminAuth` | Service role after authz |
| admin-taxonomy | `requireAdminAuth` | Service role after authz |
| admin-upload | `requireAdminAuth` | Service role/storage after authz |

---

## 4) Critical logout check

- **Not local-client-only cleanup:** uses `adminClient.auth.admin.signOut(token, "global")` (admin API), not `auth.signOut()` on a client session.
- **Server-side revocation intent present:** code passes JWT and checks error.
- **But not verified as actually revoking intended session:** no real staged sign-in/logout test; expired/invalid token path cannot revoke by presented JWT.
- **Admin-role gate present:** prevents non-admin authenticated token from invoking admin sign-out path.

**Verdict:** improved over previous implementation, but revocation remains **unproven** until real staging validation.

---

## 5) Tests inspected / missing security scenarios

### Existing relevant coverage
- `auth_test.ts`: missing token, invalid JWT, expired JWT, authenticated student forbidden, missing admin profile, valid admin, untrusted origin blocked before auth, cookie fallback rejected.
- `cors_test.ts`: origin allow/block/native-no-origin behavior.
- `session_test.ts`: legacy validator only.

### Missing scenarios
- Logout endpoint tests (valid admin token, invalid/expired token, non-admin token, signOut API failure, scope/result handling).
- Malformed Authorization header schemes/empty bearer.
- Profile DB error path (`authorization_check_failed`).
- Per-endpoint wiring/smoke tests ensuring handlers use guard.
- Real staging integration test for sign-in/session-restore/logout revocation.

---

## 6) Required corrections (remaining)

1. **Runtime-validate logout revocation in staging** (medium): confirm `admin.signOut(token, "global")` actually revokes the intended session for the deployed supabase-js/Auth version.
2. **Refactor logout to reuse shared auth guard** (low) to avoid drift.
3. **Add logout/endpoint wiring tests** (low-medium).
4. Optionally archive/remove unused legacy `session.ts`/`ratelimit.ts` after migration window.

---

## 7) Readiness verdict

**Conditionally ready for controlled Flutter integration/staging validation, but not fully verified for deployment sign-out revocation.**

Core authz properties are in place (server-side JWT verification + DB admin-role check on protected endpoints, origin controls preserved, legacy login disabled, no cookie/shared-code fallback). The remaining blocker/uncertainty is real-world logout revocation confirmation.

**Read-only verification complete.**
