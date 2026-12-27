# JERMAN45 BACKEND READINESS AND MIGRATION PLAN (Read-Only)

**Date:** 2026-12-27  
**Mode:** STRICT READ-ONLY. No files modified (except this report), no migrations created/executed, no functions deployed, no Supabase project modified, no admin accounts created, no project refs changed, no data transferred, no Storage/RLS altered. No secrets/tokens displayed.

**Target (intended main SOMA SMART backend):** Jerman45 `wpyyuvpykiwqxvzxkpvb` (ACTIVE_HEALTHY, eu-west-1)  
**Current controlled staging backend:** SOMA SMART STAGING `xjouxhpmojxpdjbqmstj`  
**Website repo:** `D:\jprojects\soma-smart\soma-smart`  
**Flutter repo:** `D:\jprojects\soma_smart_resource_mananger`

**Evidence basis (confirmed):** JERMAN45_DATABASE_INSPECTION.md (this workspace), JERMAN45_SUPABASE_PROJECT_AUDIT.md, SUPABASE_PROJECT_IDENTITY_VERIFICATION.md, read-only code inspection of local migrations/functions/shared auth/Flutter/website config, Supabase CLI read-only project metadata.

---

## 1) Executive summary

- Jerman45 has the core 8 public tables, core constraints/FKs, RLS enabled, public policies, core public functions, and private `covers`/`documents` buckets. Record counts: profiles=0, resources=0, categories=11, subjects=22, downloads/reports/contact_messages/public_submission_attempts=0.
- **Critical gaps for making Jerman45 the main backend:** no admin profile exists; no admin Edge Functions deployed (prior audit); Migration 4 admin-access-foundation objects absent (and migration 4 is legacy shared-code auth design that must NOT be restored as-is); Migration 3 subject (`literature in English`, A-Level) missing; initial-schema triggers appear missing (including `on_auth_user_created` on `auth.users`) — profile provisioning/auth bootstrap risk.
- **Migration history is unconfirmed** (no `supabase_migrations.schema_migrations` visible). Do not assume migration 1 is fully applied just because tables exist.
- The current local backend has moved to **Supabase Auth JWT + server-side admin role verification** (`_shared/auth.ts` + `requireAdminAuth`). Legacy custom session/code-login components (`_shared/session.ts`, `_shared/ratelimit.ts`, migration 4 tables/RPCs, ADMIN_ACCESS_CODE flow) are obsolete/conflicting and must be excluded from Jerman45 rollout.
- Flutter currently uses Supabase Auth sign-in and only calls `admin-session` and `admin-logout` Edge Functions (confirmed by code search). Website public client uses Supabase public URL/anon key only; no admin Edge Function calls found in website src.
- **Readiness verdict:** NOT READY. A controlled, authorized implementation is required (schema/trigger reconciliation, admin auth provisioning, Edge Function deployment with JWT auth, config switch, verification, rollback).

---

## 2) Current verified Jerman45 architecture

### 2.1 Project/state (confirmed)
| Item | Verified state |
|---|---|
| Project ref / status | `wpyyuvpykiwqxvzxkpvb`, ACTIVE_HEALTHY |
| Public tables | 8: profiles, categories, subjects, resources, downloads, reports, contact_messages, public_submission_attempts |
| Profiles role column | exists (`text`, NOT NULL, default `student`, CHECK allows `student`/`admin`) |
| Admin profile | none (profiles count 0; admin exists = false) |
| Record counts | profiles 0, resources 0, categories 11, subjects 22, downloads 0, reports 0, contact_messages 0, public_submission_attempts 0 |
| Storage buckets | `covers` private (5MB, image/jpeg/png/webp), `documents` private (50MB, pdf/docx/pptx) |
| Resources integrity | FKs to categories/subjects/profiles + UNIQUE(file_path) + checks present |
| RLS | enabled on all 8 public tables; expected policy names present |
| Public functions | 16 functions present matching migration 1 set (including `is_admin`, `handle_new_user`, `record_download`, `submit_*`, admin stats/profile/role helpers) |
| Triggers | No public triggers found; no `on_auth_user_created` trigger found on `auth.users` (by trigger query) |
| Migration 4 objects | absent (`admin_sessions/login_attempts/lockouts/access_config` tables and `admin_login_attempt/reset` functions not present) |
| Migration history | unconfirmed (no visible `supabase_migrations.schema_migrations`) |
| Edge Functions | none deployed (previous read-only audit). Not re-checked by this inspection. |

### 2.2 Data observations (confirmed, non-sensitive)
- Categories (11): Assignments, Educational Documents, Mock Examinations, National Examinations, Other Learning Resources, Past Examination Papers, Revision Materials, Study Notes, Subject Guides, Textbooks, TIE Books.
- Subjects (22): A-Level (9) includes Additional Mathematics, Biology, Chemistry, Economics, English Language, Geography, History, Kiswahili, Physics; O-Level (13) includes Basic Mathematics, Biology, Bookkeeping, Chemistry, Civics, Commerce, Computer Studies, English, Geography, History, Kiswahili, Mathematics, Physics.
- Missing vs migration 3: `literature in English` (Advanced Level (A-Level)) not present.
- Extra vs migration 2 list: `Assignments` exists remotely (migration 2 also contains categories; migration 1 seeds also include Assignments - see comparison).

---

## 3) Migration-by-migration comparison

## 3.1 `202611040001_initial_schema.sql` (FOUNDATIONAL)

**Intent (confirmed by file):** creates core schema, indexes, functions, triggers, RLS/policies, storage buckets/policies, grants, and seed categories/subjects.

| Area | Migration 1 expects | Jerman45 verified | Status |
|---|---|---|---|
| Core 8 tables + columns | profiles/categories/subjects/resources/downloads/reports/contact_messages/public_submission_attempts | All present; inspected columns match expected core fields | MATCH (structural) |
| Constraints/FKs/checks | role check, category/subject uniqueness, resource FKs/unique file_path/checks, etc. | Present/matching for inspected constraints | MATCH |
| Indexes | resources/downloads/reports/contact_messages/public_submission_attempts/search indexes | Not fully enumerated in this inspection | UNVERIFIED (likely partial/unknown) |
| Functions | 16 named functions (search vector, updated_at/validate/handle_new_user/is_admin, download/report/contact/admin helpers) | All 16 function names present in public schema | MATCH (names present) |
| Triggers | `profiles_set_updated_at`, `resources_set_updated_at`, `resources_validate_subject`, `on_auth_user_created` (auth.users) | No public triggers found; no `on_auth_user_created` found | **GAP / DRIFT** |
| RLS enabled | all 8 tables | enabled true on all 8 | MATCH |
| Policies | named policies for profiles/categories/subjects/resources/downloads/reports/contact_messages | Policy names present | MATCH (names; expressions not line-diffed) |
| Storage buckets | `documents` (private, 50MB, pdf/docx/pptx), `covers` (private, 5MB, jpeg/png/webp) | Both present with matching visibility/limits/MIME types | MATCH |
| Storage object policies | published-read + admin-manage policies on `storage.objects` for both buckets | Not inspected | UNVERIFIED |
| Grants/revokes | function/table grants as specified | Not fully inspected | UNVERIFIED |
| Seed data | 10 categories + 23 subjects (includes Assignments and A-Level "literature in English") | 11 categories (includes all seeded + Assignments present) and 22 subjects (missing `literature in English`) | PARTIAL DRIFT |

**Assessment:** Migration 1 appears mostly applied, but cannot be certified as fully applied because migration history is unconfirmed and triggers/storage policies/grants/indexes were not fully verified. Trigger absence is a concrete drift.

## 3.2 `202611080002_material_categories.sql` (DATA SEED)

**Intent:** insert 10 material categories (on conflict do nothing).

**Jerman45:** all 10 names present (TIE Books, Textbooks, Past Examination Papers, National Examinations, Mock Examinations, Study Notes, Revision Materials, Subject Guides, Educational Documents, Other Learning Resources). Also has `Assignments` (already present in migration 1 seed too).

**Status:** EFFECTIVELY SATISFIED / SAFE (idempotent). No data gap.

## 3.3 `202612130001_add_literature_in_english_subject.sql` (DATA SEED)

**Intent:** insert subject `literature in English` for `Advanced Level (A-Level)` on conflict do nothing; then select it.

**Jerman45:** subject not present (verified by subject listing/count).

**Status:** **MISSING DATA ROW**. Safe/idempotent to apply when authorized (data-only insert).

## 3.4 `202612160001_admin_access_foundation.sql` (LEGACY AUTH FOUNDATION - EXCLUDE)

**Intent (confirmed):** creates shared-code admin session/login-attempt/lockout/access-config tables + RPCs for IP rate limiting + service-role-only RLS/grants. Comment states shared admin access code exists only as Edge Function secret `ADMIN_ACCESS_CODE`.

**Jerman45:** none of these tables/functions present (confirmed).

**Status:** **NOT PRESENT — and must NOT be restored** for the current JWT-based admin architecture.

**Why exclude (confirmed by code):** current protected Edge Functions use `requireAdminAuth()` (Supabase JWT `getUser` + DB `profiles.role='admin'` check). `admin-login` returns `410 legacy_login_disabled_use_supabase_auth`. Legacy session/rate-limit shared code (`_shared/session.ts`, `_shared/ratelimit.ts`) and ADMIN_ACCESS_CODE flow are incompatible with the intended secure model.

---

## 4) Required and excluded migration components

### 4.1 Required (authorized implementation phase)
1. **Reconcile migration 1 trigger gap (high priority):** ensure these exist exactly as intended/secure:
   - `public.handle_new_user()` function (exists by name) and `on_auth_user_created` trigger on `auth.users` (missing) — required for automatic profile provisioning on Supabase Auth signup.
   - `public.set_updated_at()` + `profiles_set_updated_at` trigger on `public.profiles` (missing).
   - `public.set_resource_updated_at()` + `resources_set_updated_at` trigger on `public.resources` (missing).
   - `public.validate_resource_subject()` + `resources_validate_subject` trigger on `public.resources` (missing).
2. **Apply migration 3 data insert** (idempotent): add `literature in English` (A-Level) subject.
3. **Verify/repair migration 1 objects not fully confirmed:** indexes, storage.objects policies, grants/revokes, function bodies match expected secure definitions. Use diff/review before any change.
4. **Migration history reconciliation (process requirement):** determine how Jerman45 will track applied migrations before running migrations (history currently unconfirmed). Do not blindly run all migrations.

### 4.2 Conditionally required (only after diff confirms absence/mismatch)
- Migration 2 is idempotent; reapplying is low risk but unnecessary (categories already present). Prefer no-op unless reconciliation requires a single canonical seed pass.
- Any missing storage.objects policies/grants from migration 1.

### 4.3 Explicitly excluded (must NOT be restored/applied)
- **Migration 4 admin access foundation** (admin_sessions/login_attempts/lockouts/access_config tables, admin_login_attempt/reset RPCs, ADMIN_ACCESS_CODE model).
- Any restoration of shared-code cookie/custom session auth path (`_shared/session.ts` usage) for admin endpoints.
- Any reintroduction of `ADMIN_ACCESS_CODE` / `ADMIN_PROFILE_ID` based login trust.
- Any client-side service-role key usage or local role trust.

---

## 5) Authentication and profile provisioning design

### 5.1 Current target model (confirmed in local code)
- **Sign-in:** Supabase Auth email/password (`signInWithPassword`) in Flutter. Website also configured for Supabase Auth PKCE session client.
- **Admin verification:** Edge Functions call `requireAdminAuth()` which: requires allowed origin, requires `Authorization: Bearer <JWT>`, creates service-role client server-side, verifies JWT via `adminClient.auth.getUser(token)`, checks `public.profiles.role == 'admin'` server-side, returns 401/403/500 as appropriate.
- **admin-session:** protected endpoint returning admin identity/profile confirmation (`user_id`, `email`, `admin_profile_id`, `role=admin`).
- **admin-logout:** verifies admin JWT, attempts server-side global sign-out (`auth.admin.signOut(token, "global")`), returns revocation result; Flutter must clear local session regardless.
- **admin-login:** legacy endpoint disabled (410).

### 5.2 Profile provisioning (design for Jerman45)
**Confirmed current DB facts:** profiles table exists with role default `student`; `handle_new_user()` function exists; but `on_auth_user_created` trigger is missing; profiles count is 0.

**Required design:**
1. Restore/ensure `on_auth_user_created` trigger on `auth.users` AFTER INSERT to execute `public.handle_new_user()` (migration 1 definition). This provisions a `profiles` row for new Supabase Auth users with role `student` by default.
2. Do not trust client metadata for role escalation. Role remains server-controlled (`profiles.role` check / DB-managed).
3. For existing Auth users (if any are later created), backfill missing profile rows only via an explicitly authorized, reviewed, minimal SQL operation (no secrets; no role escalation except approved admin provisioning).

### 5.3 Secure administrator provisioning (no account creation now)
**Precondition (confirmed):** no admin profile exists on Jerman45.

**Controlled process (when authorized):**
1. Create/identify the administrator's Supabase Auth user in Jerman45 (dashboard/admin-controlled flow; no secrets in code). Require confirmed email and strong password policy per project settings.
2. Ensure a corresponding `public.profiles` row exists for that auth user id (trigger should create it; if not, controlled insert/select by id only).
3. Promote only that specific profile to `role='admin'` via controlled SQL/service-role admin operation (authorized, audited, minimal). Do not expose personal data.
4. Verify with real sign-in + `admin-session` 200 + one protected admin endpoint 200, and verify non-admin gets 403.
5. Keep service-role key server-side only (Edge Function secrets/runtime). Never in Flutter/website.

**Security constraints:** no shared access code, no bypass, no client-side admin grant.

---

## 6) Trigger restoration plan (authorized phase only)

**Confirmed missing:** public triggers absent; `on_auth_user_created` absent.

| Trigger/function | Expected source | Remote state | Action (when authorized) |
|---|---|---|---|
| `public.set_updated_at()` | Migration 1 | function name exists | Verify body; create/replace function only if diff requires |
| `profiles_set_updated_at` on `profiles` | Migration 1 | missing | Create trigger |
| `public.set_resource_updated_at()` | Migration 1 | function name exists | Verify body; create/replace if needed |
| `resources_set_updated_at` on `resources` | Migration 1 | missing | Create trigger |
| `public.validate_resource_subject()` | Migration 1 | function name exists | Verify body; create/replace if needed |
| `resources_validate_subject` on `resources` | Migration 1 | missing | Create trigger |
| `public.handle_new_user()` | Migration 1 | function name exists | Verify body; create/replace if needed |
| `on_auth_user_created` on `auth.users` | Migration 1 | missing | Create trigger (requires appropriate privileges) |

**Verification after apply:** query `information_schema.triggers` for public/auth trigger names; test new-auth-user profile creation in a controlled non-production-destructive way; test profile/resource updated_at and subject validation behavior.

---

## 7) Edge Function deployment inventory

### 7.1 Local functions present (confirmed)
`admin-dashboard`, `admin-login`, `admin-logout`, `admin-messages`, `admin-profiles`, `admin-reports`, `admin-resource`, `admin-resource-list`, `admin-session`, `admin-taxonomy`, `admin-upload` (11 functions) + `_shared`.

### 7.2 Shared dependencies (confirmed)
- `_shared/auth.ts` - JWT bearer extraction, server-side `getUser`, server-side profile role check, origin gate; uses `makeServiceClient`. **Core required component.**
- `_shared/cors.ts` - origin allowlist/gating and CORS headers.
- `_shared/db.ts` - service-role Supabase client (`SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY`). **Risk:** currently imports `@supabase/supabase-js@2` (unpinned major) in local file; prior report noted pinned 2.121.0. Must reconcile/confirm before deploy.
- `_shared/util.ts` - JSON/error helpers.
- `_shared/session.ts` - **legacy custom cookie session validator (obsolete for JWT model)**.
- `_shared/ratelimit.ts` - **legacy login rate-limit RPC caller (migration 4 RPCs)**.
- `_shared/*_test.ts` - tests (Deno). Last reported pass: 33/0 (Phase 2D.5).

### 7.3 Function disposition for Jerman45

| Function | Current behavior (confirmed) | Deploy to Jerman45? | Dependencies / notes |
|---|---|---:|---|
| admin-session | JWT + admin role check; returns admin identity | YES | `_shared/auth.ts` |
| admin-logout | Bearer token + admin check + global signOut attempt | YES | `_shared/db.ts`, `_shared/cors.ts`; duplicates auth logic (known drift) |
| admin-login | 410 `legacy_login_disabled_use_supabase_auth` | YES (compat/explicit disable) or defer; safest to keep explicit disable | No secrets; prevents legacy use |
| admin-dashboard | GET, requireAdminAuth, service-role stats | YES | resources/downloads tables |
| admin-messages | POST, requireAdminAuth (code inspected earlier pattern) | YES | contact_messages table |
| admin-profiles | POST, requireAdminAuth | YES | profiles table/auth admin API as implemented |
| admin-reports | POST, requireAdminAuth | YES | reports/resources |
| admin-resource | POST, requireAdminAuth | YES | resources/categories/subjects/profiles/storage |
| admin-resource-list | POST list, requireAdminAuth, pagination/filter validation | YES | resources/categories/subjects |
| admin-taxonomy | POST, requireAdminAuth | YES | categories/subjects |
| admin-upload | POST, requireAdminAuth, file validation then storage upload | YES | storage buckets/policies, service-role |

**Jerman45 prerequisite before function use:** admin Auth user + admin profile row; function secrets configured (`SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY`, `ALLOWED_ORIGIN` as required); storage object policies verified.

### 7.4 Contract verification (Flutter)

**Confirmed Flutter usage (code search):**
- Calls `admin-session` (`GET` per service code path; function allows GET/POST/OPTIONS) with `Authorization: Bearer <Supabase access token>`; expects 200 JSON with `ok`, `admin_profile_id`/profile identity fields; treats 401 as invalid/expired session, 403 as forbidden, 5xx/network as transient verification unavailable.
- Calls `admin-logout` (`POST`) with bearer token; always clears local session regardless of server result.
- Uses Supabase Auth directly for sign-in/password reset (no admin-login function call). 
- No Flutter calls found for admin-dashboard/messages/profiles/reports/resource/resource-list/taxonomy/upload.

**Contract risk to verify before deploy:** align admin-session response fields (`user_id`, `email`, `admin_profile_id`, `role`) with Flutter parser expectations; confirm admin-logout response handling tolerates `{ok:true,revoked:false,...}`. (Read Flutter service parsing during implementation authorization phase; not modified now.)

**Website:** no admin edge function calls found in `src/`. Public website uses Supabase anon client only.

---

## 8) Website and Flutter connection plan

### 8.1 Website (D:\jprojects\soma-smart\soma-smart)

**Current (confirmed):** `src/lib/supabase.ts` selects `VITE_STAGING_SUPABASE_URL/ANON_KEY` in staging mode, else `VITE_SUPABASE_URL/ANON_KEY`. `.env.local` and `.env.staging.local` point to staging ref `xjouxhpmojxpdjbqmstj` (values not reproduced). No Jerman45 ref in source.

**Required for Jerman45 cutover (authorized later, no changes now):**
- Decide target mode strategy (production env vs staging env). Avoid ambiguous "normal mode points to staging".
- Set `VITE_SUPABASE_URL` (and staging vars only if intentionally used) to Jerman45 project URL.
- Set `VITE_SUPABASE_ANON_KEY` / `VITE_STAGING_SUPABASE_ANON_KEY` to Jerman45 publishable/anon key (public key only).
- Keep `VITE_CONTACT_EMAIL` as appropriate.
- Verify Supabase Auth redirect URLs/site URL in Jerman45 dashboard match website routes (read-only check first; config change only authorized).
- No service-role key in website. No admin shared-code secret.

### 8.2 Flutter (D:\jprojects\soma_smart_resource_mananger)

**Current (confirmed):** `lib/core/config/supabase_config.dart` defaults to staging URL/project ref and a publishable anon key (public). Uses `--dart-define` overrides for `SUPABASE_URL`, `SUPABASE_ANON_KEY`, `SUPABASE_PROJECT_REF`, `SUPABASE_AUTH_CALLBACK_URL`. Admin endpoints derived from URL: `/functions/v1/admin-session`, `/functions/v1/admin-logout`.

**Required for Jerman45 cutover (authorized later):**
- Override or change defaults to Jerman45 `SUPABASE_URL`, `SUPABASE_ANON_KEY` (publishable), `SUPABASE_PROJECT_REF`.
- Register/confirm Jerman45 Auth redirect URL includes `com.example.somasmartresourcemanager://login-callback` (and any platform-specific variants).
- Keep no service-role key in Flutter.
- Confirm Windows/Android deep-link registration matches callback URL.
- Rebuild/test after config change.

### 8.3 Supabase CLI / functions deploy target (operational)
- Website repo currently linked to staging (`supabase/.temp/project-ref` = staging ref, per prior audit). For Jerman45 deployment, use explicit `--project-ref wpyyuvpykiwqxvzxkpvb` (no link switch required) or an explicitly authorized link change. Do not rely on stale link.

---

## 9) Data preservation plan

**Current Jerman45 data (confirmed):** categories=11, subjects=22, all other core tables empty. No profiles/resources/downloads/reports/messages.

**Preservation goals:**
- Preserve existing 11 categories and 22 subjects (especially `Assignments` which exists remotely).
- Add missing migration-3 subject (`literature in English`, A-Level) without deleting/overwriting existing rows.
- Do not truncate or reset tables.

**Safe approach (authorized phase):**
1. Pre-change backup/export: schema dump + table exports for `categories`, `subjects` (and all public tables) from Jerman45.
2. Use idempotent inserts (`ON CONFLICT DO NOTHING`) for migration 3 subject; do not run destructive seed scripts.
3. Do not reapply migration 1 seed blindly if it would conflict with drift; review before execution.
4. For categories, keep existing `Assignments` row; only add missing canonical rows if needed by product decision.
5. Verify counts/names after change (categories >=11 including existing, subjects becomes 23 including literature in English).

**Storage:** buckets already exist and empty state unknown for objects (not inspected). No object moves/deletes without inventory.

---

## 10) Ordered implementation phases (authorized execution sequence)

### Phase 0 - Authorization & safety freeze
- Obtain explicit authorization for Jerman45 changes. Keep staging as live fallback.
- Capture read-only baseline: schema dump, table counts, function list, bucket/object inventory, auth settings checklist.

### Phase 1 - Schema reconciliation design (no DB changes)
- Produce exact SQL diff for: missing triggers, migration 3 insert, any missing storage policies/grants/indexes, function body drift checks.
- Explicitly exclude migration 4 objects.

### Phase 2 - Jerman45 schema/trigger reconciliation (authorized)
- Apply minimal reviewed SQL for trigger restoration and missing migration 3 subject.
- Verify trigger presence and basic behavior.

### Phase 3 - Auth/profile provisioning (authorized)
- Confirm Jerman45 Auth provider/email settings and redirect URLs (no secret exposure).
- Create/confirm admin Auth user via controlled process.
- Ensure profile row exists; promote approved admin profile to `role='admin'`.
- Verify non-admin path remains denied.

### Phase 4 - Edge Function deployment (authorized)
- Confirm Jerman45 function secrets exist (`SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY`, `ALLOWED_ORIGIN`); do not print values.
- Reconcile `_shared/db.ts` supabase-js version pinning before deploy.
- Deploy all 11 functions to `wpyyuvpykiwqxvzxkpvb` with explicit project ref and `--no-verify-jwt` only if consistent with current verified design (decision point).
- Verify function list and basic 401/403/200/410 behavior.

### Phase 5 - Client config cutover (authorized, controlled)
- Update Flutter/website env/config to Jerman45 (public values only).
- Keep rollback config to staging.
- Rebuild Flutter; redeploy website only if needed.

### Phase 6 - Verification & rollout
- Run smoke tests (auth, admin-session, protected endpoint, upload/download visibility rules, public website reads).
- Monitor; keep rollback ready.

---

## 11) Testing and rollback strategy

### 11.1 Pre-deploy verification (read-only)
- Confirm Jerman45 schema/trigger diff and migration history handling.
- Confirm no migration 4 objects will be created.
- Confirm storage policies and bucket state.

### 11.2 Post-deploy functional tests (authorized)
- `admin-login` returns 410 legacy disabled.
- `admin-session` without bearer => 401; invalid bearer => 401; valid admin => 200; valid non-admin => 403.
- Admin sign-in (Flutter): signInWithPassword succeeds; admin-session verification succeeds; protected routes accessible.
- Non-admin sign-in: verification denied (403) and no admin access.
- Logout: local session cleared; server revocation response recorded (do not claim global revocation proven without evidence).
- Admin CRUD smoke (selected): dashboard/resource-list/taxonomy/resource/upload/messages/reports/profiles as applicable.
- Public website: categories/subjects/resources browse unaffected; no service-role exposure.
- Trigger checks: new user profile row auto-created; updated_at changes on profile/resource update; invalid subject/level rejected.

### 11.3 Rollback
- **Config rollback:** revert Flutter/website env refs to staging `xjouxhpmojxpdjbqmstj`.
- **Function rollback:** redeploy prior known-good function set to affected project (only if needed). For Jerman45 (currently none), rollback is "remove/disable newly deployed functions" only under authorization.
- **Schema rollback:** prefer forward-fix; for trigger additions, rollback is dropping specific triggers/functions only if authorized and safe. No destructive table drops.
- **Data rollback:** restore from pre-change exports/backups.
- Keep staging untouched during Jerman45 bring-up.

---

## 12) Risks and unresolved questions

### Risks (confirmed/derived)
- **Admin lockout/bootstrap risk:** Jerman45 has 0 profiles and no admin profile; admin access impossible until secure provisioning completed.
- **Profile provisioning broken:** missing `on_auth_user_created` trigger means new Supabase Auth users may not get `public.profiles` rows automatically.
- **Data integrity behavior drift:** missing `resources_validate_subject` / updated_at triggers may allow inconsistent data or stale timestamps.
- **Migration history unknown:** cannot prove which migrations were applied; blind migration execution is risky.
- **Legacy auth confusion:** migration 4 exists locally but must not be applied; `_shared/session.ts` and `_shared/ratelimit.ts` remain in codebase and could mislead future work.
- **Edge Function runtime uncertainty:** `_shared/db.ts` currently unpinned (`@supabase/supabase-js@2`) vs prior pinned version report; verify before deploy.
- **Logout revocation not runtime-proven** (known prior issue).
- **Storage policy uncertainty:** bucket existence confirmed, storage.objects policies not verified.
- **Config ambiguity:** website normal/staging envs historically pointed to staging; cutover must be explicit.

### Unresolved questions (need confirmation during authorized phase)
1. Is there any existing Supabase Auth user in Jerman45 that should become admin, or will a new admin user be created?
2. Should Jerman45 receive all 11 admin functions now, or only those currently used by Flutter (`admin-session`, `admin-logout`) plus required near-term endpoints?
3. What is the authoritative migration history mechanism for Jerman45 (Supabase migration tracking vs manual SQL)? 
4. Should `admin-login` remain deployed as explicit 410 stub on Jerman45?
5. Confirm storage.objects RLS policies exist in Jerman45 for `documents`/`covers` as per migration 1.
6. Confirm function body parity for the 16 existing public functions vs migration 1 (names match; bodies not diffed).
7. Confirm website production hosting env (Netlify/dashboard) target before any public cutover.
8. Is the publishable anon key currently embedded in Flutter defaults acceptable to keep as staging default after Jerman45 cutover, or should defaults be removed in favor of required dart-defines?

---

## Evidence notes (limitations)

- This plan is based on read-only inspection and local source review. It distinguishes verified remote state from local migration intent.
- No remote data was modified. No secrets/tokens were displayed.
- Migration history, storage.objects policies, index/grant completeness, and function body parity were not fully verifiable with the read-only checks performed.

**STOP: Read-only planning report complete. Awaiting explicit authorization before any implementation.**
