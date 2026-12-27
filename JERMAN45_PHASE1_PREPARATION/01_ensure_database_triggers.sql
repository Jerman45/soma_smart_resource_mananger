-- ============================================================================
-- JERMAN45 PHASE 1 — DATABASE RECONCILIATION PREPARATION
-- File: 01_ensure_database_triggers.sql
-- Target project: Jerman45 (wpyyuvpykiwqxvzxkpvb)
-- Status: PREPARATION ONLY — UNEXECUTED. Do not run without explicit authorization.
-- ============================================================================
-- PURPOSE:
--   Idempotently ensure the core schema triggers required by the SOMA SMART
--   JWT-based backend architecture exist on Jerman45.
--
-- VERIFIED STATE (read-only inspection, all CONFIRMED present on Jerman45):
--   - public.handle_new_user()          -> present, correct body
--   - public.set_updated_at()           -> present, correct body
--   - public.set_resource_updated_at()  -> present, correct body
--   - public.validate_resource_subject()-> present, correct body
--   - profiles_set_updated_at trigger   -> present on public.profiles
--   - resources_set_updated_at trigger  -> present on public.resources
--   - resources_validate_subject trigger-> present on public.resources
--   - on_auth_user_created trigger      -> present on auth.users -> handle_new_user()
--
-- Because every required trigger is already verified present, this script is
-- DEFENSIVE / NO-OP on the current Jerman45 state. It uses IF NOT EXISTS so it
-- will not fail or duplicate objects if re-run. No function definitions are
-- altered (CREATE OR REPLACE is deliberately avoided for trigger functions to
-- avoid changing existing behavior); only missing triggers would be created.
--
-- SECURITY:
--   - No admin role promotion.
--   - No weakening of RLS or policies.
--   - No service-role keys, passwords, or tokens.
--   - No legacy shared-code authentication (Migration 4 excluded).
--   - Preserves all existing records.
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1. profiles_set_updated_at on public.profiles
--    (Migration 1: public.set_updated_at() updates new.updated_at)
-- ----------------------------------------------------------------------------
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_trigger t
    JOIN pg_class c ON c.oid = t.tgrelid
    JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE n.nspname = 'public'
      AND c.relname = 'profiles'
      AND t.tgname = 'profiles_set_updated_at'
      AND NOT t.tgisinternal
  ) THEN
    EXECUTE $f$
      CREATE TRIGGER profiles_set_updated_at
      BEFORE UPDATE ON public.profiles
      FOR EACH ROW
      EXECUTE FUNCTION public.set_updated_at();
    $f$;
  END IF;
END $$;

-- ----------------------------------------------------------------------------
-- 2. resources_set_updated_at on public.resources
--    (Migration 1: public.set_resource_updated_at() updates updated_at and
--     sets modified_by = auth.uid())
-- ----------------------------------------------------------------------------
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_trigger t
    JOIN pg_class c ON c.oid = t.tgrelid
    JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE n.nspname = 'public'
      AND c.relname = 'resources'
      AND t.tgname = 'resources_set_updated_at'
      AND NOT t.tgisinternal
  ) THEN
    EXECUTE $f$
      CREATE TRIGGER resources_set_updated_at
      BEFORE UPDATE ON public.resources
      FOR EACH ROW
      EXECUTE FUNCTION public.set_resource_updated_at();
    $f$;
  END IF;
END $$;

-- ----------------------------------------------------------------------------
-- 3. resources_validate_subject on public.resources
--    (Migration 1: public.validate_resource_subject() enforces subject belongs
--     to the resource academic_level)
-- ----------------------------------------------------------------------------
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_trigger t
    JOIN pg_class c ON c.oid = t.tgrelid
    JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE n.nspname = 'public'
      AND c.relname = 'resources'
      AND t.tgname = 'resources_validate_subject'
      AND NOT t.tgisinternal
  ) THEN
    EXECUTE $f$
      CREATE TRIGGER resources_validate_subject
      BEFORE INSERT OR UPDATE OF subject_id, academic_level
      ON public.resources
      FOR EACH ROW
      EXECUTE FUNCTION public.validate_resource_subject();
    $f$;
  END IF;
END $$;

-- ----------------------------------------------------------------------------
-- 4. on_auth_user_created on auth.users
--    (Migration 1: provisions public.profiles row with default role 'student'
--     for every new Supabase Auth user via public.handle_new_user())
-- ----------------------------------------------------------------------------
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_trigger t
    JOIN pg_class c ON c.oid = t.tgrelid
    JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE n.nspname = 'auth'
      AND c.relname = 'users'
      AND t.tgname = 'on_auth_user_created'
      AND NOT t.tgisinternal
  ) THEN
    EXECUTE $f$
      CREATE TRIGGER on_auth_user_created
      AFTER INSERT ON auth.users
      FOR EACH ROW
      EXECUTE FUNCTION public.handle_new_user();
    $f$;
  END IF;
END $$;

-- ============================================================================
-- END OF FILE (preparation only, unexecuted)
-- ============================================================================
