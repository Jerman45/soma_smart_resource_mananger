# PHASE 2A — Security Corrections Report
## SOMA SMART Resource Manager (narrowly scoped corrections)

**Status:** Phase 2A security corrections implemented locally. No deployment, no migrations, no remote operations, no secret modification. **Phase 2B NOT started.**

**Date:** 2026-12-19 (local workspace date)

---

## 1) Every file modified

### Modified (tracked)
- `D:\jprojects\soma-smart\soma-smart\supabase\functions\admin-login/index.ts` (H1 correction)

### Modified (untracked/new file from Phase 2A, corrected in this pass)
- `D:\jprojects\soma-smart\soma-smart\supabase\functions\admin-resource-list/index.ts` (M3 + M4 corrections)

### Not modified in this correction pass
- `D:\jprojects\soma-smart\soma-smart\supabase\functions\_shared\cors.ts` (already correct for H1; origin classification used by login)
- `D:\jprojects\soma-smart\soma-smart\supabase\functions\_shared\session.ts` (no change needed)
- `D:\jprojects\soma-smart\soma-smart\supabase\functions\admin-session/index.ts` (no change needed)
- `D:\jprojects\soma-smart\soma-smart\supabase\functions\admin-logout/index.ts` (no change needed)
- Other admin handlers (`admin-dashboard`, `admin-upload`, `admin-resource`, `admin-taxonomy`, `admin-reports`, `admin-messages`, `admin-profiles`) — no code change needed for M2 (see section 3).
- No website frontend files, no migrations, no RLS/storage policies, no secrets/config values.

---

## 2) Each finding corrected

| Finding | Status | Result |
|---|---|---|
| H1 — session token returned to browser login JSON | **Corrected** | Browser-allowed Origin login now receives cookie + JSON without `session_token`; native no-Origin login receives token JSON. |
| M2 — service-role client created before session validation | **Not practical to change safely** (documented) | All protected handlers need service-role DB access to perform server-side session validation because `admin_sessions`/`admin_access_config`/`profiles` are service-role-only (RLS enabled, no anon/authenticated policies). Client object construction does not perform DB queries; privileged business DB operations remain after successful validation. Login must also keep DB access before code success for rate limiting. |
| M3 — resource-list response fields broader than needed | **Corrected (minimal reduction)** | Removed `uploaded_by` and `modified_by` from admin-resource-list select. Kept all fields required for listing, editing, replacement, publication, deletion, and offline sync/reconciliation. |
| M4 — no upper bound on page/offset | **Corrected** | Added `MAX_PAGE = 10000` and max-offset guard; invalid/negative/excessively large/malformed pagination rejected with `400 invalid_page` / `invalid_page_size`. |

---

## 3) Exact implementation details

### H1 (`supabase/functions/admin-login/index.ts`)
- Replaced `requireAllowedOrigin()` usage with explicit `evaluateOrigin()` classification.
- If `evaluation.kind === "blocked"`: return `403 origin_not_allowed` (unchanged).
- `origin`/CORS headers are set only for `browser_allowed` origins; missing Origin is treated as `native_no_origin` transport only (not authentication).
- Login logic unchanged before success: IP hash, read-only lockout check, access-code constant-time compare against `ADMIN_ACCESS_CODE`, `admin_login_attempt` RPC recording, 429 on rate-limit/lockout, 401 `invalid_code` on bad code, `admin_login_reset` on success, session creation (8h), token hash stored server-side.
- Success response is now conditional:
  - `native_no_origin`: JSON includes `ok`, `session_token`, `token_type`, `expires_at`, `admin_profile_id` and sets HttpOnly cookie.
  - `browser_allowed`: JSON includes `ok`, `expires_at`, `admin_profile_id` (**no `session_token`, no `token_type`**) and sets the same HttpOnly cookie.
- No client-supplied header is used as proof of native identity.
- No token logging added.

### M4 (`supabase/functions/admin-resource-list/index.ts`)
- Added constants: `MAX_PAGE_SIZE = 100` (existing), `DEFAULT_PAGE_SIZE = 20` (existing), `MAX_PAGE = 10000` (new).
- Validation:
  - `page` must be integer >= 0 and <= `MAX_PAGE` else `400 invalid_page`.
  - `pageSize` must be integer 1..100 else `400 invalid_page_size`.
  - computed `offset = page * pageSize` must be safe integer and <= `MAX_PAGE * MAX_PAGE_SIZE` else `400 invalid_page`.
- Uses `offset` for range query (`from = offset`, `to = offset + pageSize - 1`).
- Existing filters/search/sort/status/category/subject/level/class/year validation preserved.

### M3 (`supabase/functions/admin-resource-list/index.ts`)
- Removed `uploaded_by` and `modified_by` from select.
- Final response item fields (documented):
  - Resource metadata: `id`, `title`, `description`, `keywords`, `category_id`, `subject_id`, `academic_level`, `class_level`, `academic_year`, `author`, `publisher`, `cover_image_path`, `file_path`, `file_format`, `file_size`, `status`, `download_count`, `created_at`, `updated_at`
  - Joined category: `categories { id, name }` (or null)
  - Joined subject: `subjects { id, name, academic_level }` (or null)
- Rationale for kept fields:
  - Listing/display: id/title/description/status/download_count/dates/category/subject/format/size.
  - Editing: all editable metadata fields present.
  - Replacement: existing `file_path` and `cover_image_path` retained.
  - Publication/unpublication: `id` + `status` retained.
  - Deletion: `id` retained.
  - Offline sync/reconciliation: `id`, `updated_at`, `status`, `file_path`, `cover_image_path`, `file_format`, `file_size` retained.
- Removed as not required by client flows: `uploaded_by`, `modified_by` (server-managed audit IDs).

### M2 (analysis / no unsafe code change)
- Protected handlers pattern: origin gate/method checks -> `makeServiceClient()` -> `extractSessionToken()` -> `validateSessionWithConfig()` (DB-backed) -> 401 on failure -> privileged business operations.
- Moving client creation after validation is not practical because validation itself requires service-role DB reads on `admin_sessions`, `admin_access_config`, and `profiles` tables that have RLS enabled and no anon/authenticated policies.
- Actual privileged business DB/storage operations (resource/message/report/profile/taxonomy/upload/dashboard data access) occur only after successful session validation.
- `admin-login` necessarily uses DB before code success for lockout/rate-limit checks and session creation.
- `admin-logout` does not validate session (pre-existing); it only revokes presented token hash and clears cookie.

---

## 4) Browser versus native login response examples (placeholders only)

### Browser login (trusted/allowed Origin) — success
Request:
```http
POST /functions/v1/admin-login
Origin: https://<trusted-admin-origin>
Content-Type: application/json

{"code":"<ADMIN_ACCESS_CODE>"}
```

Response:
```http
HTTP/1.1 200 OK
Set-Cookie: admin_session=<OPAQUE_SESSION_TOKEN>; Path=/; HttpOnly; Secure; SameSite=None; Max-Age=28800
Content-Type: application/json
```
```json
{
  "ok": true,
  "expires_at": "<ISO_8601_EXPIRY>",
  "admin_profile_id": "<ADMIN_PROFILE_UUID>"
}
```

### Native login (no Origin header) — success
Request:
```http
POST /functions/v1/admin-login
Content-Type: application/json

{"code":"<ADMIN_ACCESS_CODE>"}
```

Response:
```http
HTTP/1.1 200 OK
Set-Cookie: admin_session=<OPAQUE_SESSION_TOKEN>; Path=/; HttpOnly; Secure; SameSite=None; Max-Age=28800
Content-Type: application/json
```
```json
{
  "ok": true,
  "session_token": "<OPAQUE_SESSION_TOKEN>",
  "token_type": "Bearer",
  "expires_at": "<ISO_8601_EXPIRY>",
  "admin_profile_id": "<ADMIN_PROFILE_UUID>"
}
```

### Invalid credentials (both cases) — unchanged generic failure
```json
{"error":"invalid_code"}
```

---

## 5) Tests executed and their actual results

| Test/check | Executed | Result | Notes |
|---|---:|---|---|
| Static diff review (`git diff --unified=5` for login/resource-list; `git diff --stat`) | Yes | PASS | Confirmed only intended H1/M3/M4 source changes; no unrelated files modified. |
| Static code review: H1 login branch | Yes | PASS | `session_token` only in `native_no_origin` branch; browser branch omits token; cookie set in both success branches. |
| Static code review: origin gate behavior | Yes | PASS | Blocked Origin rejected; missing Origin classified as native transport only; no client header used as auth proof. |
| Static code review: protected handlers | Yes | PASS | Protected endpoints still require `validateSessionWithConfig()` before privileged DB/storage business operations. |
| Static code review: pagination validation | Yes | PASS | Negative/too-large/malformed page/pageSize/offset rejected. |
| Static code review: secret/token logging | Yes | PASS | No token/secret logging statements found. |

---

## 6) Tests not executed and why

| Test | Why not executed |
|---|---|
| Deno unit tests (`_shared/cors_test.ts`, `_shared/util_test.ts`, `_shared/session_test.ts`) | `deno` is not installed in this environment; no tool installation/environment changes performed. |
| Live login/session/logout/resource-list integration tests | No local Supabase/Edge Function runtime available and no remote operations/deploy performed. |
| Real access-code login tests | Forbidden; secrets must not be used/read/requested. |
| Browser E2E cookie validation | No running deployed/local auth runtime used; verified by static inspection only. |
| RLS/storage policy runtime checks | No DB/remote operations; policies unchanged. |

---

## 7) Confirmation of no deployment/migration/remote/secret operations

- No Edge Functions deployed.
- No Supabase migrations run.
- No database tables, RLS policies, or Storage policies modified.
- No administrator roles changed.
- No administrator access code or Supabase secrets changed/read/printed/requested.
- No public student website frontend modified.
- No Phase 2B Flutter development started.
- No unrelated application functionality changed.

---

## 8) Remaining risks or limitations

- M2 could not be implemented as literal "client creation after validation" because session validation depends on service-role DB access; privileged operations are still post-validation. This is an architectural constraint, not an observed bypass.
- Corrections are local source changes only; not runtime-tested in this environment.
- `admin-resource-list` is a new untracked endpoint from Phase 2A (not deployed).
- Existing pre-Phase-2A resource API issues remain (documented previously): update/set_published existence checks, replacement storage orphan cleanup, upload/create reconciliation/idempotency.

---

## 9) Final recommendation

**PASS WITH CONDITIONS**

H1 and M4 are corrected in code. M3 is corrected with a minimal, documented field reduction. M2 is not safely/practically implementable as written without an auth-architecture change because server-side session validation requires service-role DB access; no privileged data operations were observed before successful validation. Before deployment, run Deno tests in an environment with Deno and perform staging smoke tests (browser cookie login without token in JSON, native no-Origin login with token, missing-origin unauthenticated rejection, untrusted Origin rejection, Bearer session validation, logout revocation). 

**Stopped. Awaiting explicit review/authorization before any deployment or Phase 2B development.**