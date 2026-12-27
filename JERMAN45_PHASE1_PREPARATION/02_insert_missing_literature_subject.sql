-- ============================================================================
-- JERMAN45 PHASE 1 — DATABASE RECONCILIATION PREPARATION
-- File: 02_insert_missing_literature_subject.sql
-- Target project: Jerman45 (wpyyuvpykiwqxvzxkpvb)
-- Status: PREPARATION ONLY — UNEXECUTED. Do not run without explicit authorization.
-- ============================================================================
-- PURPOSE:
--   Insert the missing A-Level subject 'literature in English' required by
--   migration 202612130001_add_literature_in_english_subject.sql, if still
--   absent from public.subjects on Jerman45.
--
-- VERIFIED STATE (read-only inspection):
--   - public.subjects has 22 rows on Jerman45.
--   - 'literature in English' / 'Advanced Level (A-Level)' is ABSENT.
--   - All other migration-1 and migration-3 subjects are present.
--   - unique (name, academic_level) constraint exists: subjects_name_academic_level_key
--
-- Because the row is confirmed absent, this script performs ONE idempotent
-- insert using ON CONFLICT (name, academic_level) DO NOTHING. Re-running is
-- safe. No existing records are modified or deleted.
--
-- SECURITY:
--   - No admin role promotion.
--   - No weakening of RLS or policies.
--   - No service-role keys, passwords, or tokens.
--   - No legacy shared-code authentication (Migration 4 excluded).
--   - Preserves all existing records.
-- ============================================================================

INSERT INTO public.subjects (name, academic_level)
VALUES ('literature in English', 'Advanced Level (A-Level)')
ON CONFLICT (name, academic_level) DO NOTHING;

-- ============================================================================
-- END OF FILE (preparation only, unexecuted)
-- ============================================================================
