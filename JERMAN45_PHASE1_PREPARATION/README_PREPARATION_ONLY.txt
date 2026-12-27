JERMAN45 PHASE 1 — DATABASE RECONCILIATION PREPARATION
======================================================
Target project: Jerman45 (wpyyuvpykiwqxvzxkpvb)
Status: PREPARATION ONLY — all SQL files below are UNEXECUTED.

These files are read-only preparation artifacts. Do NOT execute against
Jerman45 (or any Supabase project) until explicitly authorized.

Contents:
  01_ensure_database_triggers.sql   - Idempotent trigger restoration (defensive)
  02_insert_missing_literature_subject.sql - Idempotent subject insert (needed)
  03_verify_indexes_policies_grants.sql  - Read-only verification queries only

See JERMAN45_PHASE1_DATABASE_RECONCILIATION_PLAN.md for the full plan,
verified facts, unresolved questions, risks, testing, and rollback.

Security restrictions observed:
  - No service-role keys, passwords, or tokens in any file.
  - No administrator role promotion.
  - No weakening of RLS or policies.
  - No destructive table operations.
  - No legacy shared-code authentication (Migration 4 excluded).
