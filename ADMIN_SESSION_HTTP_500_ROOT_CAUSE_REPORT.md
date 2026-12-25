# ADMIN SESSION HTTP 500 — ROOT-CAUSE INVESTIGATION (READ-ONLY)

## SOMA SMART Resource Manager

**Date:** 2026-12-25  
**Mode:** Strict read-only forensic investigation. No source, configuration, secret, database, RLS, role, Edge Function, deployment, upload, or account changes. No remote state was modified and no new remote request was made by this investigation. The only file created is this required report.  
**Projects:**
- Flutter: `D:\jprojects\soma_smart_resource_mananger`
- Website/backend: `D:\jprojects\soma-smart\soma-smart`
- Supabase staging: `xjouxhpmojxpdjbqmstj` — `https://xjouxhpmojxpdjbqmstj.supabase.co`

**Status:** Root cause not proven. The strongest current hypothesis is identified, with the exact evidence still missing. No fix was implemented. Stop and await explicit authorization before any change.

---

## 1) Executive summary

- Symptom: Supabase email/password sign-in succeeds, but the following administrator verification call to `admin-session` returns HTTP 500 for a valid administrator session. Missing/invalid tokens are reported as 401.
- The Flutter path is fully traceable and reaches the backend with the Supabase access token. The current local backend is a thin JWT wrapper that calls `auth.getUser(token)` and then a `profiles` lookup, with controlled 500 codes for three operations.
- The deployed source is asserted by the prior investigation to be the current diagnostic wrapper (version 21, SHA256 matches for `admin-session/index.ts`, `_shared/auth.ts`, `_shared/db.ts`, `_shared/cors.ts`, `_shared/util.ts`). However, no deployment log/version manifest for that later deployment exists in the repository. The only logged deployment (`deploy3.txt`, 2026-12-16) contains the older legacy session-table bundle and no `_shared/auth.ts`. The exact deployed revision at the time of the 500s is therefore not independently re-verified here.
- The Flutter diagnostic code is parsed in the current local service and preserved in `AuthFailure.diagnosticCode`, but it is discarded by `AuthController`/`AuthState`, which store only the generic message. It is surfaced only by a `debugPrint` in the service in debug builds. If the installed Flutter build predates Stage A, the code is not parsed at all. The installed build/version is unknown.
- No safe runtime response body or `[admin-auth]` log marker was available in this read-only pass. The logs available in prior reports show HTTP 500 but not the JSON error code or the failing operation.
- **Confirmed root cause: none.** The evidence does not prove which backend operation fails.
- **Strongly supported hypothesis (not confirmed):** the `profiles` query returns an error or throws, producing the controlled 500 `authorization_check_failed`. Under the assumption that the deployed revision is the current JWT wrapper and that the missing/invalid 401 results are from that same revision, the missing/invalid 401 proves the module/import/service-client/`getUser` path is functional, and the `profiles` query is the only remaining 500 branch after a valid token is accepted. This is an elimination argument, not proof; the actual `profileError`/marker and the deployed revision are missing.
- Conflicting/stale evidence exists: older Phase 2D reports (2026-12-23) observed invalid bearer → 500 and discussed a dynamic `esm.sh` import/runtime issue, while the current established history and prior report say invalid → 401 and valid admin → 500. The 12-23 observations may predate the current diagnostic deployment. The repository also contains an older `deploy3.txt` bundle that does not include `_shared/auth.ts`, while the prior report claims a later version 21 bundle with matching hashes. Revision/time correlation is required before treating any single branch as proven.
- No fix was applied. The Stage A changes from the prior stage were not overwritten or reverted.

**Task mapping (this report):** Task A → section 3; Task B → sections 4 and 7; Task C → section 5; Task D → section 6; Task E → section 8.

---

## 2) Confirmed project references and environment

- Flutter project: `D:\jprojects\soma_smart_resource_mananger`.
- Backend/website project: `D:\jprojects\soma-smart\soma-smart`.
- Supabase project reference: `xjouxhpmojxpdjbqmstj`.
- Supabase URL: `https://xjouxhpmojxpdjbqmstj.supabase.co`.
- Deployment logs `deploy.txt`, `deploy2.txt`, and `deploy3.txt` all report `project_ref` `xjouxhpmojxpdjbqmstj`, project name `SOMA SMART STAGING`, and the Supabase dashboard URL for that ref. The `environment` field in the deploy JSON is `"production"` (Supabase environment label); the project name/label is `STAGING`. The project reference is the authoritative identifier; do not switch projects or infer production/staging from the dashboard label alone.
- Flutter `lib/core/config/supabase_config.dart:9-20` defaults the URL and project ref to the same staging ref. `adminSessionFunctionUrl` is `$url/functions/v1/admin-session` (`supabase_config.dart:29`). Sign-in and verification use the same URL/config. The client config contains a publishable/anon key only; the value is not reproduced here. A test asserts the key does not contain `service_role` (`test/auth_service_contract_test.dart:5-13`). No service-role key is present in the Flutter app.
- The confirmed administrator account and profile/role were previously verified in staging (see the prior report for non-secret identity details). No administrator account, password, role, or profile was changed in this investigation.
- The backend functions use `verify_jwt=false` with mandatory in-function JWT verification per the prior deployment report; the current `requireAdminAuth` performs the server-side `getUser` and admin-profile check. This was not independently re-verified against the deployed function configuration in this read-only pass.
- No tokens, refresh tokens, passwords, anon/publishable key values, service-role keys, or other secrets were printed, requested, or logged.

---

## 3) Complete Flutter request and diagnostic flow

### 3.1 Sign-in and session creation
- `SupabaseAuthService.signInWithPassword` (`lib/data/services/supabase_auth_service.dart:80-111`) calls Supabase `signInWithPassword`, obtains the session/user, and returns an `AuthSession` containing the access token via `_sessionFromSupabaseSession` (`:456-462`).
- The session is persisted through the secure storage implementation; no service-role key is used. Sign-in success establishes a valid Supabase session and access token.
- `AuthController.signIn` (`lib/application/auth_controller.dart:195-223`) then calls `_verifySession(session, op: op)` (`:112-133`) with that access token.

### 3.2 Token retrieval
- `SupabaseAuthService.verifyAdministrator({accessToken})` (`supabase_auth_service.dart:339-430`) uses the supplied token, or falls back to `_client.auth.currentSession?.accessToken` (`:344`). A missing/empty token throws `AuthFailure` with code `missing_token` (`:345-347`). That path is not the observed 500.
- The controller passes the session access token from sign-in/session restoration (`auth_controller.dart:117`, `:141`). There is no evidence of a token from a different project/session in the request path; a stale/expired token would normally be rejected by `getUser` with 401, not produce a 500.

### 3.3 HTTP request
- The request is `GET $SUPABASE_URL/functions/v1/admin-session` (`supabase_auth_service.dart:351-359`; URL construction `supabase_config.dart:29`).
- Headers: `Authorization: Bearer <accessToken>` and `Accept: application/json` (`:267-270`). A 15-second timeout is applied (`:272`).
- The client is the injected/http client used by the auth service; no service-role key or other secret is sent.

### 3.4 Response parsing and status handling
- The body is JSON-decoded into `Map<String, dynamic>`; if decoding fails or the value is not a map, `body` remains `{}` (`:284-288`). The response content type is not explicitly checked; the code attempts JSON parsing regardless.
- `200` with `ok == true` returns `AdminVerificationResult` (`:290-296`).
- `401` throws `AuthFailure('Your session expired or is invalid...', code: 'unauthorized')` and ignores the body (`:298-300`).
- `403` throws `forbidden`; if `body['error'] == 'admin_profile_not_found'` it uses the specific no-profile message, otherwise the generic forbidden message (`:394-406`). The code is not exposed as `diagnosticCode` here.
- `>= 500` enters the diagnostic branch (`:408-424`): parse a safe code, optionally `debugPrint`, and throw `AuthFailure('Server is temporarily unavailable (<status>).', code: 'server_unavailable', isTransient: true, diagnosticCode: <code>)`.
- Any other status falls through to `verification_failed` (non-transient) at `:426-429`. This is a behavior gap for unexpected 4xx/429/404/405 responses, but it is not the observed 500.

### 3.5 Diagnostic-code extraction and security
- Helpers at `supabase_auth_service.dart:508-534`:
  - `_diagnosticCodePattern` allows only `[A-Za-z0-9_.-]{1,64}`.
  - `_knownServerErrorCodes` is the allowlist `admin_auth_unavailable`, `auth_user_lookup_failed`, `authorization_check_failed`.
  - `_sanitizeDiagnosticCode` rejects non-strings, empty/oversized/unsafe values.
  - `_diagnosticCodeForServerError` reads `error` then `code`, accepts only allowlisted values, otherwise returns `http_<status>`.
- The 5xx branch logs only `status` and the sanitized code via `debugPrint` in `kDebugMode` (`:413-417`). It does not log the body, headers, token, or email.
- The resulting `AuthFailure` includes `diagnosticCode` (`auth_repository.dart:9-17`).

### 3.6 Repository/controller propagation and the diagnostic-code gap
- `AuthRepository.verifyAdministrator` returns `AdminVerificationResult` or throws `AuthFailure` (`auth_repository.dart` interface). The service implements it.
- `AuthController._verifySession` catches `AuthFailure` and calls `_handleVerificationFailure` (`auth_controller.dart:112-133`).
- For transient failures (`isTransient`, `network_error`, `server_unavailable`, `refresh_failed`), `_handleVerificationFailure` calls `_setVerificationUnavailable(session, e.message)` (`:177-179`, `:185-193`).
- `AuthState` (`:20-62`) has only `status`, `userId`, `email`, `adminProfileId`, `message`, and `canRetryVerification`. It has **no `diagnosticCode` field**. The controller passes only `e.message`, so the backend diagnostic code is lost between `AuthFailure` and `AuthState`/UI.
- The UI renders `auth.message` (`login_screen.dart:118-120`; the message is the generic 500 text). No screen reads `diagnosticCode`. The only diagnostic output in the current source is the service `debugPrint`, which exists only in debug builds and only if the installed build includes Stage A.
- Therefore the diagnostic code is preserved through the service → `AuthFailure` boundary, but **not** through the controller/state/UI. If the installed build predates Stage A, it is lost earlier in the service (no parsing/allowlist). The exact installed Flutter build/version is not known from the repository; Stage A was implemented and locally verified but not deployed/distributed per the prior stage.

### 3.7 Stale token/URL/endpoint checks
- The request URL is derived from the same `SupabaseConfig.url` used for sign-in; both default to the staging ref. Sign-in succeeds against that project, and the prior smoke evidence shows the verification call reaching the staging `admin-session` function. There is no code path that swaps in a different URL or endpoint for verification.
- A stale token is unlikely to produce a 500: an expired/invalid token would be rejected by `getUser` and mapped to 401 (`auth.ts:90-94`; Flutter `:388-393`). The observed 500 for a valid admin token is more consistent with a post-`getUser` failure. This is not absolute proof, because a valid token could theoretically hit an unexpected Auth/service error, but the pattern favors a later operation.
- No different endpoint or stale backend URL was found in the Flutter request path.

---

## 4) Complete backend execution flow

### 4.1 Entry point
- `supabase/functions/admin-session/index.ts:1-17`:
  - Imports `authOkJson` and `requireAdminAuth` from `_shared/auth.ts`.
  - `Deno.serve` calls `requireAdminAuth(req, { allowMethods: "GET, POST, OPTIONS" })` (`:7`).
  - If not ok, returns the prepared response (`:8`).
  - On success, returns `authOkJson({ ok: true, user_id, email, admin_profile_id, role: "admin" }, auth.headers)` (`:10-16`), which uses `json()` in `_shared/util.ts:15-20` and sets `content-type: application/json`.

### 4.2 `requireAdminAuth` execution order (`_shared/auth.ts:47-134`)
1. **Origin/method gate (`:51-62`).**
   - `requireAllowedOrigin(req)` (`:51`) calls `evaluateOrigin` in `_shared/cors.ts:52-62`: no `Origin` → native/non-browser allowed; trusted exact origin → allowed; untrusted browser origin → 403 `origin_not_allowed` (`cors.ts:92-98`, `:102-111`). Native Flutter HTTP clients normally omit `Origin`; this is not authentication.
   - `OPTIONS` returns 204 (`:55-57`).
   - Non-allowed method returns 405 `method_not_allowed` (`:59-62`). Flutter uses GET, so this is not the observed path.
2. **Bearer extraction (`:64-67`).**
   - Missing/empty/malformed Authorization returns 401 `missing_authorization` (`:64-67`). This is the missing-token path.
3. **Service-client construction (`:69-76`).**
   - `deps.makeServiceClient()` is called inside `try`.
   - `db.ts:6-14` dynamically imports `https://esm.sh/@supabase/supabase-js@2` (`:7`), reads `SUPABASE_URL` and `SUPABASE_SERVICE_ROLE_KEY` (`:8-9`), throws if either is missing (`:10`), and creates the client with `persistSession:false`, `autoRefreshToken:false` (`:11-13`).
   - Any throw (import failure, missing env, invalid URL/key, `createClient` failure) is caught and returns 500 `admin_auth_unavailable` (`:71-76`). The safe log marker is `[admin-auth] op=make_service_client outcome=thrown code=<safe>` (`:41-45`, `:74`).
4. **Server-side token verification (`:78-94`).**
   - `adminClient.auth.getUser(token)` is called inside `try` (`:82`).
   - If it throws, the catch returns 500 `auth_user_lookup_failed` (`:85-88`; marker `op=get_user outcome=thrown`).
   - If it returns an error or no user, the code maps expired/JWT messages to `session_expired`, otherwise `invalid_token`, and returns 401 (`:89-94`). This is the invalid/expired token path.
5. **Profile/role lookup (`:96-121`).**
   - `adminClient.from("profiles").select("id, role").eq("id", user.id).maybeSingle()` is executed inside `try` (`:100-104`).
   - If it throws, the catch returns 500 `authorization_check_failed` (`:107-110`; marker `op=profile_lookup outcome=thrown`).
   - If it returns a result error (`profileError`), the code logs `op=profile_lookup outcome=error code=<safe>` and returns 500 `authorization_check_failed` (`:112-115`). This is a result error, not necessarily a thrown exception; both map to the same controlled code.
   - No profile → 403 `admin_profile_not_found` (`:116-118`).
   - Role not exactly `"admin"` → 403 `forbidden` (`:119-121`). These 403 paths are not the observed 500.
6. **Success (`:123-134`).**
   - Returns `ok:true`, the verified user id/email, the profile id, and `role:"admin"` with CORS headers. `admin-session` wraps this in `authOkJson` (`:10-16`).

### 4.3 Every identified HTTP 500 branch
| # | Operation / source line | Failure | Error-handling branch | Returned code | Caught? |
|---|---|---|---|---|---|
| 1 | `makeServiceClient` — `auth.ts:69-76`, `db.ts:6-14` | Dynamic import failure, missing `SUPABASE_URL`/`SERVICE_ROLE_KEY`, invalid URL/key, `createClient` throw | `try` around `:71-72`, catch `:73-76` | 500 `admin_auth_unavailable` | Yes, controlled |
| 2 | `getUser` — `auth.ts:78-94` | `adminClient.auth.getUser(token)` throws (network/Auth/runtime/unexpected) | `try` around `:81-83`, catch `:85-88` | 500 `auth_user_lookup_failed` | Yes, controlled |
| 3 | Profile query — `auth.ts:96-115` | Query throws (PostgREST/client/runtime) or returns `profileError` | `try` around `:99-106`, catch `:107-110`; result-error branch `:112-115` | 500 `authorization_check_failed` | Yes, controlled |
| 4 | Unhandled/runtime/module/import — outside the above `try` blocks | `requireAllowedOrigin` synchronous error, response/serialization error, Deno.serve/runtime/module load failure, top-level import failure, or an unforeseen throw in the success path | No local catch; platform/Deno returns 500 | Usually no controlled JSON code (empty/HTML/generic) | No — unhandled/platform |
| 5 | Success serialization — `auth.ts:123-134`, `admin-session/index.ts:10-16`, `util.ts:15-20` | Serialization/header/Response construction error (implausible for plain strings) | No local catch; platform 500 | Usually no controlled code | No — unhandled/platform |

Notes:
- The 401 branches (`:64-67`, `:89-94`) and 403 branches (`:116-121`) are not 500 branches. In particular, missing profile and non-admin role produce 403, not 500. Therefore the observed 500 cannot be explained by “profile missing” or “user is not admin” in the current wrapper; it requires a query/transport/infrastructure error or an unhandled path.
- The controlled 500 codes are returned with `content-type: application/json` via `errorResponse`/`json` (`util.ts:22-25`). The Flutter service parses JSON and recognizes the three codes (Stage A).
- The dynamic `esm.sh` import in `db.ts:7` is a known Edge Runtime compatibility risk. Older reports (PHASE_2D_7/9/10, 2026-12-23) observed invalid bearer → 500 and discussed this import/runtime issue; a static-import fix was proposed but not validated. The current `db.ts` still uses the dynamic import. However, the current established history says invalid tokens return 401, which (if from the same deployed revision) implies `makeServiceClient`/the import path is working and `admin_auth_unavailable` is not the current failure. Revision correlation is still required.

---

## 5) Local-versus-deployed source comparison

### 5.1 Evidence inventory
| Evidence | What it shows | Confidence |
|---|---|---|
| Current local `admin-session/index.ts` (working tree, modified 2026-12-23) | Thin JWT wrapper importing `_shared/auth.ts`; 17 lines; returns 200 with user/profile/role | Confirmed local |
| Current local `_shared/auth.ts` (untracked, modified 2026-12-24) | Diagnostic `requireAdminAuth` with three controlled 500 codes and safe markers | Confirmed local |
| Current local `_shared/db.ts` (committed; modified only line endings locally) | Dynamic `esm.sh` import + env checks | Confirmed local |
| Git HEAD `dc2cd03` `admin-session/index.ts` | Old legacy cookie/session-table implementation using `_shared/session.ts`, old CORS helpers; returns 401 invalid for a Supabase JWT that is not in `admin_sessions` | Confirmed committed history |
| `deploy3.txt` (2026-12-16 15:59) | Deployed 9 functions; admin-session assets: `admin-session/index.ts`, `_shared/session.ts`, `_shared/util.ts`, `_shared/db.ts`; **no `_shared/auth.ts`** | Confirmed log for that deployment |
| `deploy.txt` (2026-12-16 15:59) | Same old admin-session asset set (no auth.ts) | Confirmed log for that deployment |
| Prior root-cause report (2026-12-24) | Claims deployed version 21 ACTIVE, `verify_jwt=false`, and SHA256 matches for `admin-session/index.ts`, `_shared/auth.ts`, `_shared/db.ts`, `_shared/cors.ts`, `_shared/util.ts` with local | Prior-investigation evidence; not re-verified in this pass |
| No deploy log/manifest for version 21 | The later diagnostic deployment is not recorded in the repository | Missing evidence |
| `PHASE_2A_STAGING_BACKUP_REPORT.md` (2026-12-20) | Remote `functions list`: admin-session ACTIVE v17, `verify_jwt=false`, hash `ce942825...`; 10 functions; no `admin-resource-list` | Confirmed read-only remote metadata (older revision) |
| `PHASE_2D_6_1_FINAL_PREDEPLOYMENT_AUTHORIZATION_PACKAGE.md` (2026-12-22) | Backup hashes: cors.ts `9C6FDC...`, db.ts `043EEE...`, util.ts `02D13F...`, admin-session `91338A...`; pre-diagnostic backup | Confirmed local backup evidence |
| `PHASE_2D_7_STAGING_DEPLOYMENT_REPORT.md` (2026-12-23) | Invalid bearer → 500 on admin-session/admin-dashboard; likely dynamic `esm.sh` import | Conflicting/stale evidence |
| `PHASE_2D_9_INDEPENDENT_SECURITY_RUNTIME_REVIEW.md` (2026-12-23) | Invalid bearer → 500; DB error => 500 `authorization_check_failed`; token-present path calls `makeServiceClient`; 500 implicates that region; dynamic import risk reduced but not proven | Conflicting/stale evidence |
| `PHASE_2D_10_STAGING_VALIDATION_EXECUTION_PACKAGE.md` (2026-12-23) | Describes `db.ts` as static import `import("https://esm.sh/@supabase/supabase-js@2")` (template-literal/pin removed); smoke gate says invalid bearer => 401 (never 500) | Conflicting wording; current `db.ts` is dynamic unpinned |
| `PHASE_2D_11_LIVE_AUTHENTICATION_VALIDATION_REPORT.md` (2026-12-23) | `supabase functions list`: admin-session ACTIVE v21, `verify_jwt=false`; smoke gate passed (missing/invalid 401, legacy 410); live admin tests not tested | Confirmed remote metadata; no hash/asset list |
| `ADMIN_SESSION_DIAGNOSTIC_REMEDIATION_REPORT.md` (2026-12-24) | Local-only diagnostic hardening of `_shared/auth.ts` and tests; 37 Deno tests pass; no deploy | Confirmed local report |
| Current file mtimes | `admin-session/index.ts` 2026-12-23 16:32; `db.ts` 16:38; `_shared/auth.ts` 2026-12-24 20:47; `deploy3.txt` 2026-12-16 15:59 | Confirmed local mtimes; supports a later deployment after deploy3 |

### 5.2 Analysis
- The last **logged** deployment (`deploy3.txt`, 2026-12-16) matches the old committed legacy implementation: its admin-session asset list includes `_shared/session.ts` and no `_shared/auth.ts`. That old implementation validates a legacy opaque session token/`admin_sessions` row, not the Supabase JWT flow used by Flutter. For a valid Supabase JWT that is not a legacy session token, that old implementation would normally return 401 `invalid`, not 500. Thus the old deploy3 bundle is unlikely to be the current cause of a 500 for a valid Supabase admin JWT, unless the deployed revision differs from the log or an unrelated unhandled error occurs.
- The prior report's version 21 claim, combined with the user-established statement that a diagnostic backend version was deployed and the current file mtimes, indicates the deployed current version is most likely the thin JWT wrapper + `_shared/auth.ts` (the diagnostic bundle). The prior SHA256 comparison is the strongest deployment evidence, but it is not re-verified here and no deploy log/version manifest is present.
- If the prior hash match is accurate, the deployed source matches the current local diagnostic wrapper, and the branch analysis in section 4 applies. If it is not accurate, the deployed source is unconfirmed; a JWT-based version must still be deployed to explain 500-for-valid-Supabase-JWT (the old legacy would 401), but its exact profile logic/error mapping must be re-verified against the deployed artifact.
- The old deploy3 bundle and the current diagnostic bundle differ materially (auth.ts/session.ts usage). A redeploy must include the full shared asset set. The diagnostic wrapper and `_shared/auth.ts` are currently uncommitted/untracked in the backend repository; deploying from a clean checkout/HEAD would not reproduce the diagnostic bundle. This is a deployment reproducibility risk and a reason to verify hashes/assets before any redeploy.

- The `PHASE_2D_11` (2026-12-23) remote metadata is the strongest evidence that the deployed `admin-session` is version 21 with `verify_jwt=false` and that the smoke gate passed (missing/invalid bearer → 401, legacy login → 410). However, it does not provide a hash or asset list for that revision, and the live administrator tests were not performed. The exact deployed source therefore remains unverified against the current local files, even though the version metadata makes the old legacy bundle unlikely.
- The `PHASE_2A` (2026-12-20) remote metadata shows an older admin-session v17 (`ce942825...`) and 10 functions, with no `admin-resource-list`. The current local admin-session hash (`0B755A...`) differs from that v17 hash, confirming the local files are a later revision.
- The `PHASE_2D_6_1` (2026-12-22) backup hashes show `cors.ts` (`9C6FDC...`) and `util.ts` (`02D13F...`) match the current local files, but `db.ts` (`043EEE...`) and `admin-session/index.ts` (`91338A...`) differ. `_shared/auth.ts` did not exist in that backup. This confirms the current local files are a later revision than the 2026-12-22 backup, and that the diagnostic wrapper is local-only.
- The `PHASE_2D_10` report describes `db.ts` as using a static import (`import("https://esm.sh/@supabase/supabase-js@2")`, template-literal/pin removed). The current local `db.ts` uses a dynamic unpinned import (`await import("https://esm.sh/@supabase/supabase-js@2")`). The wording is inaccurate or refers to a different version; the current file is a dynamic import and remains an Edge Runtime compatibility risk.
- The current local `cors.ts` has substantive content changes versus HEAD (`63` insertions / `21` deletions), `admin-session/index.ts` has substantive changes (`13` insertions / `37` deletions), and `db.ts` matches HEAD except line endings (`1` insertion / `1` deletion). `util.ts` is unchanged versus HEAD. `_shared/auth.ts` is untracked. This means a clean deploy from HEAD would not reproduce the diagnostic bundle or the current CORS/admin-session changes.

### 5.3 Conflicting/stale evidence
- PHASE_2D_7/9/10 (2026-12-23) report invalid bearer → 500 on `admin-session`/protected functions and discuss a dynamic `esm.sh` import/runtime issue; a static-import fix was proposed but not validated. The current established history and the prior 2026-12-24 report say missing/invalid → 401 and valid admin → 500. These cannot both describe the same deployed revision/time. The 12-23 invalid-500 observations may be from an earlier revision (or a different function/state) and should not be used as the current behavior without timestamp/revision correlation.
- The current `db.ts` still uses the dynamic `esm.sh` import. If the 12-23 invalid-500 was caused by that import and the fix was not actually deployed, the current 500 could still be `admin_auth_unavailable` for token-present requests; however, that would also affect invalid tokens and contradict the current invalid-401 history. Under the current history, the dynamic import is not the failing path, but the old reports are a warning that runtime import behavior has been inconsistent.
- The prior report's 401 smoke evidence and the 12-23 invalid-500 reports need revision/time correlation. This is a key missing evidence item.

Additional conflicts to resolve:
- `PHASE_2D_10` says `db.ts` uses a static import, but the current file uses a dynamic unpinned `import()`. The 12-23 reports may refer to a different version or use imprecise wording; the current import is a runtime risk regardless.
- `PHASE_2D_7` and `PHASE_2D_9` observed invalid bearer → 500 and attributed it to the dynamic `esm.sh` import. `PHASE_2D_11` later recorded invalid bearer → 401 on the deployed v21 function. These cannot describe the same deployed revision/time. The 12-23 invalid-500 observations are likely stale or from an earlier revision and must not be used as the current behavior without revision/time correlation.
- `PHASE_2D_9` line 51 states that a DB error yields 500 `authorization_check_failed`. This is a code-review observation, not runtime proof, and aligns with the current hypothesis but does not confirm it.

---

## 6) Backend-to-Flutter diagnostic contract

| Backend failure | Expected HTTP | Backend error code/body | Flutter Stage A recognition | Flutter outcome / notes |
|---|---:|---|---|---|
| Missing bearer | 401 | `missing_authorization` | 401 branch ignores body; not surfaced as a diagnostic | `unauthorized`; controller refresh/sign-out logic; not the observed 500 |
| Invalid/expired token | 401 | `invalid_token` or `session_expired` | 401 branch; code not surfaced as diagnostic | `unauthorized`; not the observed 500 |
| Missing profile | 403 | `admin_profile_not_found` | 403 branch; specific message, not a diagnostic code | `authorizationDenied`; not 500 |
| Non-admin role | 403 | `forbidden` | 403 branch; generic message | `authorizationDenied`; not 500 |
| Service client/env/import failure | 500 | `admin_auth_unavailable` | Recognized allowlist code | Transient `server_unavailable` + diagnostic code; controller stores generic message only |
| `getUser` throw | 500 | `auth_user_lookup_failed` | Recognized allowlist code | Same as above |
| Profile query throw or result error | 500 | `authorization_check_failed` | Recognized allowlist code | Same as above; strongest current hypothesis |
| Unhandled/platform/runtime/import failure | 500 (often empty/HTML/generic) | None / unknown | Falls back to `http_500` | Transient; debug code `http_500`; UI generic |
| Gateway 502/503/504 with JSON unknown code | 502/503/504 | Unknown | Falls back to `http_<status>` | Transient; not a backend controlled code |
| Unexpected 4xx/429/404/405 | Not 500 | Various | Not handled as 5xx; falls to `verification_failed` | Non-transient; behavior gap, not the observed 500 |
| 200 with `ok != true` / non-JSON | 200 | N/A | Not handled as success; falls to `verification_failed` | Non-transient; behavior gap, not the observed 500 |

Contract conclusion: for the three controlled backend 500 codes, the backend/Flutter code contract is consistent at the service layer: the body is JSON, the codes are in the allowlist, and the service maps them to transient `server_unavailable` with `diagnosticCode`. The gaps are (a) the controller/UI discards `diagnosticCode` and shows only the generic message, and (b) the installed Flutter build may not include Stage A. An unhandled/platform 500 would produce no controlled code and fall back to `http_500`; this is why a safe runtime marker/body is still required to distinguish the controlled profile path from an unhandled path.

---

## 7) Every identified HTTP 500 branch

| # | Operation / source line | Failure | Error-handling branch | Returned code | Caught? |
|---|---|---|---|---|---|
| 1 | `makeServiceClient` — `auth.ts:69-76`, `db.ts:6-14` | Dynamic import failure, missing `SUPABASE_URL`/`SERVICE_ROLE_KEY`, invalid URL/key, `createClient` throw | `try` around `:71-72`, catch `:73-76` | 500 `admin_auth_unavailable` | Yes, controlled |
| 2 | `getUser` — `auth.ts:78-94` | `adminClient.auth.getUser(token)` throws (network/Auth/runtime/unexpected) | `try` around `:81-83`, catch `:85-88` | 500 `auth_user_lookup_failed` | Yes, controlled |
| 3 | Profile query — `auth.ts:96-115` | Query throws (PostgREST/client/runtime) or returns `profileError` | `try` around `:99-106`, catch `:107-110`; result-error branch `:112-115` | 500 `authorization_check_failed` | Yes, controlled |
| 4 | Unhandled/runtime/module/import — outside the above `try` blocks | `requireAllowedOrigin` synchronous error, response/serialization error, Deno.serve/runtime/module load failure, top-level import failure, or an unforeseen throw in the success path | No local catch; platform/Deno returns 500 | Usually no controlled JSON code (empty/HTML/generic) | No — unhandled/platform |
| 5 | Success serialization — `auth.ts:123-134`, `admin-session/index.ts:10-16`, `util.ts:15-20` | Serialization/header/Response construction error (implausible for plain strings) | No local catch; platform 500 | Usually no controlled code | No — unhandled/platform |

See section 4.3 for the detailed trace and notes.

## 8) Root-cause ranking

### 8.1 Confirmed root cause
**None proven.** There is no safe runtime response body or `[admin-auth]` marker in the available evidence, and the exact deployed revision at the time of the 500s is not independently logged/verified. The actual failing operation is therefore not established.

### 8.2 Strongly supported hypothesis (not confirmed)
**Profile query error/throw in the deployed JWT wrapper → controlled 500 `authorization_check_failed`.**

Supporting evidence, assuming (A) the deployed revision is the current JWT wrapper (version 21 metadata from `PHASE_2D_11` and the prior hash claim) and (B) the missing/invalid 401 results are from that same revision:
1. Sign-in succeeds and the admin token is valid; the Flutter request carries that token to the staging `admin-session` URL.
2. Missing/invalid tokens return 401. In the current wrapper, `makeServiceClient` is called before `getUser`, and the invalid-token path is handled after `getUser` returns an error (`auth.ts:69-94`). Thus a 401 for invalid tokens proves the module/import, service-client creation, and `getUser` transport/response path are functional for token-present requests in that revision.
3. For a valid token, `getUser` is expected to return a user (`auth.ts:89-94`); the code then executes the `profiles` query (`:99-104`). A valid token that is rejected would normally 401, not 500, so the 500 is more consistent with a post-`getUser` failure.
4. The only remaining controlled 500 branch after a successful `getUser` is the profile query (`auth.ts:107-115`). Missing profile/non-admin would be 403, not 500. Therefore, under the current wrapper and current 401/500 behavior, a profile query error/throw is the only code path that produces the observed 500.
5. The prior report independently ranked profile lookup first, but that was a hypothesis, not proof. The current evidence supports it by elimination, not by a captured error.
6. The `PHASE_2D_11` smoke gate (2026-12-23) recorded missing/invalid bearer → 401 with no 500 on the deployed v21 function, supporting assumption (B) that the 401 path is functional in that revision. Live administrator tests were not performed, so the 500-for-valid-admin remains unverified at runtime.

What is still missing: the actual `[admin-auth] op=profile_lookup ...` marker or the JSON `authorization_check_failed` code; the `profileError`/PostgREST code/status; the deployed revision/time; and whether the 401s are from the same revision (live admin tests were not performed). The underlying cause of the profile query error is also unknown (service-role key/permissions/URL, PostgREST/DB availability, schema/column/row-shape mismatch, network/5xx, or an unhandled path). The 500 code alone does not distinguish these.

If assumption (A) or (B) is false, this ranking weakens substantially. In particular, if the deployed revision is the old legacy bundle or another JWT variant, the branch analysis must be redone against that source; the old legacy would normally 401 for a Supabase JWT, so it is unlikely but not impossible if an unrelated unhandled error occurs.

### 8.3 Unverified possibilities
- **`auth_user_lookup_failed` (getUser throws for the valid token):** possible but less likely. Invalid tokens reach `getUser` and return 401, showing the call can return errors; a valid token causing a throw would be unusual unless there is a token/Auth-specific issue. An Auth-service outage could affect both valid/invalid, which would likely 500 invalid too, contradicting the current 401 history.
- **Unhandled/platform/runtime/import failure (including the dynamic `esm.sh` import):** would often affect token-present invalid requests too, which would contradict the current invalid-401 history; the older 12-23 invalid-500 reports are a warning that this has occurred before. If those observations are current or the 401s are from a different revision, this becomes a serious candidate.
- **Older/different deployed source:** if the deployed bundle is not the current diagnostic wrapper, the branch analysis may not apply. The old legacy bundle would typically 401 for a Supabase JWT; another JWT variant could have different 500 paths. The exact deployed artifact is not independently logged.
- **Transient or intermittent DB/PostgREST/Edge issue:** retries still 500, but the failure could be persistent infrastructure rather than deterministic profile data. Logs/timestamps are needed.
- **Live schema/permission/row-shape condition not captured by migrations:** e.g., service-role grants/URL mismatch, missing/renamed column, view/row multiplicity, or a DB/PostgREST restriction. The migration defines `profiles.id uuid` / `role text`, and the profile was previously confirmed, but those do not prove the service-role query path/permissions in the current runtime.
- **Flutter diagnostic visibility gaps, not server causes:** the installed build may predate Stage A (no parsing), and the controller/UI discards `diagnosticCode` (generic message). These explain why the UI still looks generic even if the backend returns a controlled code; they do not cause the 500.
- **Stale token/incorrect URL:** unlikely. Sign-in and verification use the same staging URL/config; a stale/expired token would normally 401, and the prior smoke shows the request reaches the staging function. A build with different `--dart-define` values for sign-in vs verification is not present in the code/config.

### 8.4 Ruled-out or strongly disfavored explanations
- Legacy shared-code/login or `admin-login` 410 path: not used by Flutter; `admin-login` returns 410 by design.
- Flutter containing the service-role key: it does not; the config uses a publishable/anon key and the test asserts no `service_role` (`test/auth_service_contract_test.dart:5-13`); the backend uses the service role server-side.
- Wrong Supabase project/URL for the verification request: the URL/ref default to staging and sign-in/verification share the config; sign-in succeeds; prior smoke shows the staging function. A project switch is not evidenced.
- Missing/invalid token handling regression: missing/invalid tokens return 401 per the current history; the 500 is for valid admin tokens.
- Old legacy `deploy3` bundle as the current cause of 500-for-valid-Supabase-JWT: it validates legacy `admin_sessions` rows and would normally return 401 invalid for a Supabase JWT; it also lacks `_shared/auth.ts`. It may be an older deployment, not the current one.
- “Profile missing” or “user is not admin” as the 500 cause: those are 403 branches, not 500.
- Generic Flutter mapping as the cause of the server 500: the Flutter 5xx mapping only changes the message/state; the server returns 500. The diagnostic-code loss is a visibility gap, not the server failure.
- Prior profile lookup as a confirmed root cause: it is a hypothesis, not proven.
- Deployment success alone as proof that deployed code matches local: not used alone; the prior hash comparison and asset/mtime evidence are assessed separately, and the later deployment lacks a log/manifest.

---

## 9) Missing evidence and the exact method needed

| Missing evidence | Why it matters | Exact read-only method | Safety/notes |
|---|---|---|---|
| Exact deployed admin-session revision/asset list/hash (especially whether `_shared/auth.ts` and the diagnostic wrapper are active) | Determines whether the section 4 branch analysis applies and whether the old legacy bundle is current | Supabase Dashboard/CLI function details/logs for the project ref; or re-run the prior SHA256 comparison of the deployed function bundle against local; or a new deployment log (requires authorization) | Do not deploy/change in this investigation; do not switch projects |
| Safe runtime marker/response code from the failing request (operation + code/status; JSON vs empty) | Distinguishes `make_service_client` / `get_user` / `profile_lookup` / unhandled and confirms the controlled code | Supabase function logs filtered to `[admin-auth]`/safe codes around the retry; or a read-only direct GET to `admin-session` with the existing access token (no re-login) using a logging client/proxy that prints status, content-type, and the JSON body, redacting all secrets; or the Flutter debug console from a build containing Stage A | A direct GET is read-only; do not paste tokens/keys; use the existing session/token where possible; if re-login is unavoidable, explain why a direct token request is insufficient |
| Correlation of the 401 missing/invalid results and the 500 valid-admin result to the same deployed revision/time | The elimination argument depends on the 401s proving the same code path is functional | Correlate log timestamps, function revision/deploy metadata, and the smoke-test records; if needed, an explicitly authorized smoke test against the same revision (missing/invalid 401, valid admin 200/500) | Do not repeat a full sign-in/login flow if a direct GET with the existing token produces the missing body/code; document the revision/time for each result |
| If the marker is `profile_lookup`: the PostgREST/DB error code/status and whether it is key/permissions, schema/column, row shape, or availability | The controlled code `authorization_check_failed` does not identify the underlying cause | Read the safe code/status in the marker; if insufficient, use authorized read-only SQL/PostgREST diagnostics: service-role URL/key/grant/role, `profiles` schema/columns/row, DB/PostgREST availability, query shape; no schema/RLS changes. If a code change is needed to log more, add only safe code/status (no message/secrets) and deploy with authorization | Do not log tokens/keys/emails/request bodies; do not change schema/RLS/auth checks |
| If the marker is `get_user`: Auth service/token/transport detail; if `make_service_client`: env/key/import detail | Confirms the alternative 500 paths | Same log marker; authorized read-only checks of function env/secrets and Edge Runtime import behavior; validate the dynamic `esm.sh` import on the deployed runtime if implicated | No secret dumping; use safe code/status; no remote changes |
| Installed Flutter build/version and whether it includes Stage A; debug console output | Determines whether the diagnostic code is parsed at all and whether the controller/UI gap is the only visibility issue | Check the installed app version/build and debug console; if absent, rebuild with Stage A in a debug/diagnostic build (requires build/deploy authorization) or use a temporary diagnostic client | Do not distribute a diagnostic build without authorization; keep secrets out of logs |
| Response content-type/body (JSON vs empty/HTML) and whether the 500 is from the function or an upstream gateway | Distinguishes a controlled `authorization_check_failed` from an unhandled/platform 500 and explains the `http_500` fallback | Capture status/content-type/body from the read-only request/log, redacted; or inspect platform/gateway logs | Do not log the Authorization header or tokens; body may contain no secrets in the controlled error, but redact anyway |
| Exact deployment log/manifest for the later diagnostic version (version 21) | Resolves the deploy3 old-bundle vs prior hash-match conflict and the stale 12-23 invalid-500 evidence | Supabase deployment/function history or CLI logs; re-run/record SHA256 comparisons; correlate with file mtimes and test timestamps | Read-only; no deploy in this investigation |

Concrete read-only capture method (no secrets in output):

1. Use the existing access token from the app's secure storage or a debug build. Do not print the token; store it in a shell variable, e.g. `$token = '<existing-token>'` (value not shown).
2. Send a read-only GET and print only safe fields:
   ```powershell
   $r = Invoke-WebRequest -Uri 'https://xjouxhpmojxpdjbqmstj.supabase.co/functions/v1/admin-session' -Headers @{ Authorization = "Bearer $token"; Accept = 'application/json' } -Method GET
   [pscustomobject]@{ Status = $r.StatusCode; ContentType = $r.Headers['Content-Type']; Body = $r.Content } | Format-List
   ```
3. Record only the status, content-type, and JSON body. Do not log headers, the token, or any other secret. If the body contains `authorization_check_failed`, `auth_user_lookup_failed`, or `admin_auth_unavailable`, the operation is identified. If the body is empty/HTML, treat it as an unhandled/platform 500 and inspect gateway logs.
4. If the installed build predates Stage A, use a debug build that contains Stage A so the service `debugPrint` emits `[admin-auth] verification failed status=... code=...` in the console. Do not distribute that build without authorization.
5. For the deployed revision, run read-only `npx supabase functions list --project-ref xjouxhpmojxpdjbqmstj` and record the version/hash/updated_at; compare with the local hashes in section 5.1. Do not deploy.
6. For a profile-query failure, use authorized read-only SQL/PostgREST diagnostics to inspect the service-role URL/key/grants/role, `profiles` schema/columns/row, DB/PostgREST availability, and query shape. Do not change schema/RLS/auth checks.

The most essential missing evidence is the safe marker/response code from the actual failing request and the deployed revision. Without those, the profile-lookup hypothesis remains the strongest but unproven explanation.

---

## 10) Recommended minimal corrective action (if justified)

No fix is justified as proven yet. The minimal justified action is evidence collection, not an auth change:

1. **Obtain the safe runtime marker/response code and deployed revision** using the read-only methods in section 9. Do not change auth/authorization logic.
2. **If the marker is `profile_lookup` / `authorization_check_failed`:** the minimal corrective action is to repair the profile query path using read-only diagnostics—verify the service-role URL/key/grants/role, PostgREST/DB availability, and the live `profiles` schema/columns/row/query shape. If the cause is a secret/config/grant/schema/permission issue, correct that specific condition; do not alter the JWT verification or admin-role logic. If a code change is required (for example, a safe deeper log of the PostgREST code/status, or a query fix), deploy only `admin-session`/its shared bundle with explicit authorization, include all required assets (`_shared/auth.ts`, `db.ts`, `cors.ts`, `util.ts`), and verify the deployed hash/asset list.
3. **If the marker is `get_user` / `auth_user_lookup_failed`:** repair the Auth lookup/token path; if the dynamic `esm.sh` import or runtime is implicated, validate/fix the import/runtime on the Edge Runtime with a safe diagnostic, without weakening verification.
4. **If the marker is `make_service_client` / `admin_auth_unavailable`:** repair the service-client env/key/import path. Note the current invalid-401 history suggests this is not the current path, but the older invalid-500 reports make it a possible revision-specific cause.
5. **If no marker appears:** re-verify the deployed source/hash/asset list and whether logs are captured; if the deployed bundle is older or missing the diagnostic wrapper, redeploy the diagnostic bundle with explicit authorization and capture the marker. Do not roll back to the old legacy session-table/shared-code implementation.
6. **Flutter diagnostic gap (separate, minor):** surface `AuthFailure.diagnosticCode` in debug/UI (the controller currently stores only the message) so the backend code is visible without relying on a debug print. This is a diagnostic/UX improvement, not the root cause, and should be a separate authorized change.
7. **Validation/rollback:** any redeploy should use the staging ref, include a smoke gate (missing/invalid 401, valid admin 200, non-admin 403, unexpected 500 → rollback), and preserve the last known good JWT wrapper. Do not reintroduce the legacy shared-code/cookie/session-table path. The current 500 is server-side; Flutter-only message changes will not fix it.

---

## 11) Security and deployment implications

- **Secrets:** no access tokens, refresh tokens, passwords, anon/publishable key values, service-role keys, or other secrets were printed or logged. The current backend logs only safe operation/outcome/code/status via `[admin-auth]` (`auth.ts:41-45`); the Flutter logs only status/allowlisted code (`supabase_auth_service.dart:413-417`). Any deeper logging must remain secret-free: never log Authorization headers, tokens, service keys, request bodies, emails, or full PostgREST messages that could contain sensitive identifiers/URLs. The service-role key remains server-side only.
- **Authentication/authorization:** do not disable `verify_jwt`/in-function JWT verification or the admin-profile/role check to work around the 500. The current wrapper performs server-side `getUser` and a `profiles.role = 'admin'` check; the old legacy shared-code/cookie/session-table path must not be reintroduced. A 500 is a server failure; bypassing verification would be unsafe.
- **Deployment:** the old `deploy3` asset list omitted `_shared/auth.ts`; the current diagnostic wrapper/auth.ts are uncommitted/untracked. A redeploy must include the full shared bundle and be verified by hash/asset list. The later deployment lacks a log/manifest; preserve the ability to reproduce the exact revision. The deploy JSON’s `environment: "production"` is a Supabase environment label, while the project name/label is STAGING; the ref `xjouxhpmojxpdjbqmstj` is authoritative. Do not switch projects or assume data-environment semantics from the label alone.
- **Local vs deployed reproducibility:** the current local `cors.ts` and `admin-session/index.ts` have substantive content changes versus git HEAD (`dc2cd03`); `db.ts` matches HEAD except line endings; `_shared/auth.ts` is untracked. `db.ts` uses a dynamic unpinned `esm.sh` import, which is an Edge Runtime compatibility risk. A clean redeploy from HEAD would not reproduce the diagnostic bundle or the current CORS/admin-session changes; verify hashes/assets before any redeploy.
- **Diagnostic code handling:** the Flutter allowlist/sanitization is safe, but the controller/UI currently drops `diagnosticCode`. Fixing that is a visibility improvement, not a security fix; ensure any UI/debug display never includes tokens/keys/emails and remains debug/scoped appropriately.
- **Rollback:** keep the last known good JWT diagnostic wrapper; if a new deploy worsens the 500 or breaks 401/403 contracts, roll back to that known-good revision (not the old legacy bundle) and re-run the smoke gates. The old legacy bundle is not a safe fallback for the Flutter Supabase-JWT flow.

---

## 12) No modifications or remote changes

This investigation was read-only. No source code, tests, configuration, secrets, environment variables, database schema, RLS, roles, administrator accounts/passwords, Edge Functions, deployments, uploads/deletes, migrations, or project references were changed. No remote state was modified and no new remote request was made. The prior Stage A changes were not overwritten or reverted. The only file updated by this investigation is this report, `ADMIN_SESSION_HTTP_500_ROOT_CAUSE_REPORT.md`.

**STOP — awaiting explicit authorization before any corrective action, deployment, or further remote testing.**