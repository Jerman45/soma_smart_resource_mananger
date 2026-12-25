# PHASE 3 — IMPLEMENTATION PREPARATION REPORT (Stage A + Stage B)

## SOMA SMART Resource Manager

**Date:** 2026-12-25  
**Mode:** Stage A implementation (local only) + Stage B read-only investigation and planning.  
**Projects:**
- Flutter: `D:\jprojects\soma_smart_resource_mananger`
- Backend/read-only inspection: `D:\jprojects\soma-smart\soma-smart`
- Supabase staging: `xjouxhpmojxpdjbqmstj` (SOMA SMART STAGING)

**Restrictions honored:**
- No Supabase project switching.
- No administrator account or password changes.
- No database schema, RLS, role, or Edge Function changes.
- No uploads performed.
- No deployments.
- No production or remote secret access.
- Existing work preserved; backup created before Stage A modifications.

**Status:** Stage A implemented and verified locally. Stage B documented only. No Phase 3 implementation, upload, schema change, Edge Function change, or deployment has been performed. Stopping for review.

---

## 1) Stage A — Focused admin-session diagnostic improvement

### 1.1 Goal
Read the safe backend error code from the `admin-session` HTTP 500/503 response body, expose it for development/debug diagnostics, and preserve existing authentication behavior. Do not assume profile lookup is the cause.

### 1.2 Files changed (Flutter project only)
- `lib/data/services/supabase_auth_service.dart`
- `lib/domain/repositories/auth_repository.dart`
- `test/admin_session_diagnostic_test.dart` (new)
- `test/auth_controller_test.dart` (one Stage A regression test added)

Note: the working tree also contains pre-existing uncommitted modifications from prior work (including an auth controller/test refactor). Those changes were not overwritten, reverted, or attributed to Stage A. The Stage A increment is limited to the diagnostic code and the regression test described above.

Backup before modification:
`.backup/stageA_20261225T1400Z/`
Contains the pre-Stage-A versions of the three modified files plus `git-status.txt`, `git-diff-stat.txt`, and `SHA256SUMS.txt`.

### 1.3 Behavior changes
- Added `diagnosticCode` (nullable, safe) to `AuthFailure`.
- On HTTP `>= 500`, `verifyAdministrator` now:
  - Parses the existing JSON body.
  - Reads a code from `error` or `code` only when it matches the known controlled codes (`admin_auth_unavailable`, `auth_user_lookup_failed`, `authorization_check_failed`) and the safe pattern `[A-Za-z0-9_.-]{1,64}`.
  - Falls back to `http_<status>` when the body is malformed, non-JSON, empty, lacks a usable code, or contains an unrecognized safe-looking code.
  - Logs only `status` and the sanitized code via `debugPrint` in `kDebugMode`.
  - Preserves the existing user-facing 500 message and transient behavior (`code: 'server_unavailable'`, `isTransient: true`).
- Diagnostic codes must match the safe pattern and the known controlled-code allowlist. Unknown fields, tokens, passwords, and other body content are never copied into the message, diagnostic code, or log.
- 401 and 403 behavior is unchanged (messages, codes, transience, and absence of diagnostic code).
- 200 success behavior is unchanged.

### 1.4 Tests
New `test/admin_session_diagnostic_test.dart` covers:
- 500 `authorization_check_failed` → transient `server_unavailable` + diagnostic code.
- 500 `auth_user_lookup_failed` → same.
- 503 `admin_auth_unavailable` → same.
- Malformed HTML/JSON, empty body, missing/invalid/non-string/unsafe error codes → safe `http_500` fallback.
- An unrecognized but syntactically safe code (`unknown_stage_code`) → safe `http_500` fallback instead of being exposed/logged.
- Response bodies containing token-like/password-like fields are not exposed in the message, diagnostic code, or `toString()`.
- 401 remains `unauthorized`, non-transient, no diagnostic code.
- 403 `admin_profile_not_found` and generic 403 remain `forbidden`, non-transient, no diagnostic code.
- 200 still returns the admin verification result unchanged.

Added controller regression test: a 500 with diagnostic code still preserves the local session, blocks admin access, sets `verificationUnavailable`, and allows retry without signing out locally.

### 1.5 Verification results (actual)
- `flutter test`: **48 passed, 0 failed**.
- `flutter analyze`: **1 pre-existing info** — `'anonKey' is deprecated ... use publishableKey` at `lib/data/services/supabase_auth_service.dart:69`. This predates Stage A and was not introduced or silenced here.
- After formatting the two Stage A source files, the full suite still passes: **48 passed, 0 failed**. `flutter analyze` still reports only the pre-existing `anonKey` deprecation info (now line 69). `git diff --check` reports no whitespace errors in the two Stage A files. A formatting backup was created at `.backup/stageA_20261225T1435Z/`.
- No build, deploy, upload, or remote call was performed.

### 1.6 Limitation
This makes the failing stage diagnosable from the response body when the Edge Function returns one of its controlled codes. It does not prove which backend stage failed by itself; the actual marker must still be observed in authorized staging logs or a real login attempt. No backend change was made.

---

## 2) Stage B — Phase 3 investigation findings

### 2.1 Does `resources.file_path` have a unique constraint in the current database schema?

**Schema source: yes.** `supabase/migrations/202611040001_initial_schema.sql:49` defines:

```sql
file_path text not null unique,
```

This creates a unique constraint/index on `resources.file_path`. No later migration alters or drops it:
- `202611080002_material_categories.sql` — category data.
- `202612130001_add_literature_in_english_subject.sql` — subject data.
- `202612160001_admin_access_foundation.sql` — legacy admin session/login tables.

None of those touch `public.resources`.

**Live staging verification: not performed.** This environment has no authorized read-only SQL/CLI/database-credential path for the staging project, and service-role/DB credentials must not be requested or handled. The staging deployment reports state that no schema/migration changes were made during deployment. Therefore the current database is expected to match the migration, but the constraint must be confirmed with a read-only query before relying on it for idempotency.

Suggested read-only verification (authorized Supabase SQL editor or CLI; no writes):

```sql
select conname, contype, pg_get_constraintdef(oid)
from pg_constraint
where conrelid = 'public.resources'::regclass
  and contype in ('u', 'p');

select indexname, indexdef
from pg_indexes
where schemaname = 'public'
  and tablename = 'resources'
  and indexdef like '%file_path%';
```

Expected: a unique constraint/index on `file_path` (typically `resources_file_path_key`). If it is absent, duplicate `file_path` values would be possible and the retry design below must change.

**Operational implication:** `admin-resource` create returns a generic `400 create_failed` for any insert error, including a unique violation (`supabase/functions/admin-resource/index.ts:59`). The client cannot distinguish “duplicate file path / likely already created” from other validation errors from the status/code alone. Reconciliation must therefore treat `create_failed` as “possibly exists” and re-check, not as a definitive failure.

### 2.2 Can a stable draft identifier support server-side idempotency?

**Yes locally; not yet server-side.**

- The draft ID is a client-generated UUID v4 created in `lib/presentation/screens/add_resource/add_resource_screen.dart:161`:
  `final draftId = _loadedDraft?.id ?? widget.draftId ?? const Uuid().v4();`
- It is reused when editing an existing draft (`_loadedDraft?.id` or `widget.draftId`), so it is stable across saves/edits.
- It is persisted as the local primary key: `resource_drafts.id TEXT PRIMARY KEY` (`lib/data/local/app_database.dart:51`).
- The draft model carries `id` (`lib/domain/models/resource_draft.dart:51`), but the local table/model have **no server resource id, sync state, attempt count, or idempotency-key column** (`resource_draft.dart:141-160`, `app_database.dart:49-68`).
- The backend currently ignores any client draft id: `admin-upload` generates a random storage path (`admin-upload/index.ts:35-36`), and `admin-resource` generate/uses its own resource id and accepts only business fields (`admin-resource/index.ts:41-60`).

Conclusion: the UUID is a stable **client-side** idempotency identity and a good key to send to the server if the backend accepts it. True server-side idempotency requires a schema/contract change (e.g., a unique `client_draft_id`/`idempotency_key` column plus conflict handling). That is prohibited in this stage and must be a separately authorized Phase 3E/gated change.

### 2.3 Recovering when resource creation succeeds but the HTTP response is lost

Current flow is two independent calls:
1. `admin-upload` stores the file and returns `201 {ok, bucket, path}` with a server-generated random path (`admin-upload/index.ts:38-44`).
2. `admin-resource` creates the row and returns `201 {ok, id}` (`admin-resource/index.ts:41-60`).

There is no local remote-id/state mapping and no reconciliation endpoint. Failure modes:
- **Upload response lost:** the file may exist, but the client does not know the path. Retrying creates another object with a new random path → orphan + possible duplicate intent.
- **Create response lost after upload success:** the row and file may exist. Retrying create with the same known path would hit the unique constraint and return `400 create_failed`, which is ambiguous. Retrying with a new upload path would create a duplicate resource/file.
- **Delete cleanup failures:** `admin-resource` delete removes the DB row then attempts storage removal but ignores the removal error (`admin-resource/index.ts:106-107`), so an orphan can remain even on a normal delete.
- **Update replacement:** changing `file_path`/`cover_image_path` does not remove the old object (`admin-resource/index.ts:78-79`), leaving orphans.

**Safe recovery without backend/schema changes (best-effort):**
1. Persist the draft, idempotency key, uploaded path/metadata, and a `pendingUpload`/`reconciling` state **before** the first network call.
2. Use one logical attempt per operation; do not blindly retry after an ambiguous timeout/5xx.
3. On create ambiguity, call the read-only `admin-resource-list` and search for a row matching the known `file_path` plus stable metadata (title, description, category/subject ids, academic level/class/year, file format/size, status) within a bounded recent window. If exactly one match is found, adopt its id and mark synced.
4. If no match is found after a bounded reconcile, retry create once with the same `file_path`; accept `201` as success or treat `400 create_failed` as “possibly exists” and re-list. Do not upload a new file for the same logical resource during reconciliation.
5. If ambiguity persists (multiple matches, pagination/window limits, metadata drift), stop and mark the draft for manual review; never claim success.
6. Persist the server id and a terminal state only after confirmation. Keep the local file and draft intact.

**Residual risks:** `admin-resource-list` has no `file_path` or client-id filter, searches title with ILIKE, returns max 100 items/page and a 1,000,000 offset ceiling, does not return `uploaded_by`, and metadata may drift. It is not atomic with create. This can miss rows or produce ambiguous matches on large/edited datasets.

**Preferred end state (requires separate authorization):** accept a client idempotency key/draft id in `admin-resource` (and ideally `admin-upload`), add a unique server-side column/index, return the existing resource id on conflict (200/409) instead of a generic validation failure, and use deterministic/pre-checked storage paths or upload idempotency. That converts recovery from reconciliation to a safe retry. It requires schema and/or Edge Function changes, which are not allowed in this stage.

### 2.4 Identifying and recovering orphaned Storage files

**Definition:** an object in the private `documents` or `covers` bucket that is not referenced by any `resources.file_path` or `resources.cover_image_path`, plus the inverse problem (DB-referenced object missing). Orphan sources include failed/upload-timeout creates, the ignored storage-delete error above, and update replacements that do not clean old objects.

**Detection (server-side only):** the buckets are private (`202611040001_initial_schema.sql:531-555`), and the app has no storage-listing/service-role access. A server-side audit is required:
1. List all objects in `documents` and `covers` (service role, server-side only).
2. Load all `resources.file_path` and `cover_image_path` values (including drafts/non-published rows; do not treat non-published as unreferenced).
3. Classify: orphan object, referenced-but-missing object, recent object, and optionally size/timestamp metadata if available.
4. Produce a dry-run report with counts, paths, sizes, and age/reason; no deletions.

**Safe recovery:**
1. Dry-run and human review first.
2. Apply a grace period (e.g., 24–72 hours) and exclude objects matching recent/in-flight upload markers or prefixes; without an upload-operation marker/table, the grace period is the only safe heuristic.
3. Delete only objects with zero DB references and outside the grace/in-flight window, using service-role storage removal server-side.
4. Re-run the audit and verify counts; log an audit record (who/when/what/count) and keep a recovery window/backup where possible.
5. Handle `covers` separately and report missing referenced objects as broken links for repair.
6. Do not delete objects referenced by any row, including drafts, and do not delete during an active upload.

No existing endpoint performs this inventory. `admin-resource-list` returns resource metadata (including paths) but is not a storage listing and cannot enumerate bucket objects. A new admin-only Edge Function or controlled server-side tool would be required; the service key must remain server-side and never be exposed to the app. Execution/deployment requires separate authorization. Existing `admin-resource` cleanup improvements (checking/retrying storage removal, cleaning replaced old objects) also require Edge Function changes and are gated.

### 2.5 Do existing backend contracts need changes for safe retries?

**Yes for true idempotency; no for best-effort reconciliation using read-only list.**

Current contracts (source-verified):

| Endpoint | Input / auth | Success | Errors | Idempotent? | Retry implication |
|---|---|---|---|---|---|
| `admin-upload` | POST multipart `bucket`, `file`; admin JWT | `201 {ok,bucket,path}`; server-generated random path | `400 invalid_request`/`file_required`, `413 file_too_large`, `415 unsupported_type`, `500 upload_failed` | No | Retry after ambiguous success creates a new object/orphan; no client path or key accepted. |
| `admin-resource` `create` | POST JSON `{action:"create", ...}`; admin JWT | `201 {ok,id}` | `400 invalid_*` / `create_failed`, `500 server_error` | No | Unique `file_path` makes a same-path retry return generic `400 create_failed`; no client id/key or conflict code. |
| `admin-resource` `update` / `set_published` | POST JSON `{action, id, ...}`; admin JWT | `200 {ok,id}` | `400 id_required`/`invalid_*`/`update_failed`, `500 server_error` | Update by id is naturally repeatable, but file_path replacement has no old-object cleanup | Safe to retry state changes by id, but storage cleanup/orphans remain. |
| `admin-resource` `delete` | POST JSON `{action:"delete", id}`; admin JWT | `200 {ok,id}` | `404 not_found`, `400 delete_failed`, `500 server_error` | Delete by id is repeatable (second call may 404) | Storage removal is best-effort and errors are ignored. |
| `admin-resource-list` `list` | POST JSON `{action:"list", ...}`; admin JWT | `200 {ok,items,page,pageSize,total}`; items include `file_path`/`cover_image_path` | `400 invalid_*`, `500 read_failed`/`server_error` | Read-only, safe to retry | No direct file_path/client-id filter; title-only search; max 100/page, 1,000,000 offset; no `uploaded_by`. Useful for reconciliation, not atomic. |

All functions use `requireAdminAuth` (server-side JWT check + admin profile/role), `verify_jwt=false` with in-function verification, and safe `{error: code}` bodies (`_shared/util.ts:22-24`). CORS/origin behavior is unchanged.

**Contract changes needed for safe retries:**
- Accept a client idempotency key/draft id in `admin-resource` create (and preferably `admin-upload`).
- Add a unique server-side column/index and conflict handling that returns the existing resource id (200/409) rather than `400 create_failed`.
- Make uploads idempotent: accept a client key/deterministic path, or check/reuse an existing object, and return the existing path on retry.
- Add a direct reconcile lookup by client id/file_path (or a dedicated reconcile action) and return `uploaded_by`/enough metadata for unambiguous matching.
- Distinguish transient/ambiguous 5xx/network from definite 4xx validation failures; include stable machine-readable codes (already partly present) and avoid generic `create_failed` for conflicts.
- Fix storage cleanup error handling/retries and old-object cleanup on replacement.
- These require Edge Function and likely schema changes, which are prohibited in this stage; they are gated for a separate authorized phase.

---

## 3) Phase 3A–3E staged implementation plan

All phases are proposals. None are implemented. No upload, deploy, schema/RLS/Edge Function change, or account change has been made. Phases 3A–3C can be built and tested with local/mock dependencies without live uploads; 3D/3E require separate authorization for any server-side/tool/deployment work.

### Phase 3A — Local sync state machine and idempotency identity (offline)
- **Goal:** make draft-to-server intent explicit and recoverable before any network call.
- **Changes:** extend the draft model/local schema (e.g., v3) with `serverResourceId`, `syncState` (`pendingUpload`, `uploading`, `reconciling`, `synced`, `failed`, `needsReview`), `idempotencyKey` (can default to the existing draft UUID), `attemptCount`, `lastAttemptAt`, `remoteFilePath`, and last safe error code. Persist state before the first network call and after every transition. Add single-flight per draft and a bounded retry policy with backoff/jitter and manual retry.
- **Duplicate prevention:** use the stable client UUID as the idempotency identity; retain the existing duplicate confirmation; never create a second local draft for the same logical upload.
- **Tests:** state transitions, persistence/restart, stale async results, ambiguous timeout → `reconciling`, no false `synced`, migration preserves existing rows, local schema rollback/backup.
- **Gate:** local schema/migration change requires approval. No backend/network changes.

### Phase 3B — Upload transport and false-success prevention (mock/injected; no live uploads)
- **Goal:** call `admin-upload` safely and never report success without a valid `201 {bucket,path}`.
- **Changes:** injectible `http.Client` upload service; multipart request; timeout; parse success/body; map 400/413/415/500 and malformed responses; reuse the Stage A safe diagnostic-code pattern; log only safe codes/status in debug; never log tokens/bodies; treat network/timeout/5xx as ambiguous, not definite failure; do not auto-retry ambiguous uploads because `admin-upload` is not idempotent.
- **Tests:** success, each error code, malformed/empty bodies, timeout, secret non-leakage, no retry on ambiguity (or explicit reconciliation handoff), single-flight.
- **Gate:** no live uploads in this phase. Enabling real uploads requires 3C/3E authorization and the admin-auth 500 resolved.

### Phase 3C — Resource create/publish and ambiguous-response reconciliation (existing contracts; mock/injected)
- **Goal:** create/update/publish and resolve lost responses without duplicates or false success.
- **Changes:** injectible `admin-resource` client; single attempt per logical operation; adopt id on 201/200; on ambiguity call read-only `admin-resource-list` and reconcile by `file_path` + stable metadata with a bounded window/pagination; adopt exactly one match; treat `400 create_failed` as “possibly exists” and re-list; retry only after reconciliation confirms absence or an explicit user decision; persist server id/terminal state only on confirmation; expose `needsReview` for unresolved ambiguity.
- **Tests:** create success, upload-success/create-timeout-then-found, create-timeout-then-not-found-then-create, `create_failed`-then-found, duplicate prevention, stale responses, 401/403/500, malformed list responses, no false success, manual-review state.
- **Residual risk:** list lacks file_path/client-id filters and `uploaded_by`; large/edited datasets can complicate matching. Full idempotency requires the gated backend/schema changes.
- **Gate:** no live uploads/creates in this phase; any production/staging execution requires 3E authorization.

### Phase 3D — Orphan Storage detection and recovery tooling (dry-run first)
- **Goal:** detect orphaned/missing objects safely and recover only with approval.
- **Changes:** design and implement a server-side-only audit classifier (new admin-only Edge Function or controlled server-side tool; service key never in the app) that lists `documents`/`covers`, compares against all DB references (including drafts), and classifies orphan/missing/recent. Provide dry-run report, grace-period/in-flight exclusion, explicit approval, deletion of only unreferenced objects outside the window, re-audit/verification, and audit logging. Add tests with fixture data; destructive path disabled by default.
- **Gate:** new tool/Edge Function, deployment, and any secret handling require separate authorization. No deletion without explicit approval. Existing `admin-resource` cleanup improvements also require Edge Function changes.

### Phase 3E — Staging end-to-end validation and rollout (real uploads; explicit authorization)
- **Preconditions:** admin-session 500 root cause resolved and verified (otherwise admin verification blocks uploads); any approved schema/Edge Function changes deployed; test account/data and cleanup plan approved; rollback/feature-flag plan approved.
- **Changes:** enable the sync runner/UI path behind a flag; run the E2E matrix against staging; verify statuses, ids, storage references, duplicate counts, orphan counts, retry behavior, and safe logs; document runbooks and rollback.
- **Test matrix:** happy path; upload success/create success; create timeout then reconcile; upload timeout/orphan; duplicate create; offline/retry; 401/403/500; malformed responses; replacement/cleanup; orphan dry-run and approved cleanup; multi-device/restart; secrets absent from logs.
- **Success criteria:** no duplicate resources for one logical draft; no orphaned new objects outside the approved grace/cleanup window; correct terminal states; no secrets in logs; rollback leaves local drafts intact.
- **Gate:** explicit deployment/execution authorization; no deployment in this stage.

---

## 4) Required approvals / blockers before implementation

1. Stage A review and approval to keep the diagnostic change (local only; no deploy).
2. Explicit approval for any local schema/migration change in 3A.
3. Explicit authorization for any backend/schema change needed for true idempotency (currently prohibited).
4. Explicit authorization and a safe test-data/cleanup plan for any staging upload/E2E work (3E).
5. Authorized read-only SQL confirmation of the live `resources.file_path` unique constraint before relying on it.
6. Resolution/verification of the admin-session HTTP 500 root cause before real admin uploads can succeed.
7. Separate authorization for any orphan-deletion execution and for any new storage-audit Edge Function/tool deployment.

## 5) Evidence/backup
- Backup of pre-Stage-A files: `.backup/stageA_20261225T1400Z/`.
- Formatting backup (before `dart format` on the two Stage A source files): `.backup/stageA_20261225T1435Z/`.
- Final verification after formatting: `flutter test` **48 passed, 0 failed**; `flutter analyze` **1 pre-existing `anonKey` deprecation info** at line 69; `git diff --check` clean for the two Stage A files.
- No deploy/upload/remote schema/RLS/Edge Function/account changes were made.

**STOP — awaiting review before Phase 3 implementation.**