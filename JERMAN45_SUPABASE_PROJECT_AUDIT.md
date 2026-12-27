# JERMAN45 SUPABASE PROJECT AUDIT (Read-Only)
## SOMA SMART Website + Flutter Resource Manager

**Date:** 2026-12-26  
**Mode:** READ-ONLY audit. No files modified, no project refs/env changed, no deploys, no migrations, no DB/RLS/auth/settings changes, no storage uploads/deletes/moves, no secrets modified. No secrets displayed.

**Local projects inspected:**
- Flutter: `D:\jprojects\soma_smart_resource_mananger`
- Website/backend: `D:\jprojects\soma-smart\soma-smart`

**Projects compared:**
- Jerman45 (intended main backend, per owner): `wpyyuvpykiwqxvzxkpvb`
- SOMA SMART STAGING (currently used): `xjouxhpmojxpdjbqmstj`

---

## 1) Executive summary

- **Local config (website + Flutter + Supabase CLI link) is pointed to STAGING `xjouxhpmojxpdjbqmstj`, not Jerman45 `wpyyuvpykiwqxvzxkpvb`.**
- **Staging has all 11 admin Edge Functions deployed (ACTIVE, `verify_jwt=false`)**. Read-only function list shows `admin-session` version 22 (previous Phase 2D.10 record showed v21); this is an observed remote state difference, not a change made during this audit.
- **Jerman45 has no deployed Edge Functions** (read-only `functions list` returned empty).
- **Staging remote data (anon REST, RLS-limited):** categories/subjects readable; resources query returned empty array; profiles not readable by anon (expected). This is partial evidence only.
- **Jerman45 remote DB/storage/auth state could not be fully verified** (no local keys/config for Jerman45, no safe read-only DB access). Migration readiness is therefore **blocked by missing evidence**.

---

## 2) Project identity comparison

| Item | Jerman45 | SOMA SMART STAGING |
|---|---|---|
| Project ref | `wpyyuvpykiwqxvzxkpvb` | `xjouxhpmojxpdjbqmstj` |
| Name (from prior read-only CLI list in this workspace session history) | Jerman45's Project | SOMA SMART STAGING |
| Status (prior read-only CLI list) | INACTIVE | ACTIVE_HEALTHY |
| Linked in local website repo | No | Yes (`supabase/.temp/project-ref`) |
| Referenced by local configs | No references found | Yes (website envs, Flutter defaults, CLI link) |
| Edge Functions (read-only list now) | None deployed | 11 admin functions deployed |

*Note: status/name for both projects comes from prior read-only `supabase projects list` output already observed in this session context; no project pause/unpause/change commands run.*

---

## 3) Local configuration findings

### Website/backend (`D:\jprojects\soma-smart\soma-smart`)

| File | Line(s) | Finding |
|---|---:|---|
| `src/lib/supabase.ts` | 6-10 | Uses `VITE_STAGING_SUPABASE_URL/ANON_KEY` when `MODE==='staging'`, else `VITE_SUPABASE_URL/ANON_KEY`. No hardcoded ref. |
| `.env.local` | 1-2 | `VITE_SUPABASE_URL=https://xjouxhpmojxpdjbqmstj.supabase.co`; anon key present (redacted). |
| `.env.staging.local` | 2-3 | `VITE_STAGING_SUPABASE_URL=https://xjouxhpmojxpdjbqmstj.supabase.co`; anon key present (redacted). |
| `.env.example` | 1-2 | Placeholder only. |
| `.env.staging.example` | 3-4 | Placeholder only. |
| `supabase/.temp/project-ref` | 1 | `xjouxhpmojxpdjbqmstj` (CLI linked project). |
| `package.json` | 16,30 | `@supabase/supabase-js` dependency; `supabase` CLI dev dep; scripts include `dev:staging`/`build:staging`. |
| Source search | n/a | No `wpyyuvpykiwqxvzxkpvb` reference found in website repo. |

### Flutter (`D:\jprojects\soma_smart_resource_mananger`)

| File | Line(s) | Finding |
|---|---:|---|
| `lib/core/config/supabase_config.dart` | 10-11 | Default `SUPABASE_URL=https://xjouxhpmojxpdjbqmstj.supabase.co` |
| `lib/core/config/supabase_config.dart` | 14-15 | Default publishable anon key present (redacted) |
| `lib/core/config/supabase_config.dart` | 18-19 | Default `SUPABASE_PROJECT_REF=xjouxhpmojxpdjbqmstj` |
| `lib/core/config/supabase_config.dart` | 24-28 | Default password-recovery callback URL `com.example.somasmartresourcemanager://login-callback` |
| `lib/data/services/supabase_auth_service.dart` | 63 | Uses dart-define/public config; throws if missing config |
| Source search | n/a | No `wpyyuvpykiwqxvzxkpvb` reference found in Flutter repo. |

**Hardcoded/deployed refs:** no Jerman45 ref hardcoded. Staging ref is the default/configured target in both local projects.

---

## 4) Remote database findings (read-only, partial)

### Staging (`xjouxhpmojxpdjbqmstj`)
Read-only anon REST checks (RLS-limited; no service-role access used):
- `categories?select=id,name&limit=3` => 200, returned 3 rows (Textbooks, Past Examination Papers, Mock Examinations).
- `subjects?select=id&limit=1` => 200.
- `resources?select=id,status&limit=5` => 200, empty array.
- `profiles?select=id,role&limit=5` => empty/blocked by RLS for anon (expected; not evidence of missing rows).

**Not verified for staging:** full table contents, admin profile rows, storage objects, auth users, migrations history, RLS policies.

### Jerman45 (`wpyyuvpykiwqxvzxkpvb`)
- No local key/config available. No read-only DB connection performed.
- **Remote DB state unavailable/unverified.**

### Migrations (local repo evidence only)
`supabase/migrations` contains:
- `202611040001_initial_schema.sql`
- `202611080002_material_categories.sql`
- `202612130001_add_literature_in_english_subject.sql`
- `202612160001_admin_access_foundation.sql`

These are local files; they do **not** prove what is applied on either remote project.

---

## 5) Storage findings

### Staging
- REST `buckets` endpoint via `/rest/v1/buckets` returned 404 (wrong endpoint for storage API); no storage API verification completed.
- **Storage bucket/object state unverified.**

### Jerman45
- **Unverified.**

---

## 6) Edge Function comparison (read-only)

### Jerman45 `wpyyuvpykiwqxvzxkpvb`
`supabase functions list --project-ref wpyyuvpykiwqxvzxkpvb` => **no functions**.

### Staging `xjouxhpmojxpdjbqmstj`
`supabase functions list --project-ref xjouxhpmojxpdjbqmstj` => 11 ACTIVE functions (all `verify_jwt=false`):

| Function | Version (observed) |
|---|---:|
| admin-dashboard | 20 |
| admin-login | 21 |
| admin-logout | 21 |
| admin-messages | 20 |
| admin-profiles | 20 |
| admin-reports | 20 |
| admin-resource | 20 |
| admin-resource-list | 4 |
| admin-session | 22 |
| admin-taxonomy | 20 |
| admin-upload | 20 |

**Gap:** Jerman45 is missing all 11 protected admin functions currently present on staging.

---

## 7) Authentication comparison

### Staging (partial evidence)
- Supabase Auth sign-in works for at least tested admin account (per prior reports).
- `admin-session` Edge Function exists (v22) but real-token verification currently reported 500 in investigation; missing/invalid token return 401.
- Profile/admin-role enforcement is implemented in function code; remote profile row state only partially evidenced.

### Jerman45
- Auth providers, users, profiles, admin roles, JWT config, function secrets: **unverified**.
- No admin edge functions deployed.

---

## 8) SOMA SMART data assessment

- **Staging:** appears to contain SOMA SMART category/subject seed data (categories confirmed). Resources visible to anon are empty (could be no published rows or RLS/none). Profiles not visible to anon.
- **Jerman45:** unknown. Could be empty, partially configured, or contain different data. No evidence of SOMA SMART resources/categories/subjects/users.

---

## 9) Migration readiness

### Already configured
- Local codebase contains full admin Edge Function source for 11 functions.
- Local migrations exist in repo.
- Flutter/website can be pointed via env/dart-define/config.

### Missing configuration / unknown
- Jerman45 Edge Functions: all 11 missing.
- Jerman45 DB schema/migrations state: unknown.
- Jerman45 storage buckets/policies: unknown.
- Jerman45 auth settings (email/password, redirect URLs): unknown.
- Jerman45 admin user/profile with `role='admin'`: unknown.
- Jerman45 secrets (`SUPABASE_SERVICE_ROLE_KEY` etc.): unknown.
- Staging vs Jerman45 data parity (profiles/resources/downloads/reports/messages/storage objects): unknown.

### Required before any switch
- Read-only inventory of Jerman45 DB schema/tables/RLS/policies/migrations.
- Read-only inventory of Jerman45 storage buckets/policies/objects.
- Read-only inventory of Jerman45 Auth users/providers/redirect config.
- Confirm/create (separately authorized) admin user+profile in Jerman45.
- Apply migrations only after diff/review/authorization.
- Deploy Edge Functions to Jerman45 after secrets/config verified.
- Migrate storage objects and DB data with verified mapping and rollback.
- Update Flutter/website config only after backend parity and smoke tests.

---

## 10) Risks and missing evidence

- **High risk:** switching config to Jerman45 now would point apps to a backend with no admin Edge Functions and unknown DB/storage/auth state.
- **Data loss risk:** any data/storage migration without inventory/mapping/backup.
- **Auth lockout risk:** missing admin profile/role or wrong auth redirect settings on Jerman45.
- **Secret/config risk:** missing service-role/function secrets on Jerman45.
- **Evidence gap:** cannot confirm Jerman45 schema/data/storage/auth from local-only read access.
- **Observed anomaly:** staging `admin-session` is v22 in function list while last recorded local report mentioned v21; investigate deployment history before further staging changes.

---

## 11) Recommended migration sequence (no actions taken)

1. Freeze: keep staging as current runtime; no config switch.
2. Read-only inventory Jerman45 (DB, RLS, storage, auth, secrets presence/non-values, functions).
3. Produce migration diff/plan (schema, data, storage, functions, auth, redirects).
4. Backup/export staging data/storage manifests.
5. Apply schema migrations to Jerman45 (authorized, reviewed).
6. Configure Jerman45 auth + admin profile/role + function secrets (authorized).
7. Deploy 11 Edge Functions to Jerman45; smoke-test 401/403/200 paths.
8. Migrate/verify data and storage objects.
9. Switch Flutter/website envs to Jerman45 in controlled rollout; keep rollback to staging.
10. Post-switch verification and rollback checkpoint.

---

## 12) Confirmation

- No files were modified during this audit.
- No project refs/env vars were changed.
- No Edge Functions were deployed.
- No migrations were run.
- No DB/RLS/auth/storage/secrets were changed.
- No remote state-modifying commands were intentionally executed (read-only list/inspection commands only).

**STOP. No switch or implementation performed. Awaiting explicit authorization.**
