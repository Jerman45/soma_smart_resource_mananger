# PHASE 2A — Backend Compatibility Implementation Report
## SOMA SMART Resource Manager (controlled backend compatibility layer)

**Status:** Phase 2A implementation completed locally (no deployment, no remote DB changes, no production changes). **Phase 2B NOT started.**

**Date:** 2026-12-19 (local workspace date)

---

## 1) Verified target project and environment

### Verified (local evidence)
- Canonical Resource Manager folder (user-selected): `D:\jprojects\soma_smart_resource_mananger` (exists; contains Flutter scaffold and this report).
- Existing website/backend source inspected: `D:\jprojects\soma-smart\soma-smart`.
- Existing backup present (not modified): `D:\jprojects\soma-smart\_backup_before_admin_removal_20261218_172901`.
- Supabase local config: `D:\jprojects\soma-smart\soma-smart\supabase\config.jsonc` (`project_id: "soma-smart"`, DB major version 17).
- Linked project ref (local CLI metadata): `D:\jprojects\soma-smart\soma-smart\supabase\.temp\project-ref` = `xjouxhpmojxpdjbqmstj`.
- Migration comment references the same staging target (`xjouxhpmojxpdjbqmstj`) for admin access foundation.
- Edge Function source directories present under `D:\jprojects\soma-smart\soma-smart\supabase\functions\` (10 existing admin functions + `_shared`).

### Not conclusively verified (by design / no remote inspection)
- Actual remote Supabase project state, deployed function versions, remote secrets, and remote schema drift were **not** verified (no Supabase CLI/Deno runtime available locally for deployment checks; no remote operations performed).
- `.env.local` / `.env.staging.local` exist in the website repo but were **not read** (may contain secrets).
- This report does **not** claim remote production/staging parity; it only describes local source changes.

### Safety stop condition
- No remote operation was attempted. Because remote target could not be conclusively proven beyond local metadata, no deploy/migration/secret/DB action was performed (consistent with instructions).

---

## 2) Files inspected

### Resource Manager workspace
- `D:\jprojects\soma_smart_resource_mananger` (folder listing only; no existing files modified)

### Website/Supabase backend (read-only inspection)
- `D:\jprojects\soma-smart\soma-smart\supabase\config.jsonc`
- `D:\jprojects\soma-smart\soma-smart\supabase\.temp\project-ref`
- `D:\jprojects\soma-smart\soma-smart\supabase\migrations\202611040001_initial_schema.sql`
- `D:\jprojects\soma-smart\soma-smart\supabase\migrations\202611080002_material_categories.sql`
- `D:\jprojects\soma-smart\soma-smart\supabase\migrations\202612130001_add_literature_in_english_subject.sql`
- `D:\jprojects\soma-smart\soma-smart\supabase\migrations\202612160001_admin_access_foundation.sql`
- `D:\jprojects\soma-smart\soma-smart\supabase\functions\_shared\cors.ts`
- `D:\jprojects\soma-smart\soma-smart\supabase\functions\_shared\db.ts`
- `D:\jprojects\soma-smart\soma-smart\supabase\functions\_shared\ratelimit.ts`
- `D:\jprojects\soma-smart\soma-smart\supabase\functions\_shared\session.ts`
- `D:\jprojects\soma-smart\soma-smart\supabase\functions\_shared\util.ts`
- `D:\jprojects\soma-smart\soma-smart\supabase\functions\admin-login\index.ts`
- `D:\jprojects\soma-smart\soma-smart\supabase\functions\admin-session\index.ts`
- `D:\jprojects\soma-smart\soma-smart\supabase\functions\admin-logout\index.ts`
- `D:\jprojects\soma-smart\soma-smart\supabase\functions\admin-upload\index.ts`
- `D:\jprojects\soma-smart\soma-smart\supabase\functions\admin-resource\index.ts`
- `D:\jprojects\soma-smart\soma-smart\supabase\functions\admin-taxonomy\index.ts`
- `D:\jprojects\soma-smart\soma-smart\supabase\functions\admin-reports\index.ts`
- `D:\jprojects\soma-smart\soma-smart\supabase\functions\admin-messages\index.ts`
- `D:\jprojects\soma-smart\soma-smart\supabase\functions\admin-profiles\index.ts`
- `D:\jprojects\soma-smart\soma-smart\supabase\functions\admin-dashboard\index.ts`
- `D:\jprojects\soma-smart\soma-smart\src\lib\supabase.ts` (public client pattern confirmation)
- `D:\jprojects\soma-smart\soma-smart\src\lib\library.ts` (public resource retrieval confirmation)
- `D:\jprojects\soma-smart\soma-smart\src\App.tsx` (confirmed no admin frontend routes)

### Not inspected (safety)
- `.env.local`, `.env.staging.local`, deploy txt files, `tmp_*admin*.txt`, and any secret-bearing files were not read.

---

## 3) Files created or modified

### Modified (website backend source only)
- `D:\jprojects\soma-smart\soma-smart\supabase\functions\_shared\cors.ts`
  - Added explicit origin evaluation model (`browser_allowed` / `native_no_origin` / `blocked`).
  - Added `requireAllowedOrigin()` gate used by admin endpoints.
  - Preserved exact trusted-origin matching for browser requests.
  - Allowed missing-Origin requests only as non-browser transport (not authentication).
  - Added `x-soma-client` to allowed headers (harmless compatibility; not used as auth).
- `D:\jprojects\soma-smart\soma-smart\supabase\functions\admin-login\index.ts`
  - Uses new origin gate.
  - Returns native session token in JSON success response (only on successful auth) while preserving cookie.
- `D:\jprojects\soma-smart\soma-smart\supabase\functions\admin-session\index.ts` (origin gate only)
- `D:\jprojects\soma-smart\soma-smart\supabase\functions\admin-logout\index.ts` (origin gate only)
- `D:\jprojects\soma-smart\soma-smart\supabase\functions\admin-upload\index.ts` (origin gate only)
- `D:\jprojects\soma-smart\soma-smart\supabase\functions\admin-resource\index.ts` (origin gate only)
- `D:\jprojects\soma-smart\soma-smart\supabase\functions\admin-taxonomy\index.ts` (origin gate only)
- `D:\jprojects\soma-smart\soma-smart\supabase\functions\admin-reports\index.ts` (origin gate only)
- `D:\jprojects\soma-smart\soma-smart\supabase\functions\admin-messages\index.ts` (origin gate only)
- `D:\jprojects\soma-smart\soma-smart\supabase\functions\admin-profiles\index.ts` (origin gate only)
- `D:\jprojects\soma-smart\soma-smart\supabase\functions\admin-dashboard\index.ts` (origin gate only)

### Created (website backend source/tests)
- `D:\jprojects\soma-smart\soma-smart\supabase\functions\admin-resource-list\index.ts` (new admin-only resource listing endpoint)
- `D:\jprojects\soma-smart\soma-smart\supabase\functions\_shared\cors_test.ts` (Deno unit tests)
- `D:\jprojects\soma-smart\soma-smart\supabase\functions\_shared\util_test.ts` (Deno unit tests)
- `D:\jprojects\soma-smart\soma-smart\supabase\functions\_shared\session_test.ts` (Deno unit tests)

### Created (Resource Manager folder)
- `D:\jprojects\soma_smart_resource_mananger\PHASE_2A_BACKEND_IMPLEMENTATION_REPORT.md` (this report)

### Not modified (confirmed intent)
- No public website frontend files in `D:\jprojects\soma-smart\soma-smart\src\` changed.
- No migrations, RLS policies, storage policies, DB schema, secrets, roles, or access-code configuration changed.
- No Resource Manager Flutter app source files changed.

---

## 4) Native login response contract

### Endpoint
- `POST /functions/v1/admin-login`

### Request
- Headers: `Content-Type: application/json`
- Browser requests: `Origin` must be an explicitly trusted allowed origin.
- Native requests: may omit `Origin` (treated as non-browser transport; not authentication).
- Body:
  ```json
  { "code": "<administrator access code>" }
  ```

### Successful response (only on successful authentication)
- Status: `200`
- Sets cookie (browser compatibility preserved):
  - `Set-Cookie: admin_session=<session_token>; Path=/; HttpOnly; Secure; SameSite=None; Max-Age=28800`
- JSON body:
  ```json
  {
    "ok": true,
    "session_token": "<opaque session token>",
    "token_type": "Bearer",
    "expires_at": "<ISO-8601 timestamp>",
    "admin_profile_id": "<admin profile uuid>"
  }
  ```

### Contract notes
- `session_token` is exposed **only** in this successful login response.
- Token is opaque; server stores only SHA-256 hash.
- Session duration remains 8 hours (`expires_at` = login time + 8 hours).
- Native client must store token in secure OS storage and send `Authorization: Bearer <session_token>`.
- Token must not be placed in URLs and must not be logged.

### Failure responses (generic/preserved)
- Invalid request shape: `400 {"error":"invalid_request"}`
- Invalid credentials: `401 {"error":"invalid_code"}` (generic; preserved)
- Rate limited/locked out: `429 {"error":"too_many_attempts"}` with `retry-after`
- Blocked browser origin: `403 {"error":"origin_not_allowed"}`
- Method/config/server errors: generic error codes (`method_not_allowed`, `misconfigured`, `server_error`)

---

## 5) Native session validation contract

### Endpoints supporting native Bearer auth
- `GET /functions/v1/admin-session`
- `POST /functions/v1/admin-logout`
- `GET /functions/v1/admin-dashboard`
- `POST /functions/v1/admin-resource-list` (new)
- Existing admin POST endpoints also support same session validation mechanism (`admin-upload`, `admin-resource`, `admin-taxonomy`, `admin-reports`, `admin-messages`, `admin-profiles`).

### Request authentication
- Preferred for native: `Authorization: Bearer <session_token>`
- Existing browser cookie also accepted: `Cookie: admin_session=<session_token>`
- Token extraction precedence (existing): cookie first, then Bearer.

### Session validation (server-side)
A token is accepted only when all checks pass:
1. Token is present.
2. SHA-256 hash matches a stored `admin_sessions.token_hash`.
3. Session is not revoked.
4. Session is not expired.
5. Session `code_version` matches current `admin_access_config.code_version`.
6. Bound profile exists and has `role = 'admin'`.

### Validation response (`admin-session`)
- Success: `200 {"ok":true,"admin_profile_id":"...","expires_at":"..."}`
- Failure: `401 {"ok":false,"reason":"missing"|"invalid"|"expired"|"revoked"|"version_mismatch"|"not_admin"}` (coarse reason, no secrets)

### Logout contract
- `POST /functions/v1/admin-logout`
- Accepts cookie or Bearer token.
- Revokes server-side session by token hash (best-effort when token present).
- Clears browser cookie (`Max-Age=0`) in response.
- Response: `200 {"ok":true}`.

---

## 6) Browser authentication compatibility

### Preserved
- Browser cookie-based login flow preserved (`admin_session` HttpOnly/Secure/SameSite=None/Max-Age=28800).
- Browser session validation via cookie preserved.
- Browser logout via cookie preserved (and cookie cleared).
- Existing endpoint methods, paths, and action contracts preserved.
- Existing generic invalid-credentials response preserved.
- Existing rate-limit/lockout behavior preserved.
- Existing 8-hour session duration preserved.

### Compatibility note
- Login now also returns a JSON body containing the session token on success. This is additive for browser clients and required for native clients. Browser cookie flow remains functional.

---

## 7) Origin/CORS security design

### Implemented model
- **Browser request (Origin header present):** allowed only if Origin exactly matches trusted allowlist from `ALLOWED_ORIGIN` (comma-separated). If `ALLOWED_ORIGIN` is unset, only `http(s)://localhost` / `http(s)://127.0.0.1` are allowed for local development. Untrusted/unknown browser origins receive `403 {"error":"origin_not_allowed"}`.
- **Native/non-browser request (no Origin header):** request is allowed through the transport/origin gate as a non-browser call. This is explicitly **not** authentication. Protected endpoints still require valid admin session token; login still requires valid access code + rate limiting + lockout.
- **No wildcard CORS.** No arbitrary Origin reflection.
- **No Origin-as-auth.** Missing Origin never grants access.

### CORS headers
- Trusted browser origin: `Access-Control-Allow-Origin: <exact origin>`, `Access-Control-Allow-Credentials: true`, `Vary: Origin`.
- Native/no-origin: no permissive `Access-Control-Allow-Origin`/credentials CORS grant emitted.
- Allowed methods: `GET, POST, OPTIONS`.
- Allowed headers: `content-type, authorization, x-soma-client`.

### Why this is safe
- Browser cross-origin requests include `Origin`; untrusted browser origins are still blocked.
- Native clients are not protected by browser CORS; server-side authentication/rate limiting is the real control.
- All admin data operations remain behind server-side session validation (`validateSessionWithConfig`) and service-role execution only after auth.

### Residual consideration
- A non-browser attacker can also omit Origin; this is acceptable because it confers no authentication and all protected actions still require valid session token and login remains rate-limited/locked out.

---

## 8) Administrator resource-list endpoint contract

### Endpoint
- `POST /functions/v1/admin-resource-list` (new)

### Authentication
- Required. Valid admin session via `Authorization: Bearer <session_token>` or existing cookie.
- Unauthenticated/invalid session: `401 {"error":"unauthorized"}`.

### Request
```json
{
  "action": "list",
  "page": 0,
  "pageSize": 20,
  "q": "optional title search",
  "category": "<category uuid>",
  "subject": "<subject uuid>",
  "level": "Ordinary Level (O-Level)",
  "classLevel": "Form I",
  "year": 2025,
  "status": "draft",
  "sort": "recent"
}
```

### Request rules
- `action`: required, must be `list`.
- `page`: integer >= 0, default `0`.
- `pageSize`: integer 1..100, default `20`.
- `q`: optional string, trimmed, max 120 chars; title ILIKE search (parameterized).
- `category`/`subject`: optional UUIDs.
- `level`: optional, one of existing academic levels.
- `classLevel`: optional, one of existing class levels.
- `status`: optional `draft` or `published`; omitted returns both.
- `year`: optional integer 1900..2200.
- `sort`: `recent` (default), `oldest`, `title`, `downloads`.

### Success response
```json
{
  "ok": true,
  "items": [
    {
      "id": "...",
      "title": "...",
      "description": "...",
      "keywords": [],
      "category_id": "...",
      "subject_id": "...",
      "academic_level": "...",
      "class_level": "...",
      "academic_year": 2025,
      "author": "...",
      "publisher": "...",
      "cover_image_path": "...",
      "file_path": "...",
      "file_format": "pdf",
      "file_size": 123,
      "status": "draft",
      "download_count": 0,
      "uploaded_by": "...",
      "modified_by": "...",
      "created_at": "...",
      "updated_at": "...",
      "categories": { "id": "...", "name": "..." },
      "subjects": { "id": "...", "name": "...", "academic_level": "..." }
    }
  ],
  "page": 0,
  "pageSize": 20,
  "total": 1
}
```

### Error responses
- `400 invalid_request` / `invalid_action` / `invalid_page` / `invalid_page_size` / `invalid_category` / `invalid_subject` / `invalid_academic_level` / `invalid_class_level` / `invalid_status` / `invalid_sort` / `invalid_year`
- `401 unauthorized`
- `403 origin_not_allowed` (blocked browser origin)
- `405 method_not_allowed`
- `500 read_failed` / `server_error`

### Notes
- Includes published and unpublished resources (admin-only).
- Uses existing DB schema and service-role reads after session validation.
- No service-role credentials or secret values returned.
- Empty results return `items: []` with `total: 0`.
- Public website access paths were not changed; unpublished resources remain non-public.

---

## 9) Security controls preserved

- Access-code verification remains server-side, constant-time compare against `ADMIN_ACCESS_CODE` env secret.
- No access code stored in DB; no access code exposed/logged.
- Session tokens are random, opaque; only SHA-256 hashes stored in DB.
- 8-hour session duration preserved.
- Session validation remains server-side (hash + expiry + revocation + code_version + admin profile role).
- Logout revokes server-side session.
- Rate limiting/lockout preserved (`admin_login_attempt` / `admin_login_reset`, 5 failures/15 min => 15 min lockout).
- Single-admin binding preserved (`ADMIN_PROFILE_ID`).
- Service-role key remains server-side only in Edge Functions.
- RLS policies unchanged; no protected table made publicly writable.
- No DB schema/migration/storage policy/role/access-code changes.
- No secrets in responses. Session token returned only on successful login.
- Generic invalid-credentials response preserved.
- Browser exact-origin allowlist preserved.
- No wildcard CORS.

---

## 10) Automated tests performed and their results

### Created tests (Deno)
- `supabase/functions/_shared/cors_test.ts`
  - missing origin treated as native/no-origin (not blocked)
  - trusted localhost origin allowed when allowlist unset
  - untrusted browser origin blocked when allowlist unset
  - exact configured origin allowed
  - configured allowlist blocks localhost/unlisted origins
  - missing origin remains allowed as native transport even with allowlist configured
  - blocked browser origin returns 403 `origin_not_allowed`
  - browser CORS headers include exact ACAO + credentials
  - native/no-origin headers do not emit permissive ACAO/credentials
- `supabase/functions/_shared/util_test.ts`
  - constant-time equal/different/length cases
  - SHA-256 stable hex digest
  - secure token format/uniqueness
- `supabase/functions/_shared/session_test.ts`
  - cookie extraction
  - Bearer extraction
  - cookie precedence
  - missing token rejected
  - valid token + matching version + admin profile accepted
  - revoked token rejected
  - expired token rejected
  - code version mismatch rejected
  - non-admin profile rejected

### Executed
- **Not executed (runtime unavailable).** `deno` is not installed on this machine (`deno` command not found). `supabase` CLI also not found. No Deno test runtime was available to execute the new tests.

### Static verification performed
- `git diff --stat` in website repo confirmed only intended backend source files modified (11 files; no `src/` changes).
- New files confirmed created: `admin-resource-list/index.ts` and 3 `_shared/*_test.ts` files.
- Manual code review performed for all modified handlers to confirm origin gate usage and preserved auth checks.

### Tests not performed (and why)
- Deno unit test execution: Deno not installed.
- Live endpoint integration tests (login/session/logout/resource-list/upload/resource): no local Supabase/Edge runtime started, no secrets used, and instructions forbid deploy/remote changes.
- Real access-code login test: explicitly forbidden / unsafe (and secrets must not be used).
- Browser end-to-end cookie regression against running app: no running local app/runtime session used; browser flow preserved by code inspection (cookie still set/cleared, session validation unchanged).
- RLS policy runtime verification: no remote DB interaction performed; RLS SQL unchanged.

---

## 11) Known limitations

- Native support is implemented in source but **not deployed**.
- New/modified functions were **not runtime-executed** in this environment (no Deno/Supabase local runtime).
- `admin-resource-list` search is title-only ILIKE (parameterized/safe) rather than multi-field full-text search; avoids PostgREST filter-string injection risk without DB changes.
- `admin-resource-list` does not currently expose a separate "total published/draft" summary; it returns filtered `total` and items.
- No idempotency/reconciliation endpoint added for upload/create timeout recovery (documented below).
- No migration was added (none required for this scope).

---

## 12) Deployment requirements (for later, after approval)

1. Review this report and code diff.
2. Deploy updated Edge Functions to the intended staging project (after target confirmation): `admin-login`, `admin-session`, `admin-logout`, `admin-upload`, `admin-resource`, `admin-taxonomy`, `admin-reports`, `admin-messages`, `admin-profiles`, `admin-dashboard`, and new `admin-resource-list` (and shared modules as bundled).
3. Ensure runtime environment has required secret/config names configured (values not handled here).
4. Run smoke tests on staging:
   - browser login/session/logout still works;
   - native-style login returns token on success;
   - Bearer session validation works;
   - admin-resource-list returns published+unpublished for authorized admin only;
   - public website still shows only published resources.
5. Do not deploy to production without explicit approval.

---

## 13) Required runtime configuration variable NAMES only (never values)

- `ALLOWED_ORIGIN`
- `SUPABASE_URL`
- `SUPABASE_SERVICE_ROLE_KEY`
- `ADMIN_ACCESS_CODE`
- `ADMIN_PROFILE_ID`

*Note:* `SUPABASE_URL` / `SUPABASE_SERVICE_ROLE_KEY` are standard Supabase Edge Function runtime secrets; the function code reads them. No values were read, printed, or recorded.

---

## 14) Remaining blockers before Phase 2B

1. **Explicit approval/review of Phase 2A code changes** (this diff/report).
2. **Staging deployment approval** for modified/new Edge Functions (not performed).
3. **Runtime smoke testing on staging** (needs deployed functions + authorized test process; no real access-code use in automated tests).
4. **Decision on search scope** for `admin-resource-list` (current safe title-only ILIKE vs. approved multi-field search strategy).
5. **Decision/fix plan for known resource API issues (later phase):**
   - `admin-resource` `update` / `set_published` return success shape without confirming a row was actually matched/updated.
   - Replacing `file_path`/`cover_image_path` via update does not clean up old Storage objects (orphan risk).
   - Upload->resource-create is two-step with no reconciliation/idempotency endpoint for timeout recovery.
   - Delete is DB-first then best-effort storage cleanup (can leave orphan object if storage delete fails; reverse can also be problematic).
6. **Flutter Phase 2B scope approval** (client app implementation) after backend is deployed/verified.
7. **Confirm canonical app path naming** remains `D:\jprojects\soma_smart_resource_mananger` (existing scaffold already present there).

---

## Reviewed related resource API behavior (no unrelated fixes implemented)

### Findings
- **Update/set_published existence check:** `admin-resource` uses `.update(...).eq('id', id).select('id').maybeSingle()` but does not return 404 when `data` is null; it can return `ok:true` even when no row matched. This is a correctness issue (not fixed in Phase 2A).
- **Replacement orphan risk:** update accepts new `file_path`/`cover_image_path` but does not remove previously referenced Storage objects. Old objects may remain orphaned.
- **Upload/create reconciliation gap:** `admin-upload` creates a new random object path; `admin-resource create` is a separate call. A timeout between them can leave an uploaded object with no DB row, or client uncertainty after create timeout. No idempotency key/reconciliation endpoint exists.
- **Delete ordering:** delete removes DB row first, then best-effort removes storage objects. If storage removal fails, object may be orphaned; DB row is already gone.
- **Retry safety:** uploads are non-upserting random paths (safe against overwrite) but can produce orphan objects on retries.

### Proposed safe later-phase solution (not implemented)
- Add existence checks for update/set_published/delete paths and return 404 when no row affected.
- Add explicit replacement workflow: accept `previous_file_path`/`previous_cover_image_path` (or read current row), update DB transactionally where possible, then cleanup old objects only after confirmed replacement; record cleanup failures for retry.
- Add idempotency key/client operation ID for create/upload reconciliation; or add admin reconciliation endpoint to confirm resource by id/path.
- Add orphan cleanup job/report (admin-only) rather than silent cleanup on every mutation.

---

## Final stop condition

Phase 2A backend compatibility changes are implemented locally and documented. **No Flutter app was created/continued, no Edge Functions deployed, no migrations applied, no public website modified.**

**Waiting for explicit user review and approval before Phase 2B.**