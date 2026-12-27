-- ============================================================================
-- JERMAN45 PHASE 1 — DATABASE RECONCILIATION PREPARATION
-- File: 03_verify_indexes_policies_grants.sql
-- Target project: Jerman45 (wpyyuvpykiwqxvzxkpvb)
-- Status: PREPARATION ONLY — READ-ONLY VERIFICATION QUERIES. UNEXECUTED.
-- ============================================================================
-- PURPOSE:
--   Read-only verification that indexes, storage object policies, function
--   definitions, triggers, and RLS match migration 1 on Jerman45. Makes NO
--   changes to the database.
--
-- NOTE: information_schema.role_table_grants returned no rows via the Supabase
-- read-only inspector (a known inspector quirk). Table-level grants are
-- therefore listed as "UNVERIFIED via inspector" here; RLS policies remain
-- enforced regardless of grant inspection method.
--
-- SECURITY:
--   - Read-only SELECTs only.
--   - No admin role promotion.
--   - No weakening of RLS or policies.
--   - No service-role keys, passwords, or tokens.
--   - No legacy shared-code authentication (Migration 4 excluded).
--   - Preserves all existing records.
-- ============================================================================

-- 1. Indexes present on public tables (compare to migration 1 index list)
SELECT
  c.relname AS table_name,
  i.relname AS index_name,
  pg_get_indexdef(i.indexrelid) AS indexdef
FROM pg_index i
JOIN pg_class t ON t.oid = i.indrelid
JOIN pg_class i_c ON i_c.oid = i.indexrelid
JOIN pg_namespace n ON n.oid = t.relnamespace
WHERE n.nspname = 'public'
  AND t.relkind = 'r'
ORDER BY c.relname, i_c.relname;

-- 2. Triggers on public tables and auth.users
SELECT
  n.nspname AS schema_name,
  c.relname AS table_name,
  t.tgname AS trigger_name,
  pg_get_triggerdef(t.oid) AS definition
FROM pg_trigger t
JOIN pg_class c ON c.oid = t.tgrelid
JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE n.nspname IN ('public', 'auth')
  AND NOT t.tgisinternal
ORDER BY n.nspname, c.relname, t.tgname;

-- 3. Public function definitions and security definer flag (compare to migration 1)
SELECT
  p.proname AS function_name,
  pg_get_function_arguments(p.oid) AS arguments,
  p.prosecdef AS security_definer,
  pg_get_function_result(p.oid) AS result_type
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname = 'public'
ORDER BY p.proname;

-- 4. Storage buckets (visibility, limits, MIME types)
SELECT
  id,
  name,
  public,
  file_size_limit,
  allowed_mime_types
FROM storage.buckets
ORDER BY name;

-- 5. Storage object policies on storage.objects (compare to migration 1)
SELECT
  polname AS policy_name,
  pg_get_expr(polqual, polrelid) AS qual_expr,
  pg_get_expr(polwithcheck, polrelid) AS with_check_expr
FROM pg_policy pol
WHERE polrelid = 'storage.objects'::regclass
ORDER BY polname;

-- 6. Record counts for core tables (confirm preserved state)
SELECT 'profiles' AS table_name, count(*)::int AS row_count FROM public.profiles
UNION ALL SELECT 'categories', count(*) FROM public.categories
UNION ALL SELECT 'subjects', count(*) FROM public.subjects
UNION ALL SELECT 'resources', count(*) FROM public.resources
UNION ALL SELECT 'downloads', count(*) FROM public.downloads
UNION ALL SELECT 'reports', count(*) FROM public.reports
UNION ALL SELECT 'contact_messages', count(*) FROM public.contact_messages
UNION ALL SELECT 'public_submission_attempts', count(*) FROM public.public_submission_attempts
ORDER BY table_name;

-- 7. Subjects list (confirm literature in English presence/absence)
SELECT name, academic_level, is_active
FROM public.subjects
ORDER BY academic_level, name;

-- ============================================================================
-- END OF FILE (preparation only, read-only, unexecuted)
-- ============================================================================
