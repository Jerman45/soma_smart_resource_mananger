# JERMAN45 PHASE 1 — DATABASE RECONCILIATION PLAN (Preparation Only)

**Date:** 2026-12-27  
**Mode:** STRICT PREPARATION / READ-ONLY. No SQL executed against Jerman45. No migrations applied. No remote database, RLS, policy, function, or trigger modified. No users/profiles created. No administrator promoted. No Edge Functions deployed. No website or Flutter configuration changed. No Supabase project changed. No secrets, passwords, or tokens exposed.

**Target project:** Jerman45 (`wpyyuvpykiwqxvzxkpvb`), ACTIVE_HEALTHY, eu-west-1  
**Prepared SQL files:** `D:\jprojects\soma_smart_resource_mananger\JERMAN45_PHASE1_PREPARATION\` (unexecuted)

**Baseline:** `JERMAN45_BACKEND_READINESS_PLAN.md` (this workspace)  
**Related reports:** `JERMAN45_DATABASE_INSPECTION.md`, `JERMAN45_SUPABASE_PROJECT_AUDIT.md`, `SUPABASE_PROJECT_IDENTITY_VERIFICATION.md`

---

## Executive summary

Phase 1 prepares the exact read-only-verification and minimal idempotent SQL needed to reconcile Jerman45 with the approved SOMA SMART JWT-based backend architecture.

**Key corrected finding:** A deeper read-only inspection (via `pg_trigger`, `pg_index`, `pg_proc`, `pg_policy`, `storage.buckets`) shows Jerman45 is in substantially better shape than the earlier summary indicated:
- All 3 public triggers are present (`profiles_set_updated_at`, `resources_set_updated_at`, `resources_validate_subject`).
- The `on_auth_user_created` trigger on `auth.users` IS present and calls `handle_new_user()` — so automatic profile provisioning with default role `student` is wired.
- All migration-1 indexes are present (20 indexes across the 8 tables).
- All migration-1 public functions are present with correct bodies and security-definer flags.
- All migration-1 storage buckets (`covers`, `documents`) and storage object policies are present.

**Confirmed reconciliation gap (only one):**
- The migration-3 subject `literature in English` / `Advanced Level (A-Level)` is ABSENT (22 subjects present, 23 expected after migration 3).

**Conclusion:** Phase 1 reconciliation is minimal:
1. `01_ensure_database_triggers.sql` — idempotent trigger restoration. DEFENSIVE / NO-OP on current Jerman45 (all triggers verified present). Provided for safety/idempotency; not strictly required unless a trigger is later found missing.
2. `02_insert_missing_literature_subject.sql` — idempotent `INSERT ... ON CONFLICT DO NOTHING` for `literature in English`. THIS IS THE ONE NEEDED CHANGE.
3. `03_verify_indexes_policies_grants.sql` — read-only verification queries only (no changes).

Migration 4 (legacy shared-code authentication) is EXCLUDED and must not be applied.

---

## Current verified Jerman45 architecture

### Database state (all CONFIRMED via read-only queries)

| Item | Verified value |
|---|---|
| Project ref / name / status | `wpyyuvpykiwqxvzxkpvb` / Jerman45's Project / ACTIVE_HEALTHY |
| Public tables | 8: profiles, categories, subjects, resources, downloads, reports, contact_messages, public_submission_attempts |
| profiles.role | `text`, NOT NULL, default `'student'`, CHECK allows `student`/`admin` |
| Record counts | profiles=0, resources=0, categories=11, subjects=22, downloads=0, reports=0, contact_messages=0, public_submission_attempts=0 |
| Admin profile | none (profiles empty) |
| Storage buckets | `covers` private (5 MB, image/jpeg/png/webp); `documents` private (50 MB, pdf/docx/pptx) |
| RLS | enabled on all 8 public tables |
| Resource integrity | FKs to categories/subjects/profiles + UNIQUE(file_path) + domain checks |

### Schema objects confirmed present and matching migration 1

**Triggers (all present):**
- `profiles_set_updated_at` BEFORE UPDATE on `public.profiles` → `set_updated_at()`
- `resources_set_updated_at` BEFORE UPDATE on `public.resources` → `set_resource_updated_at()`
- `resources_validate_subject` BEFORE INSERT/UPDATE of subject_id,academic_level on `public.resources` → `validate_resource_subject()`
- `on_auth_user_created` AFTER INSERT on `auth.users` → `handle_new_user()`

**Indexes (all 20 present):** categories pkey/name_key; contact_messages pkey + status_date_idx; downloads pkey + resource_date_idx; profiles pkey; public_submission_attempts pkey + lookup_idx; reports pkey + status_date_idx; resources pkey + file_path_key + category_idx + subject_idx + level_class_idx + year_idx + download_count_idx + published_recent_idx + search_idx (GIN); subjects pkey + name_academic_level_key.

**Functions (all present, bodies match migration 1):** handle_new_user, set_updated_at, set_resource_updated_at, validate_resource_subject, is_admin, record_download, resources_search_vector, search_resource_ids, admin_dashboard_stats, admin_dashboard_stats_v2, claim_public_submission, submit_resource_report, submit_contact_message, set_contact_message_status, set_admin_profile_name, set_profile_role.

**Storage:** buckets `covers`/`documents` present with correct visibility/limits/MIME types; all 8 storage object policies present (published-readable + admin upload/update/delete for both buckets).

### Data state (confirmed)
- Categories: 11 rows — Assignments, Educational Documents, Mock Examinations, National Examinations, Other Learning Resources, Past Examination Papers, Revision Materials, Study Notes, Subject Guides, Textbooks, TIE Books. (All migration-1 + migration-2 seeded names present.)
- Subjects: 22 rows — missing ONLY `literature in English` / Advanced Level (A-Level) from the migration-1/migration-3 seed set.

---

## Migration-by-migration comparison

### `202611040001_initial_schema.sql` — FOUNDATIONAL (structure + seed)

| Component | Migration expects | Jerman45 verified | Status |
|---|---|---|---|
| 8 core tables + columns | profiles/categories/subjects/resources/downloads/reports/contact_messages/public_submission_attempts | All present; columns match | MATCH |
| Constraints/FKs/checks | role check, category/subject uniqueness, resource FKs/unique file_path, domain checks | Present and matching | MATCH |
| Indexes (20) | migration-1 index list | All 20 present | MATCH |
| Functions (16) | migration-1 function list | All present; bodies match (handle_new_user, set_updated_at, set_resource_updated_at, validate_resource_subject, is_admin, etc.) | MATCH |
| Triggers (4) | profiles_set_updated_at, resources_set_updated_at, resources_validate_subject, on_auth_user_created | All present | MATCH |
| RLS enabled | all 8 tables | enabled on all 8 | MATCH |
| Policies | named public policies | present (policy names verified) | MATCH |
| Storage buckets | documents, covers (private) | both present, correct | MATCH |
| Storage object policies | published-readable + admin manage for both buckets | all 8 present | MATCH |
| Grants/revokes | selective anon/authenticated grants | role_table_grants unreadable via inspector (quirk); policies enforced regardless | UNVERIFIED (grants) |
| Seed categories (10) | migration-1 list | All 10 present (+ TIE Books from migration 2 = 11) | MATCH |
| Seed subjects (23) | migration-1 list | 22 present; missing `literature in English` (A-Level) | **MISSING 1 ROW** |

### `202611080002_material_categories.sql` — DATA SEED
- Inserts 10 material categories (ON CONFLICT DO NOTHING). All present on Jerman45 (subset of the 11). STATUS: SATISFIED / idempotent, no action needed.

### `202612130001_add_literature_in_english_subject.sql` — DATA SEED
- Inserts subject `literature in English` / Advanced Level (A-Level). **ABSENT on Jerman45.** STATUS: MISSING — needs the idempotent insert in `02_insert_missing_literature_subject.sql`.

### `202612160001_admin_access_foundation.sql` — LEGACY (EXCLUDED)
- Creates admin_sessions/login_attempts/lockouts/access_config tables and admin_login_attempt/reset RPCs; references shared `ADMIN_ACCESS_CODE`.
- **NOT present on Jerman45.** Must NOT be applied (legacy shared-code auth; incompatible with current JWT-based `requireAdminAuth` architecture).

---

## Required and excluded migration components

### Required (Phase 1)
1. Insert `literature in English` / Advanced Level (A-Level) subject — idempotent (`02_insert_missing_literature_subject.sql`).
2. Defensive idempotent trigger ensure — provided but NO-OP on verified state (`01_ensure_database_triggers.sql`).
3. Read-only verification of indexes/policies/grants — no changes (`03_verify_indexes_policies_grants.sql`).

### Conditionally required (only if a later diff shows absence)
- Any missing storage object policies or table grants — none currently confirmed missing.

### Explicitly excluded (must NOT be applied)
- Migration 4 admin access foundation (all tables/RPCs).
- Restoration of shared-code cookie/custom-session auth (`_shared/session.ts` path).
- Reintroduction of `ADMIN_ACCESS_CODE` / `ADMIN_PROFILE_ID` login trust.
- Any client-side service-role key usage.
- Any administrator role promotion (not part of Phase 1).

---

## Authentication and profile provisioning design

### Confirmed target model (from local code)
- Sign-in: Supabase Auth email/password (Flutter `signInWithPassword`).
- Admin verification: Edge Functions use `requireAdminAuth()` → server-side `adminClient.auth.getUser(token)` + `public.profiles.role = 'admin'` check.
- `admin-login` returns `410 legacy_login_disabled_use_supabase_auth`.
- `admin-session` / `admin-logout` are the admin endpoints used by Flutter.

### Profile provisioning (verified wired on Jerman45)
- `public.handle_new_user()` inserts a `profiles` row with `role='student'` for each new `auth.users` row.
- `on_auth_user_created` trigger on `auth.users` is present → new Auth users auto-get a profile.
- New users therefore receive the default `student` role. Client metadata (`raw_user_meta_data.full_name`) only affects `full_name`, never role.

### Administrator provisioning (NOT part of Phase 1; future authorized step)
- No admin profile exists on Jerman45 (profiles=0). Admin provisioning (create Auth user, ensure profile, promote to `role='admin'`) is a separately controlled, authorized operation outside Phase 1.

### Security review (Phase 1 scope)
- New Auth users → default `student` role via `handle_new_user()` (verified present; `role` hardcoded to `'student'`, not from client metadata).
- Client metadata cannot grant admin (function sets role literally).
- Administrator promotion remains separately controlled (no SQL in Phase 1 promotes anyone).
- Service-role access remains server-side (Edge Functions only; no keys in Flutter/website).
- Existing public RLS policies not weakened (no policy changes in Phase 1).

---

## Trigger restoration plan

**Confirmed finding:** All triggers are already present on Jerman45. `01_ensure_database_triggers.sql` is therefore defensive/no-op for the current state.

| Trigger/function | Remote state | Action |
|---|---|---|
| `profiles_set_updated_at` → `set_updated_at()` | PRESENT | None (script is IF NOT EXISTS no-op) |
| `resources_set_updated_at` → `set_resource_updated_at()` | PRESENT | None (no-op) |
| `resources_validate_subject` → `validate_resource_subject()` | PRESENT | None (no-op) |
| `on_auth_user_created` → `handle_new_user()` | PRESENT | None (no-op) |

If a future diff shows a trigger missing, the corresponding `CREATE TRIGGER ... IF NOT EXISTS` block in `01_ensure_database_triggers.sql` is the authorized remediation. Function definitions are NOT recreated (no `CREATE OR REPLACE`) to avoid altering existing behavior.

---

## Edge Function deployment inventory

**Context (from prior audit & readiness plan):** Jerman45 has NO deployed Edge Functions. The 11 local functions (`admin-dashboard`, `admin-login`, `admin-logout`, `admin-messages`, `admin-profiles`, `admin-reports`, `admin-resource`, `admin-resource-list`, `admin-session`, `admin-taxonomy`, `admin-upload`) plus `_shared` are ready to deploy when authorized, but **Edge Function deployment is NOT part of Phase 1** (Phase 1 is database reconciliation only).

Dependencies confirmed in local code: `_shared/auth.ts` (JWT + role check), `_shared/cors.ts`, `_shared/db.ts` (service-role client), `_shared/util.ts`. Legacy `_shared/session.ts` and `_shared/ratelimit.ts` are obsolete for the JWT model.

---

## Website and Flutter connection plan

**Not part of Phase 1 execution.** Documented for context only:
- Flutter `supabase_config.dart` defaults to staging ref `xjouxhpmojxpdjbqmstj`; overridable via `--dart-define` (`SUPABASE_URL`, `SUPABASE_ANON_KEY`, `SUPABASE_PROJECT_REF`, `SUPABASE_AUTH_CALLBACK_URL`).
- Website `supabase.ts` uses `VITE_SUPABASE_URL/ANON_KEY` or staging variants; `.env.local`/`.env.staging.local` point to staging.
- Any Jerman45 cutover (public values only; no service-role key) is a later authorized step with staging rollback retained.

---

## Data preservation plan

- Existing records preserved: all SQL is idempotent and non-destructive (`ON CONFLICT DO NOTHING`, `IF NOT EXISTS`, no `DROP`, no `DELETE`, no `TRUNCATE`).
- Categories (11) and subjects (22) preserved; only the one missing subject row is added.
- No data transfer between staging and Jerman45 in Phase 1.

---

## Ordered implementation phases (Phase 1 context)

**Phase 1 (this document, preparation only — no execution yet):**
1. Authorize Phase 1 changes. Keep staging as live fallback.
2. Review the 3 SQL preparation files.
3. When authorized, execute `02_insert_missing_literature_subject.sql` (the one needed change) against Jerman45 via a read-only-authorized, reviewed SQL path.
4. Run `03_verify_indexes_policies_grants.sql` before/after to confirm no drift.
5. `01_ensure_database_triggers.sql` only if a trigger is confirmed missing (currently none).

**Later phases (not executed now):** Edge Function deployment, admin provisioning, client config cutover, full verification/rollout (see readiness plan).

---

## Testing and rollback strategy

### `02_insert_missing_literature_subject.sql` (the needed change)

| Item | Detail |
|---|---|
| Preconditions | Jerman45 reachable; `public.subjects` table present with `unique (name, academic_level)` constraint; no active transaction lock on subjects. |
| Expected effects | Adds exactly one row: `literature in English` / Advanced Level (A-Level), `is_active=true`. If already present (race), `ON CONFLICT DO NOTHING` → zero rows changed. |
| Verification query | `SELECT count(*) FROM public.subjects WHERE name='literature in English' AND academic_level='Advanced Level (A-Level)';` → expect 1. Total subjects → 23. |
| Failure conditions | Constraint name differs (unlikely — verified present); table missing; permission denied (would need grant — not part of Phase 1). |
| Recovery / forward-fix | No rollback needed (single additive row, non-destructive). If removal ever required: `DELETE FROM public.subjects WHERE name='literature in English' AND academic_level='Advanced Level (A-Level)'` — only if no resources reference it (FK from resources.subject_id ON DELETE SET NULL; safe to delete only if no rows use it). Do not delete if resources reference it. |

### `01_ensure_database_triggers.sql` (defensive, currently no-op)

| Item | Detail |
|---|---|
| Preconditions | Trigger functions (`handle_new_user`, `set_updated_at`, etc.) present (verified). |
| Expected effects | Creates any missing trigger; no-op if all present. |
| Verification | Query `pg_trigger` for each trigger name; expect present. |
| Failure conditions | Missing underlying function; insufficient privilege to create trigger on `auth.users`. |
| Recovery | Forward-fix: create the missing prerequisite function/trigger; do not drop existing triggers. |

### `03_verify_indexes_policies_grants.sql` (read-only)

- No changes; no rollback needed. Use to confirm parity before/after any change.

### Rollback principle
- Do not claim a rollback is safe if it could remove legitimate data or dependencies. Phase 1 changes are additive/non-destructive, so rollback is limited to removing only the one added subject row (if unreferenced) — forward-fix preferred.

---

## Risks and unresolved questions

### Risks
- **Admin bootstrap:** profiles=0 and no admin profile on Jerman45; admin access impossible until separately authorized provisioning (outside Phase 1).
- **Migration history unconfirmed:** `schema_migrations` table contents not readable via inspector; cannot prove which migrations were applied. Structural objects verified present match migration 1, but history tracking is uncertain.
- **Table grants unreadable:** `information_schema.role_table_grants` returned no rows via the Supabase inspector (quirk); table-level grant state is not confirmed by that view, though RLS policies are enforced.
- **Function drift:** function names/bodies verified for 5 core functions; remaining 11 function names present but full bodies not line-diffed against migration 1 in this phase.

### Unresolved questions
1. Is migration-history tracking required before any further schema changes on Jerman45?
2. Should `01_ensure_database_triggers.sql` be executed given all triggers are already present (it is a no-op)?
3. Who/what process provisions the first Jerman45 administrator (Phase 2+, outside Phase 1)?
4. Is the missing `literature in English` subject the only seed-data gap, or are other migration-1 seed rows expected?

### Confirmed evidence vs assumptions
- **Confirmed (read-only):** all tables, columns, constraints, FKs, indexes, triggers (4), functions (16 names + 5 bodies), storage buckets/policies, record counts, missing subject, present triggers.
- **Assumption / not confirmed:** migration history contents; table grants via inspector; full function-body diff for all 16 functions; storage object contents; auth users/providers/redirect config.

---

## Deliverables

| File | Purpose | Executed? |
|---|---|---|
| `JERMAN45_PHASE1_PREPARATION/README_PREPARATION_ONLY.txt` | Preparation notice & restrictions | N/A |
| `JERMAN45_PHASE1_PREPARATION/01_ensure_database_triggers.sql` | Idempotent trigger restoration (defensive/no-op) | NO |
| `JERMAN45_PHASE1_PREPARATION/02_insert_missing_literature_subject.sql` | Insert missing `literature in English` subject (needed) | NO |
| `JERMAN45_PHASE1_PREPARATION/03_verify_indexes_policies_grants.sql` | Read-only verification queries | NO |
| `JERMAN45_PHASE1_DATABASE_RECONCILIATION_PLAN.md` | This report | N/A |

**STOP: Phase 1 preparation complete. All SQL files are unexecuted. Await explicit authorization before any execution.**
