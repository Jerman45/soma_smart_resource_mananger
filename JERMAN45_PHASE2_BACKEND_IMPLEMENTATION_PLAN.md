# JERMAN45 PHASE 2 — BACKEND IMPLEMENTATION PLAN (Read-Only Planning)

**Date:** 2026-12-27  
**Mode:** STRICT READ-ONLY PLANNING. No code modified. No SQL executed. No migrations applied. No Edge Functions deployed. No Supabase configuration changed. No administrator accounts created. No data transferred. No Storage modified. No secrets exposed.

**Target project:** Jerman45 (`wpyyuvpykiwqxvzxkpvb`), ACTIVE_HEALTHY, eu-west-1  
**Current staging project:** SOMA SMART STAGING (`xjouxhpmojxpdjbqmstj`)  
**Website repo:** `D:\jprojects\soma-smart\soma-smart`  
**Flutter repo:** `D:\jprojects\soma_smart_resource_mananger`  
**Baseline documents:** `JERMAN45_BACKEND_READINESS_PLAN.md`, `JERMAN45_PHASE1_DATABASE_RECONCILIATION_PLAN.md`, `JERMAN45_PHASE1_FINAL_REVIEW.md`, `JERMAN45_PHASE1_EXECUTION_REPORT.md`

---

## Executive summary

This plan prepares the migration of SOMA SMART's backend from staging (`xjouxhpmojxpdjbqmstj`) to Jerman45 (`wpyyuvpykiwqxvzxkpvb`) for two applications: the public educational website and the Flutter Resource Manager.

**Current verified state of Jerman45 (read-only, re-confirmed):**
- 8 public tables present; RLS enabled on all 8
- profiles=0, resources=0, categories=11, subjects=23 (Phase 1 added `literature in English`), downloads/reports/contact_messages/public_submission_attempts=0
- Storage buckets `covers` (private) and `documents` (private) present
- **Zero Edge Functions deployed** (confirmed via `functions list`)
- **No admin profile exists** (profiles=0)
- Migration history unconfirmed
- Core schema, functions, triggers, indexes, storage object policies match migration 1 (verified in Phase 1)

**Architecture decision:** Native Supabase Auth + JWT Bearer + server-side `auth.getUser(token)` verification + `profiles.role='admin'` authorization. Legacy shared-code authentication (Migration 4, `ADMIN_ACCESS_CODE`, `_shared/session.ts`, `_shared/ratelimit.ts`) is EXCLUDED.

**Readiness verdict:** NOT READY for public traffic. Multiple controlled phases required: auth provisioning, Edge Function deployment, client config cutover, testing, and rollback preparation.

---

## 1) Verified current architecture

### 1.1 Database layer (Jerman45, verified read-only)

| Component | Verified state |
|---|---|
| Project ref / status | `wpyyuvpykiwqxvzxkpvb`, ACTIVE_HEALTHY |
| Public tables | 8: profiles, categories, subjects, resources, downloads, reports, contact_messages, public_submission_attempts |
| `profiles.role` | `text`, NOT NULL, default `'student'`, CHECK allows `student`/`admin` |
| Record counts | profiles=0, resources=0, categories=11, subjects=23, downloads=0, reports=0, contact_messages=0, public_submission_attempts=0 |
| Admin profile | none (profiles empty) |
| Storage buckets | `covers` private (5 MB, image/jpeg/png/webp); `documents` private (50 MB, pdf/docx/pptx) |
| RLS | enabled on all 8 public tables |
| Resource integrity | FKs: resources.category_id→categories, resources.subject_id→subjects, resources.uploaded_by→profiles, resources.modified_by→profiles; UNIQUE(file_path); domain checks |
| Triggers | All 4 present: profiles_set_updated_at, resources_set_updated_at, resources_validate_subject, on_auth_user_created→handle_new_user() |
| Public functions | 16 present matching migration 1 |
| Storage object policies | All 8 present (published-read + admin manage for both buckets) |
| Edge Functions deployed | **None** (confirmed empty) |
| Migration history | Unconfirmed |

### 1.2 Website architecture (`D:\jprojects\soma-smart\soma-smart`)

**Supabase configuration (confirmed in source):**
- `src/lib/supabase.ts`: Creates `@supabase/supabase-js` client using `VITE_SUPABASE_URL`/`VITE_SUPABASE_ANON_KEY` in normal mode, `VITE_STAGING_SUPABASE_URL`/`VITE_STAGING_SUPABASE_ANON_KEY` in staging mode. Uses anon/public key only. PKCE flow, persistSession, autoRefreshToken.
- `.env.local`: `VITE_SUPABASE_URL=https://xjouxhpmojxpdjbqmstj.supabase.co`, anon key present, `VITE_CONTACT_EMAIL=edwardjonathan16151@gmail.com`
- `.env.staging.local`: Same staging ref, anon key present
- No service-role key anywhere in website source (confirmed by grep)
- No Jerman45 reference anywhere in website source

**Website features using Supabase (confirmed in `src/lib/library.ts`):**
- `getCategories()` — SELECT from `categories`
- `getSubjects()` — SELECT from `subjects`
- `getResources()` — SELECT from `resources` with joins, RPC `search_resource_ids()` for search
- `getResource()` — SELECT single published resource
- `getSignedFileUrl()` — storage `documents` bucket signed URL (3600s)
- `getSignedCoverUrl()` — storage `covers` bucket signed URL (3600s)
- `recordDownload()` — RPC `record_download()`
- `downloadResourceFile()` — signed URL fetch + `record_download()`
- `createReport()` — RPC `submit_resource_report()`
- `submitContactMessage()` — RPC `submit_contact_message()`

**No Edge Function invocations in website source** (confirmed by code search). The public website uses the Supabase anon client directly for all operations. No admin routes in the website.

**Website routes:** `/`, `/library`, `/resources/:id`, `/about`, `/contact`, `/privacy`, `/terms`

### 1.3 Flutter architecture (`D:\jprojects\soma_smart_resource_mananger`)

**Supabase configuration (confirmed in `lib/core/config/supabase_config.dart`):**
- Defaults: `SUPABASE_URL=https://xjouxhpmojxpdjbqmstj.supabase.co`, publishable anon key, `SUPABASE_PROJECT_REF=xjouxhpmojxpdjbqmstj`
- Overridable via `--dart-define`: `SUPABASE_URL`, `SUPABASE_ANON_KEY`, `SUPABASE_PROJECT_REF`, `SUPABASE_AUTH_CALLBACK_URL`
- `authCallbackUrl`: `com.example.somasmartresourcemanager://login-callback`
- `adminSessionFunctionUrl`: `$url/functions/v1/admin-session`
- `adminLogoutFunctionUrl`: `$url/functions/v1/admin-logout`
- Public config only; explicit comment: "Never put service-role keys here"

**Authentication flow (confirmed in `lib/data/services/supabase_auth_service.dart` and `lib/application/auth_controller.dart`):**
1. `signInWithPassword(email, password)` → Supabase Auth
2. `verifyAdministrator(accessToken)` → GET `$url/functions/v1/admin-session` with `Authorization: Bearer <token>`
3. `admin-session` returns 200 with `{ok, user_id, email, admin_profile_id}` or 401/403
4. On 401: refresh session, retry verification once
5. On 403: `authorizationDenied` state
6. On 5xx/network: `verificationUnavailable` state (session preserved)
7. `signOut()` → `signOutRemoteBestEffort(token)` (POST `$url/functions/v1/admin-logout`) + `signOutLocal()`
8. Password recovery via `resetPasswordForEmail()` with redirect to `authCallbackUrl`
9. Deep-link handler for `com.example.somasmartresourcemanager://login-callback`

**Flutter routes:** `/login`, `/reset-password`, `/dashboard`, `/library`, `/add-resource`, `/categories`, `/offline-drafts`, `/upload-queue`, `/sync-manager`, `/settings`

**Flutter features (confirmed in source):**
- Supabase Auth sign-in/sign-out/password reset
- `admin-session` verification (GET) and `admin-logout` (POST) — the ONLY Edge Functions called by Flutter
- Local SQLite database for drafts (`AppDatabase`, `LocalDraftRepository`)
- Local file storage for resource drafts (`LocalFileStorageService`)
- `SampleResourceRepository` — currently returns sample (hardcoded) resources, NOT Supabase
- Offline draft creation/editing (`AddResourceScreen`)
- Upload queue and sync manager screens (UI only; no Supabase sync implemented yet)
- Settings screen shows "Staging project: xjouxhpmojxpdjbqmstj" and "Resource sync: Not connected"

**No service-role key in Flutter** (confirmed by grep; only comment "Public client config only. Never put service-role keys here.")

### 1.4 Edge Functions (local source, 11 functions + `_shared`)

| Function | Methods | Purpose | Dependencies |
|---|---|---|---|
| `admin-session` | GET, POST, OPTIONS | Verify Supabase Auth JWT + admin role; return admin identity | `_shared/auth.ts` |
| `admin-logout` | POST | Verify admin JWT; attempt server-side global sign-out | `_shared/db.ts`, `_shared/cors.ts` |
| `admin-login` | POST | Returns 410 (legacy login disabled; use Supabase Auth) | `_shared/cors.ts` |
| `admin-dashboard` | GET, OPTIONS | Read-only aggregated stats (resources, downloads) | `_shared/auth.ts` |
| `admin-messages` | POST | List contact messages; update status | `_shared/auth.ts` |
| `admin-profiles` | POST | List profiles; update own display name | `_shared/auth.ts` |
| `admin-reports` | POST | List reports; update status | `_shared/auth.ts` |
| `admin-resource` | POST | Create/update/publish/delete resources | `_shared/auth.ts` |
| `admin-resource-list` | POST | Paginated resource list with filters | `_shared/auth.ts` |
| `admin-taxonomy` | POST | Create/update/delete categories and subjects | `_shared/auth.ts` |
| `admin-upload` | POST | Upload file to Storage (proxied via service-role) | `_shared/auth.ts` |

**Shared dependencies:**
- `_shared/auth.ts`: `requireAdminAuth()` — origin gate, Bearer token extraction, `makeServiceClient()`, `auth.getUser(token)`, `profiles.role='admin'` check. Returns 401/403/500 as appropriate.
- `_shared/cors.ts`: Origin allowlist, CORS headers, OPTIONS handling
- `_shared/db.ts`: `makeServiceClient()` — service-role Supabase client from `SUPABASE_URL`/`SUPABASE_SERVICE_ROLE_KEY` env. **Risk:** imports `@supabase/supabase-js@2` (unpinned major); must reconcile version pinning before deploy.
- `_shared/util.ts`: JSON/error response helpers
- `_shared/session.ts`: **LEGACY** — custom cookie session validator (obsolete for JWT model)
- `_shared/ratelimit.ts`: **LEGACY** — login rate-limit RPC caller (migration 4 RPCs)

All 10 protected functions use `requireAdminAuth()`. `admin-login` returns 410 explicitly. No function uses platform-level JWT verification (`verify_jwt`); all do in-function JWT verification.

### 1.5 Legacy shared-code authentication (EXCLUDED)

| Component | Status | Decision |
|---|---|---|
| `202612160001_admin_access_foundation.sql` | Local migration file | **EXCLUDED** — must not be applied |
| `admin_sessions`, `admin_login_attempts`, `admin_login_lockouts`, `admin_access_config` tables | Absent on Jerman45 | **EXCLUDED** |
| `admin_login_attempt()`, `admin_login_reset()` RPCs | Absent on Jerman45 | **EXCLUDED** |
| `ADMIN_ACCESS_CODE` / `ADMIN_PROFILE_ID` | Not in client code | **EXCLUDED** |
| `_shared/session.ts` | Local shared file | **EXCLUDED** — obsolete custom cookie session |
| `_shared/ratelimit.ts` | Local shared file | **EXCLUDED** — migration 4 RPC caller |
| `admin-login` Edge Function | Returns 410 `legacy_login_disabled_use_supabase_auth` | **KEEP** — explicit disable prevents legacy use |

---

## 2) Backend architecture design

### 2.1 Security principles (non-negotiable)

| Principle | Implementation |
|---|---|
| Native Supabase Auth | Flutter uses `signInWithPassword`; website uses Supabase client PKCE |
| JWT Bearer authentication | All admin Edge Functions require `Authorization: Bearer <token>` |
| Server-side verification | `requireAdminAuth()` calls `adminClient.auth.getUser(token)` on every request |
| Authorization via `profiles.role` | `requireAdminAuth()` checks `profiles.role = 'admin'` server-side |
| Service-role server-side only | `makeServiceClient()` uses `SUPABASE_SERVICE_ROLE_KEY`; never in Flutter/website |
| No shared access code | `admin-login` returns 410; Migration 4 excluded |
| No client-side admin grant | Flutter never trusts local role; verification via `admin-session` |
| No authentication bypass | All protected paths gate on `requireAdminAuth()` |

### 2.2 JWT verification: platform vs in-function

**Decision: In-function authorization guard (`requireAdminAuth`), NOT platform JWT verification.**

| Consideration | Platform (`verify_jwt=true`) | In-function (`requireAdminAuth`) |
|---|---|---|
| JWT verification | Gateway verifies before function runs | Function verifies via `auth.getUser(token)` |
| Profile role check | Not possible at gateway level | Done in `requireAdminAuth()` via DB query |
| Origin/CORS control | Limited | Full control via `_shared/cors.ts` |
| Error responses | Generic 401 | Specific codes (401 expired/invalid, 403 forbidden) |
| Current deployed state | `--no-verify-jwt` on staging | Matches current design |
| Migration complexity | Requires gateway config change | No change needed; code already works |

**Reasoning:** The in-function guard is required because role authorization (`profiles.role='admin'`) cannot be done at the gateway level. Using both would be redundant. The current `--no-verify-jwt` deployment with in-function `getUser()` verification is the correct, minimal approach. Platform JWT verification can be evaluated later as a defense-in-depth measure but is not required.

### 2.3 Authentication flow (Flutter)

1. User enters email/password on `LoginScreen`
2. `AuthController.signIn()` → `SupabaseAuthService.signInWithPassword()` → Supabase Auth
3. On success, `_verifySession()` → `verifyAdministrator()` → GET `admin-session` with Bearer token
4. `admin-session` verifies JWT + admin role → 200 with admin identity or 401/403
5. On 401: refresh session once, retry verification
6. On 403: `authorizationDenied` state; user must sign out
7. On 5xx/network: `verificationUnavailable`; session preserved, retry available
8. Router blocks unauthenticated/restoring/verifying/denied/unavailable states from protected routes
9. `signOut()` → `admin-logout` (best-effort) + local sign-out

### 2.4 Profile provisioning

- `handle_new_user()` function + `on_auth_user_created` trigger on `auth.users` (both present on Jerman45, verified in Phase 1)
- New Auth users automatically get a `profiles` row with `role='student'`
- Client metadata (`raw_user_meta_data.full_name`) only affects `full_name`, never role
- Role escalation to `admin` is a separate, controlled, out-of-band operation (not via any Edge Function)

---

## 3) Function implementation plan

### 3.1 Function inventory (all 11 local functions)

#### admin-session
| Item | Detail |
|---|---|
| Purpose | Verify Supabase Auth JWT and confirm administrator role; return admin identity for Flutter session restoration |
| Methods | GET, POST, OPTIONS |
| Request | `Authorization: Bearer <supabase_access_token>` |
| Response (200) | `{ok: true, user_id, email, admin_profile_id, role: "admin"}` |
| Response (401) | `{error: "missing_authorization", "session_expired", or "invalid_token"}` |
| Response (403) | `{error: "admin_profile_not_found" or "forbidden"}` |
| Auth required | Yes (Bearer JWT) |
| Authz required | Yes (`profiles.role='admin'`) |
| DB operations | SELECT `profiles(id, role)` by `auth.uid()` |
| Storage operations | None |
| Flutter contract | Called by `verifyAdministrator()`; expects `user_id`, `email`, `admin_profile_id` fields |
| Security risks | None beyond standard JWT validation; no secrets in response |
| Tests | Deno tests for auth guard (33 passed in Phase 2D.5) |

#### admin-logout
| Item | Detail |
|---|---|
| Purpose | Server-side attempt to revoke the presented Supabase Auth JWT globally |
| Methods | POST, OPTIONS |
| Request | `Authorization: Bearer <supabase_access_token>`, body `{}` |
| Response (200) | `{ok: true, revoked: true/false, reason}` |
| Auth required | Yes (Bearer JWT) |
| Authz required | Yes (`profiles.role='admin'`) |
| DB operations | SELECT `profiles(id, role)` by `auth.uid()` |
| Storage operations | None |
| Calls `auth.admin.signOut(token, "global")` via service-role client |
| Flutter contract | Called by `signOutRemoteBestEffort()`; Flutter ignores result and always signs out locally |
| Security risks | Revocation not runtime-proven (known issue); Flutter treats as best-effort |
| Tests | None specific |

#### admin-login
| Item | Detail |
|---|---|
| Purpose | Explicitly disable legacy code-based login; force Supabase Auth migration |
| Methods | POST, OPTIONS |
| Response (410) | `{error: "legacy_login_disabled_use_supabase_auth"}` |
| Auth required | No |
| Authz required | No |
| DB operations | None |
| Storage operations | None |
| Flutter contract | Not called by Flutter (Flutter uses Supabase Auth directly) |
| Security risks | None; prevents accidental legacy auth use |
| Tests | None specific |

#### admin-dashboard
| Item | Detail |
|---|---|
| Purpose | Read-only aggregated admin statistics |
| Methods | GET, OPTIONS |
| Auth required | Yes |
| Authz required | Yes (admin) |
| DB operations | SELECT count from `resources`, SELECT count from `downloads` |
| Storage operations | None |
| Flutter contract | Not currently called by Flutter |
| Security risks | None (read-only, admin-gated) |
| Tests | None specific |

#### admin-messages
| Item | Detail |
|---|---|
| Purpose | List contact messages; update message status |
| Methods | POST, OPTIONS |
| Request body | `{action: "list"}` or `{action: "set_status", id, status}` |
| Auth required | Yes |
| Authz required | Yes (admin) |
| DB operations | SELECT/UPDATE `contact_messages` |
| Storage operations | None |
| Flutter contract | Not currently called by Flutter |
| Security risks | None (admin-gated) |
| Tests | None specific |

#### admin-profiles
| Item | Detail |
|---|---|
| Purpose | List profiles; update authenticated admin's own display name |
| Methods | POST, OPTIONS |
| Request body | `{action: "list"}` or `{action: "set_own_name", full_name}` |
| Auth required | Yes |
| Authz required | Yes (admin) |
| DB operations | SELECT/UPDATE `profiles` (server-derived `adminProfileId`, never client-supplied) |
| Storage operations | None |
| Flutter contract | Not currently called by Flutter |
| Security risks | Role changes intentionally NOT exposed (avoid self/escalation) |
| Tests | None specific |

#### admin-reports
| Item | Detail |
|---|---|
| Purpose | List resource reports; update report status |
| Methods | POST, OPTIONS |
| Request body | `{action: "list"}` or `{action: "set_status", id, status}` |
| Auth required | Yes |
| Authz required | Yes (admin) |
| DB operations | SELECT/UPDATE `reports` |
| Storage operations | None |
| Flutter contract | Not currently called by Flutter |
| Security risks | None (admin-gated) |
| Tests | None specific |

#### admin-resource
| Item | Detail |
|---|---|
| Purpose | Create/update/publish/delete resources (server attributes `uploaded_by`/`modified_by`) |
| Methods | POST, OPTIONS |
| Request body | `{action: "create"\|"update"\|"set_published"\|"delete", ...}` |
| Auth required | Yes |
| Authz required | Yes (admin) |
| DB operations | INSERT/UPDATE/DELETE `resources`; validates category/subject FKs |
| Storage operations | DELETE from `documents`/`covers` on resource delete (best-effort) |
| Flutter contract | Not currently called by Flutter (Flutter uses local drafts only) |
| Security risks | File path uniqueness enforced; file size/mime validation; academic/class level consistency |
| Tests | None specific |

#### admin-resource-list
| Item | Detail |
|---|---|
| Purpose | Paginated administrator resource listing with filters |
| Methods | POST, OPTIONS |
| Request body | `{action: "list", page, pageSize, q, category, subject, level, classLevel, status, sort, year}` |
| Auth required | Yes |
| Authz required | Yes (admin) |
| DB operations | SELECT from `resources` with joins to `categories`/`subjects`, count |
| Storage operations | None |
| Flutter contract | Not currently called by Flutter |
| Security risks | Input validation on all filters; pagination bounds; UUID validation |
| Tests | None specific |

#### admin-taxonomy
| Item | Detail |
|---|---|
| Purpose | Create/update/delete categories and subjects |
| Methods | POST, OPTIONS |
| Request body | `{action: "create_category"\|"update_category"\|"delete_category"\|"create_subject"\|...}` |
| Auth required | Yes |
| Authz required | Yes (admin) |
| DB operations | INSERT/UPDATE/DELETE `categories`, `subjects` |
| Storage operations | None |
| Flutter contract | Not currently called by Flutter |
| Security risks | Name uniqueness; academic level validation; length checks |
| Tests | None specific |

#### admin-upload
| Item | Detail |
|---|---|
| Purpose | Upload document/cover file to private Storage buckets (proxied via service-role) |
| Methods | POST, OPTIONS |
| Request | multipart/form-data: `bucket`, `file` |
| Auth required | Yes |
| Authz required | Yes (admin) |
| DB operations | None |
| Storage operations | INSERT into `documents` or `covers` bucket via service-role client |
| Validation | Max 50 MB docs / 5 MB covers; allowed MIME types; path: `<uuid>/<uuid>.<ext>` |
| Flutter contract | Not currently called by Flutter (Flutter uses local drafts only) |
| Security risks | Service-role key used server-side only; file validation before upload; no client-side bypass |
| Tests | None specific |

### 3.2 Flutter workflows

#### Upload/download/offline draft/synchronization workflows

| Workflow | Current state | Backend dependency |
|---|---|---|
| Draft creation (offline) | Local SQLite + file storage; no Supabase | None (Phase 2D.3 not implemented) |
| Draft marked ready for upload | Local only; no Supabase upload | None yet |
| Upload queue | UI screen only; no Supabase sync | `admin-upload` Edge Function (future) |
| Sync manager | UI screen only; no Supabase sync | `admin-resource`, `admin-taxonomy` (future) |
| Resource download (Flutter) | Not implemented (website handles downloads) | None |
| Library browsing (Flutter) | Sample resources (hardcoded) | `getCategories`/`getSubjects`/`getResources` via Supabase (future) |

**Note:** The Flutter app currently uses `SampleResourceRepository` (hardcoded sample data) for `resourceRepositoryProvider`. The Supabase-backed library browsing is NOT yet implemented. This plan focuses on the auth backend and Edge Function infrastructure; Flutter Supabase data synchronization is a future phase.

---

## 4) Migration sequence (Phase 2D staged approach)

### Phase 2D.1 — Jerman45 database readiness (COMPLETE)
- Phase 1 database reconciliation executed: `literature in English` subject added (subjects now 23)
- All triggers, indexes, functions, storage buckets/policies verified present
- **Remaining:** Migration history still unconfirmed; no admin profile exists

### Phase 2D.2 — Auth and administrator provisioning (authorized)
1. Verify Jerman45 Auth provider settings (email/password enabled, email confirmations)
2. Verify/create Admin Auth user via Supabase dashboard (controlled process, no secrets in code)
3. Ensure `public.profiles` row exists for the admin Auth user ID (`on_auth_user_created` trigger should auto-create; verify)
4. Promote admin profile to `role='admin'` via controlled SQL (authorized, audited, minimal)
5. Verify: admin sign-in → `admin-session` 200 → protected endpoint 200; non-admin → 403

### Phase 2D.3 — Edge Function implementation (local)
1. Reconcile `_shared/db.ts` supabase-js version pinning (currently `@supabase/supabase-js@2`, unpinned)
2. Review all 11 function source files for correctness against migration 1 schema
3. Run Deno tests (target: 33/0 pass as in Phase 2D.5)
4. Verify function contracts match Flutter expectations (admin-session response fields)

### Phase 2D.4 — Staging validation (authorized, on `xjouxhpmojxpdjbqmstj`)
1. Deploy all 11 functions to staging for validation (staging already has them; re-deploy to confirm current source)
2. Run smoke tests: admin-session 401/403/200, admin-logout, admin-login 410
3. Validate Flutter auth flow against staging
4. Do NOT cut over Flutter/website config yet

### Phase 2D.5 — Jerman45 deployment preparation (authorized)
1. Confirm Jerman45 function secrets exist: `SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY`, `ALLOWED_ORIGIN` (do not print values)
2. Deploy all 11 functions to `wpyyuvpykiwqxvzxkpvb` using explicit `--project-ref wpyyuvpykiwqxvzxkpvb`
3. Verify function list shows all 11 active
4. Verify `storage.objects` policies exist for `documents`/`covers` on Jerman45

### Phase 2D.6 — Website connection (authorized, controlled)
1. Update `.env.local` / `.env.staging.local` to Jerman45 URL and anon key (public values only)
2. Decide mode strategy: avoid ambiguous "normal mode points to staging"
3. Verify Supabase Auth redirect URLs/site URL in Jerman45 dashboard match website routes
4. Redeploy website if needed
5. Keep staging config as rollback

### Phase 2D.7 — Flutter connection (authorized, controlled)
1. Build Flutter with `--dart-define=SUPABASE_URL=...,SUPABASE_ANON_KEY=...,SUPABASE_PROJECT_REF=wpyyuvpykiwqxvzxkpvb,SUPABASE_AUTH_CALLBACK_URL=...`
2. Register Jerman45 Auth redirect URL: `com.example.somasmartresourcemanager://login-callback`
3. Confirm deep-link registration matches callback URL on Windows/Android
4. Rebuild and test Flutter auth flow against Jerman45
5. Keep staging config as rollback (can rebuild with old dart-defines)

### Phase 2D.8 — End-to-end testing (authorized)
1. Admin sign-in on Flutter against Jerman45 → `admin-session` 200
2. Non-admin sign-in → 403, no admin access
3. Protected Edge Function smoke tests (admin-session, admin-logout, admin-login 410)
4. Public website: categories/subjects/resources browse via Jerman45 anon client
5. Storage: signed URL generation works for `documents`/`covers`
6. Logout: local session cleared; server revocation response recorded

### Phase 2D.9 — Production readiness assessment (authorized)
1. Confirm all smoke tests pass
2. Confirm rollback config (staging) is intact and tested
3. Monitor error rates after cutover
4. Sign off on Jerman45 as main backend

---

## 5) Website and Flutter connection plan

### Website changes (no code changes, config only)

| File | Current | Required for Jerman45 |
|---|---|---|
| `.env.local` | `VITE_SUPABASE_URL=https://xjouxhpmojxpdjbqmstj.supabase.co` | `VITE_SUPABASE_URL=https://wpyyuvpykiwqxvzxkpvb.supabase.co` |
| `.env.local` | `VITE_SUPABASE_ANON_KEY=<staging anon key>` | `VITE_SUPABASE_ANON_KEY=<jerman45 anon key>` |
| `.env.staging.local` | Staging ref | Keep as staging rollback OR update to Jerman45 |
| `src/lib/supabase.ts` | No change needed | No change (reads env vars) |

**No service-role key in website.** No admin function calls in website source. No code changes required.

### Flutter changes (config only via `--dart-define`)

| Config | Current default | Required for Jerman45 |
|---|---|---|
| `SUPABASE_URL` | `https://xjouxhpmojxpdjbqmstj.supabase.co` | `https://wpyyuvpykiwqxvzxkpvb.supabase.co` |
| `SUPABASE_ANON_KEY` | Staging publishable key | Jerman45 publishable key |
| `SUPABASE_PROJECT_REF` | `xjouxhpmojxpdjbqmstj` | `wpyyuvpykiwqxvzxkpvb` |
| `SUPABASE_AUTH_CALLBACK_URL` | `com.example.somasmartresourcemanager://login-callback` | Same (register in Jerman45 Auth redirect URLs) |

**No service-role key in Flutter.** No code changes required; config via `--dart-define` only.

---

## 6) Security review

| Requirement | Status | Evidence |
|---|---|---|
| No service-role keys in Flutter or website | VERIFIED | Grep found no `SERVICE_ROLE` in client code; explicit comments prohibit it |
| JWT verification mandatory on all admin functions | VERIFIED | `requireAdminAuth()` calls `auth.getUser(token)` on every request |
| Server-side admin authorization mandatory | VERIFIED | `requireAdminAuth()` checks `profiles.role='admin'` via DB |
| No shared access-code authentication | VERIFIED | `admin-login` returns 410; Migration 4 excluded; `_shared/session.ts`/`ratelimit.ts` not used |
| No authentication bypass | VERIFIED | All protected functions gate on `requireAdminAuth()` |
| No client-side administrator privilege | VERIFIED | Flutter never trusts local role; verification via `admin-session` |
| Service-role access server-side only | VERIFIED | `makeServiceClient()` reads `SUPABASE_SERVICE_ROLE_KEY` from function env only |
| Existing public RLS policies not weakened | VERIFIED | No policy changes in this plan; all policies remain as-is |
| Storage buckets remain private | VERIFIED | `covers` and `documents` both `public=false`; no change planned |

### Edge Function authorization model

All 10 protected functions use the same pattern:
1. `requireAllowedOrigin(req)` — CORS/origin gate
2. Bearer token extraction from `Authorization` header
3. `makeServiceClient()` — service-role client from function env
4. `adminClient.auth.getUser(token)` — server-side JWT verification
5. `adminClient.from("profiles").select("id, role").eq("id", user.id).maybeSingle()` — role check
6. Return 401/403/500 as appropriate; proceed only if admin

**admin-upload** additionally validates file size, MIME type, and bucket before server-side storage upload.

**admin-resource** server-derives `uploaded_by` and `modified_by` from the authenticated admin profile ID (never client-supplied).

---

## 7) Testing strategy

### 7.1 Pre-deploy (read-only)
- Confirm Jerman45 schema matches migration 1 (triggers, indexes, functions, policies)
- Confirm no Migration 4 objects on Jerman45
- Confirm storage buckets and object policies exist
- Confirm function secrets exist (do not print values)

### 7.2 Post-deploy functional tests (on Jerman45, authorized)

| Test | Expected result |
|---|---|
| `admin-login` POST | 410 `legacy_login_disabled_use_supabase_auth` |
| `admin-session` without bearer | 401 `missing_authorization` |
| `admin-session` invalid bearer | 401 `session_expired` or `invalid_token` |
| `admin-session` valid non-admin | 403 `forbidden` |
| `admin-session` valid admin | 200 `{ok: true, user_id, email, admin_profile_id, role: "admin"}` |
| Flutter admin sign-in → `admin-session` | 200, authenticated state |
| Flutter non-admin sign-in | 403, `authorizationDenied` state |
| Flutter logout | Local session cleared; server revocation recorded |
| Admin CRUD smoke (selected endpoints) | 200 for authorized, 403 for non-admin |
| Public website categories/subjects/resources browse | 200 via Jerman45 anon client |
| Storage signed URL generation | 200 for `documents`/`covers` |

### 7.3 Test environments
- **Staging (`xjouxhpmojxpdjbqmstj`):** Validate Edge Functions and Flutter auth flow before Jerman45 cutover
- **Jerman45 (`wpyyuvpykiwqxvzxkpvb`):** Final verification after deployment
- Staging preserved as development/fallback environment throughout

---

## 8) Rollback strategy

| Component | Rollback method |
|---|---|
| Website config | Revert `.env.local`/`.env.staging.local` to staging ref and keys; redeploy |
| Flutter config | Rebuild with `--dart-define` pointing to staging `xjouxhpmojxpdjbqmstj` |
| Edge Functions on Jerman45 | Remove/disable newly deployed functions (only under authorization); no prior functions existed |
| Database changes (Phase 1) | Forward-fix preferred; no rollback of the subject insert (additive, non-destructive) |
| Admin profile/promotion | Not performed in Phase 2; if done later, demote via controlled SQL |
| Staging project | Preserved untouched throughout; immediate fallback |

**Rollback principle:** Do not claim a rollback is safe if it could remove legitimate data or dependencies. Phase 2 changes are primarily config + function deployment; rollback is config reversion + function removal.

---

## 9) Outstanding risks and unresolved questions

### Risks
1. **Admin bootstrap:** Jerman45 has 0 profiles and no admin profile. Admin access impossible until secure provisioning (Phase 2D.2).
2. **Migration history unknown:** Cannot prove which migrations were applied; structural objects verified but history unconfirmed.
3. **Logout revocation not runtime-proven:** `admin-signOut` global revocation not tested with real tokens.
4. **Edge Function runtime:** `_shared/db.ts` imports `@supabase/supabase-js@2` (unpinned); version must be reconciled before deploy.
5. **Storage policy uncertainty:** Bucket existence confirmed; `storage.objects` policies not fully verified on Jerman45.
6. **Flutter data sync not implemented:** Flutter uses `SampleResourceRepository` (hardcoded); Supabase data sync is future work.
7. **Config ambiguity:** Website normal/staging envs historically both pointed to staging; cutover must be explicit.

### Unresolved questions
1. Is there an existing Supabase Auth user in Jerman45 that should become admin, or will a new one be created?
2. Should all 11 functions be deployed to Jerman45 initially, or only `admin-session` and `admin-logout` (currently used by Flutter)?
3. What is the authoritative migration history mechanism for Jerman45?
4. Should `admin-login` remain deployed as 410 stub on Jerman45?
5. Confirm `storage.objects` RLS policies exist on Jerman45 for both buckets.
6. Confirm website production hosting (Netlify/dashboard) env target before public cutover.

---

## 9) Exact implementation tasks in dependency order

| Order | Task | Authorization required | Read-only? |
|---|---|---|---|
| 1 | Verify Jerman45 Auth provider settings (email/password, confirmations) | Yes (dashboard read) | Read-only |
| 2 | Create/confirm admin Auth user in Jerman45 | Yes (controlled) | No (creates user) |
| 3 | Verify admin `profiles` row exists; promote to `role='admin'` | Yes (controlled SQL) | No (modifies DB) |
| 4 | Reconcile `_shared/db.ts` supabase-js version pinning | No (code review) | Read-only |
| 5 | Run Deno tests on Edge Function source (target 33/0) | No | Read-only |
| 6 | Confirm Jerman45 function secrets exist (`SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY`, `ALLOWED_ORIGIN`) | Yes (dashboard read) | Read-only |
| 7 | Verify `storage.objects` policies exist on Jerman45 | Yes (read-only query) | Read-only |
| 8 | Deploy all 11 Edge Functions to Jerman45 (`--project-ref wpyyuvpykiwqxvzxkpvb`) | Yes (deploy) | No (writes functions) |
| 9 | Verify all 11 functions active; test 401/403/200/410 | Yes (read-only invoke) | Read-only |
| 10 | Update website `.env.local` to Jerman45 URL + anon key | Yes (config change) | No (writes config) |
| 11 | Build Flutter with Jerman45 `--dart-define` values | Yes (build) | No (writes build) |
| 12 | Register Jerman45 Auth redirect URL (`com.example.somasmartresourcemanager://login-callback`) | Yes (dashboard) | No (writes config) |
| 13 | End-to-end smoke tests on Jerman45 | Yes (testing) | Read-only invoke |
| 14 | Production readiness assessment and sign-off | Yes (governance) | Read-only |

---

## Safest first implementation task

**The safest first implementation task is Task 1: Verify Jerman45 Auth provider settings (email/password enabled, email confirmation policy) via the Supabase dashboard (read-only).**

**Reasoning:**
- It is purely read-only — no database, code, or configuration changes.
- It validates the foundational prerequisite for all subsequent auth work: if email/password auth is not enabled or not properly configured, no further steps can proceed.
- It carries zero risk of data loss, service disruption, or security exposure.
- It confirms whether the administrator provisioning flow (Task 2) is even possible on Jerman45.
- All other tasks depend on Auth being functional first.

**STOP: Phase 2 planning report complete. All content is read-only planning. No code modified, no SQL executed, no functions deployed, no Supabase configuration changed. Awaiting review and authorization.**
