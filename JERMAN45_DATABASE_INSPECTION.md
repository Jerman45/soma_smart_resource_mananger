# JERMAN45 DATABASE INSPECTION (Read-Only)

**Date:** 2026-12-27  
**Mode:** READ-ONLY inspection. No database records changed, no tables created/deleted, no migrations executed, no RLS/policies changed, no Storage modified, no functions deployed, no project switched. No service-role keys, passwords, or authentication tokens displayed or requested.

**Target project (owner-authorized as intended main SOMA SMART backend):**
- Name: `Jerman45's Project`
- Project ref: `wpyyuvpykiwqxvzxkpvb`
- Region: `eu-west-1`
- Status (Supabase CLI read-only project list): `ACTIVE_HEALTHY`
- DB host (metadata only): `db.wpyyuvpykiwqxvzxkpvb.supabase.co` (Postgres 17)

**Inspection method (authorized, read-only):**
- `npx supabase@latest projects list --output json` (read-only metadata)
- `npx supabase@latest inspect db table-stats --remote=wpyyuvpykiwqxvzxkpvb --output-format json` (read-only)
- `npx supabase@latest db query --remote=wpyyuvpykiwqxvzxkpvb --read-only --output-format json "<SELECT ...>"` (SELECT-only queries against `information_schema`, `pg_catalog`, `public`, and `storage.buckets`)

**Local comparison sources (not assumed to represent live DB):**
- `D:\jprojects\soma-smart\soma-smart\supabase\migrations\202611040001_initial_schema.sql`
- `D:\jprojects\soma-smart\soma-smart\supabase\migrations\202611080002_material_categories.sql`
- `D:\jprojects\soma-smart\soma-smart\supabase\migrations\202612130001_add_literature_in_english_subject.sql`
- `D:\jprojects\soma-smart\soma-smart\supabase\migrations\202612160001_admin_access_foundation.sql`

---

## 1) Public table names and columns (VERIFIED)

Verified by `information_schema.columns` (public schema). 8 public tables found.

### `categories` (6 columns)
| Column | Type | Nullable | Default |
|---|---|---:|---|
| id | uuid | NO | `gen_random_uuid()` |
| name | text | NO |  |
| description | text | YES |  |
| icon | text | YES |  |
| is_active | boolean | NO | `true` |
| created_at | timestamptz | NO | `now()` |

### `contact_messages` (7 columns)
| Column | Type | Nullable | Default |
|---|---|---:|---|
| id | uuid | NO | `gen_random_uuid()` |
| full_name | text | NO |  |
| email | text | NO |  |
| subject | text | NO |  |
| message | text | NO |  |
| status | text | NO | `'new'::text` |
| created_at | timestamptz | NO | `now()` |

### `downloads` (3 columns)
| Column | Type | Nullable | Default |
|---|---|---:|---|
| id | uuid | NO | `gen_random_uuid()` |
| resource_id | uuid | NO |  |
| downloaded_at | timestamptz | NO | `now()` |

### `profiles` (5 columns)
| Column | Type | Nullable | Default |
|---|---|---:|---|
| id | uuid | NO |  |
| full_name | text | YES |  |
| role | text | NO | `'student'::text` |
| created_at | timestamptz | NO | `now()` |
| updated_at | timestamptz | NO | `now()` |

### `public_submission_attempts` (4 columns)
| Column | Type | Nullable | Default |
|---|---|---:|---|
| id | bigint (identity) | NO |  |
| purpose | text | NO |  |
| source_hash | bigint | NO |  |
| created_at | timestamptz | NO | `now()` |

### `reports` (6 columns)
| Column | Type | Nullable | Default |
|---|---|---:|---|
| id | uuid | NO | `gen_random_uuid()` |
| resource_id | uuid | NO |  |
| reason | text | NO |  |
| description | text | YES |  |
| status | text | NO | `'open'::text` |
| created_at | timestamptz | NO | `now()` |

### `resources` (20 columns)
| Column | Type | Nullable | Default |
|---|---|---:|---|
| id | uuid | NO | `gen_random_uuid()` |
| title | text | NO |  |
| description | text | YES |  |
| keywords | text[] (ARRAY) | NO | `'{}'::text[]` |
| category_id | uuid | NO |  |
| subject_id | uuid | YES |  |
| academic_level | text | NO |  |
| class_level | text | YES |  |
| academic_year | integer | YES |  |
| author | text | YES |  |
| publisher | text | YES |  |
| cover_image_path | text | YES |  |
| file_path | text | NO |  |
| file_format | text | NO |  |
| file_size | bigint | NO |  |
| status | text | NO | `'draft'::text` |
| download_count | bigint | NO | `0` |
| uploaded_by | uuid | NO |  |
| modified_by | uuid | YES |  |
| created_at | timestamptz | NO | `now()` |
| updated_at | timestamptz | NO | `now()` |

### `subjects` (5 columns)
| Column | Type | Nullable | Default |
|---|---|---:|---|
| id | uuid | NO | `gen_random_uuid()` |
| name | text | NO |  |
| academic_level | text | NO |  |
| is_active | boolean | NO | `true` |
| created_at | timestamptz | NO | `now()` |

**Not present (verified absent from public schema):** no `admin_sessions`, `admin_login_attempts`, `admin_login_lockouts`, or `admin_access_config` tables.

---

## 2) Record counts (VERIFIED, exact SELECT COUNT)

Verified by SELECT-only count queries:

| Table | Exact count |
|---|---:|
| profiles | 0 |
| resources | 0 |
| categories | 11 |
| subjects | 22 |
| downloads | 0 |
| reports | 0 |
| contact_messages | 0 |
| public_submission_attempts | 0 |

(Also consistent with `inspect db table-stats` estimated row counts = 0 for all 8 tables; exact counts above are authoritative.)

---

## 3) Profiles role column (VERIFIED)

- `public.profiles.role` exists.
- Type: `text`, NOT NULL.
- Default: `'student'::text`.
- Constraint: `profiles_role_check` CHECK (`role = ANY (ARRAY['student'::text, 'admin'::text])`).

---

## 4) Administrator profile presence (VERIFIED - role/presence only, no personal data)

- `profiles` row count: **0**.
- Role breakdown (grouped): **no rows** (table empty).
- `EXISTS(SELECT 1 FROM profiles WHERE role='admin')`: **false**.

**Conclusion:** No administrator profile exists on Jerman45 (and no profiles exist at all). No personal/sensitive profile fields were selected or reported.

---

## 5) Foreign keys and unique constraints relevant to resources (VERIFIED)

Verified by `pg_constraint` / `pg_get_constraintdef`.

### Resources foreign keys
| Constraint | Definition |
|---|---|
| `resources_category_id_fkey` | FOREIGN KEY (`category_id`) REFERENCES `categories(id)` ON DELETE RESTRICT |
| `resources_subject_id_fkey` | FOREIGN KEY (`subject_id`) REFERENCES `subjects(id)` ON DELETE SET NULL |
| `resources_uploaded_by_fkey` | FOREIGN KEY (`uploaded_by`) REFERENCES `profiles(id)` ON DELETE RESTRICT |
| `resources_modified_by_fkey` | FOREIGN KEY (`modified_by`) REFERENCES `profiles(id)` ON DELETE SET NULL |

### Resources unique/primary key constraints
| Constraint | Definition |
|---|---|
| `resources_pkey` | PRIMARY KEY (`id`) |
| `resources_file_path_key` | UNIQUE (`file_path`) |

### Related constraints (profiles/categories/subjects) relevant to resource integrity
| Table | Constraint | Definition |
|---|---|---|
| profiles | `profiles_pkey` | PRIMARY KEY (`id`) |
| profiles | `profiles_id_fkey` | FOREIGN KEY (`id`) REFERENCES `auth.users(id)` ON DELETE CASCADE |
| profiles | `profiles_role_check` | CHECK role in (`student`,`admin`) |
| categories | `categories_pkey` | PRIMARY KEY (`id`) |
| categories | `categories_name_key` | UNIQUE (`name`) |
| categories | `categories_name_check` | CHECK name length 1..80 (trimmed) |
| subjects | `subjects_pkey` | PRIMARY KEY (`id`) |
| subjects | `subjects_name_academic_level_key` | UNIQUE (`name`, `academic_level`) |
| subjects | `subjects_academic_level_check` | CHECK academic_level in O/A-Level values |
| resources | `resources_status_check` | CHECK status in (`draft`,`published`) |
| resources | `resources_file_format_check` | CHECK file_format in (`pdf`,`docx`,`pptx`) |
| resources | `resources_file_size_check` | CHECK size > 0 and <= 52428800 |
| resources | `resources_academic_level_check` / `resources_class_level_check` / `resources_check` | academic/class level domain and consistency checks |
| resources | `resources_download_count_check` | CHECK download_count >= 0 |
| resources | `resources_title_check` / `resources_academic_year_check` | title length / year range checks |

(Other table constraints exist and were inspected; the table above highlights resource-relevant integrity constraints.)

---

## 6) Storage bucket names and visibility (VERIFIED)

Verified by SELECT-only query on `storage.buckets` (names/visibility/limits only; no object listing).

| Bucket | Public (visible publicly) | File size limit | Allowed MIME types |
|---|---:|---:|---|
| `covers` | **false** (private) | 5,242,880 bytes (5 MB) | `image/jpeg`, `image/png`, `image/webp` |
| `documents` | **false** (private) | 52,428,800 bytes (50 MB) | `application/pdf`, `application/vnd.openxmlformats-officedocument.wordprocessingml.document`, `application/vnd.openxmlformats-officedocument.presentationml.presentation` |

**Not verified:** storage objects, folder contents, storage RLS/policies on `storage.objects` (not queried).

---

## 7) Remote schema vs existing SOMA SMART migration files (VERIFIED comparison)

### Migration files compared (local)
1. `202611040001_initial_schema.sql` - creates core public tables (profiles/categories/subjects/resources/downloads/reports/contact_messages/public_submission_attempts), constraints/indexes/functions/triggers/RLS policies, storage buckets (`documents`, `covers`) and storage policies, and seeds categories/subjects.
2. `202611080002_material_categories.sql` - inserts 10 material categories (on conflict do nothing).
3. `202612130001_add_literature_in_english_subject.sql` - inserts A-Level subject `literature in English` (on conflict do nothing).
4. `202612160001_admin_access_foundation.sql` - creates `admin_sessions`, `admin_login_attempts`, `admin_login_lockouts`, `admin_access_config`, related indexes/RLS/grants, and `admin_login_attempt`/`admin_login_reset` functions.

### Matches / present on remote
- **Core tables from initial schema present:** profiles, categories, subjects, resources, downloads, reports, contact_messages, public_submission_attempts. (matches migration 1)
- **Core columns match the inspected migration 1 definitions** for these 8 tables (including `profiles.role` with student/admin default/check; resources fields/status/download_count/file_path uniqueness; subject/category/resource constraints).
- **Resource-relevant FK/unique constraints match migration 1:** `resources_category_id_fkey` (RESTRICT), `resources_subject_id_fkey` (SET NULL), `resources_uploaded_by_fkey` (RESTRICT), `resources_modified_by_fkey` (SET NULL), `resources_file_path_key` UNIQUE, `subjects_name_academic_level_key` UNIQUE, `categories_name_key` UNIQUE.
- **RLS enabled on all 8 public tables:** verified true.
- **Public RLS policy names present** match migration 1 names (categories/subjects/resources/profiles/downloads/reports/contact_messages policies observed).
- **Public functions present (from migration 1):** `is_admin`, `handle_new_user`, `set_updated_at`, `set_resource_updated_at`, `validate_resource_subject`, `resources_search_vector`, `record_download`, `search_resource_ids`, `admin_dashboard_stats`, `claim_public_submission`, `submit_resource_report`, `submit_contact_message`, `set_contact_message_status`, `set_admin_profile_name`, `set_profile_role`, `admin_dashboard_stats_v2`.
- **Storage buckets present:** `documents` and `covers` exist with private visibility and limits/MIME types matching migration 1 values.
- **Migration 2 category data appears present:** all 10 migration-2 category names are present on remote (Textbooks, TIE Books, Past Examination Papers, National Examinations, Mock Examinations, Study Notes, Revision Materials, Subject Guides, Educational Documents, Other Learning Resources).

### Differences / gaps (remote vs migrations)
- **Migration 4 (admin access foundation) NOT applied/evident on remote:** missing tables `admin_sessions`, `admin_login_attempts`, `admin_login_lockouts`, `admin_access_config`; missing functions `admin_login_attempt`, `admin_login_reset`.
- **Migration 3 data not present:** subject `literature in English` (Advanced Level (A-Level)) was **not found** in remote `subjects`.
- **Migration 1 triggers not found in public/auth trigger query:** no public triggers returned; no `on_auth_user_created` trigger found on `auth.users` (the trigger query checked `public` and `auth` trigger schemas). Migration 1 defines `profiles_set_updated_at`, `resources_set_updated_at`, `resources_validate_subject` (public) and `on_auth_user_created` (auth.users). **This is a schema drift/risk signal** (especially missing `on_auth_user_created` given profiles count is 0).
- **Remote has an extra category not in migration 2:** `Assignments` exists (remote has 11 categories; migration 2 lists 10). Not a conflict by itself, but indicates data drift from migration-only expectations.
- **Remote subjects count/names do not fully prove migration 1 seed equivalence:** 22 subjects exist; migration 3's expected row is missing. Full seed parity with migration 1 not exhaustively proven.

### Unable to verify from remote (important)
- **Migration history not verified:** no `supabase_migrations.schema_migrations` table was visible via `information_schema.tables` lookup (only `auth.schema_migrations`, `realtime.schema_migrations`, `storage.migrations` were visible). Therefore applied-migration versions cannot be confirmed.
- **Storage object policies / storage.objects RLS not inspected.**
- **Indexes, function bodies, and full RLS policy expressions not fully compared line-by-line** against migration SQL (names/presence/selected definitions were checked).
- **Auth users, auth settings, redirect URLs, JWT settings, secrets presence/values** not inspected.
- **Edge Function deployment state** not re-checked in this inspection (prior audit reported none on Jerman45; this report does not claim current function state beyond that prior evidence).

---

## 8) Risks / readiness notes (factual)

- Jerman45 is **ACTIVE_HEALTHY** but currently has **no profile rows** and **no admin profile** (verified).
- Core schema for the 8 public tables exists, but **admin-access-foundation (migration 4) objects are missing**.
- **Migration 3 subject is missing** and **initial-schema triggers appear missing** (including `on_auth_user_created`) - these are material before relying on auth/profile creation/admin workflows.
- Storage buckets exist (`covers`, `documents`, both private), but object/policy state is unverified.
- Do not treat local migration files as the live DB state; migration history could not be confirmed.

## Confirmation

- No service-role keys, passwords, or authentication tokens were displayed or requested.
- No database records were changed.
- No tables were created or deleted.
- No migrations were executed.
- No RLS/policies were changed.
- No Storage was modified.
- No functions were deployed.
- No project was switched.

**STOP: Read-only inspection complete. Report produced. No modifications or remote writes performed.**
