# PHASE 2A — Staging Configuration Inspection Report (Read-Only)
## SOMA SMART Resource Manager

**Date:** 2026-12-20  
**Mode:** Read-only inspection only. No config changes, no secret value retrieval/printing, no redeploy, no login retry, no DB/RLS/storage/admin-role changes.

**Staging project (explicit target):** `xjouxhpmojxpdjbqmstj` (SOMA SMART STAGING)

---

## 1) Existing evidence reviewed

- `PHASE_2A_AUTHENTICATED_INTEGRATION_TEST_REPORT.md` — login FAIL (HTTP 500, error `misconfigured`, no session token), subsequent tests NOT TESTED.
- `PHASE_2A_LOGIN_FAILURE_DIAGNOSIS.md` — local code shows only two `misconfigured` branches in `admin-login/index.ts`: line 59 (`ADMIN_ACCESS_CODE` missing/empty) and line 82 (`ADMIN_PROFILE_ID` missing/empty).
- `PHASE_2A_DEPLOYMENT_EXECUTION_REPORT.md` — 11 Phase 2A functions deployed to staging `xjouxhpmojxpdjbqmstj`; remote inventory verified ACTIVE, `verify_jwt=false`.

---

## 2) Remote project identity confirmation

- Command used (read-only): `npx -y supabase@3.7.0 secrets list --remote=xjouxhpmojxpdjbqmstj --output-format json` (names extracted only; no values/digests recorded).
- CLI target confirmation from prior authorized commands in this session context: project `xjouxhpmojxpdjbqmstj` (SOMA SMART STAGING).
- **Project identity:** CONFIRMED as `xjouxhpmojxpdjbqmstj`.

---

## 3) Secret names/presence (names only; NO VALUES)

Method: `supabase secrets list --remote=xjouxhpmojxpdjbqmstj --output-format json` (Supabase CLI 3.7.0). Only secret **names** were extracted; values/digests were not printed or recorded.

| Secret name (requested) | Presence |
|---|---|
| `ADMIN_ACCESS_CODE` | **PRESENT** |
| `ADMIN_PROFILE_ID` | **ABSENT** |
| `SUPABASE_URL` | **PRESENT** |
| `SUPABASE_SERVICE_ROLE_KEY` | **PRESENT** |
| `ALLOWED_ORIGIN` | **PRESENT** |

**Other secret names observed (presence only, not requested):** `SUPABASE_ANON_KEY`, `SUPABASE_DB_URL`, `SUPABASE_JWKS`, `SUPABASE_PUBLISHABLE_KEYS`, `SUPABASE_SECRET_KEYS`.

---

## 4) Safe function log metadata

- **Unavailable via Supabase CLI 3.7.0.** `supabase functions --help` shows no logs subcommand (available: list/delete/download/deploy/new/serve).
- No alternative log retrieval was attempted (to avoid exposing sensitive request/response/body/header/token data).
- Log metadata (timestamp/function/safe error/request ID) could not be collected.

---

## 5) Evidence comparison with diagnosis

| Evidence | Observation |
|---|---|
| Login failure | HTTP 500 JSON `{"error":"misconfigured"}` |
| Local code branch at line 59 | Requires missing/empty `ADMIN_ACCESS_CODE` => returns `misconfigured` |
| Local code branch at line 82 | Requires missing/empty `ADMIN_PROFILE_ID` => returns `misconfigured` |
| Secret presence (names only) | `ADMIN_ACCESS_CODE` = PRESENT; `ADMIN_PROFILE_ID` = ABSENT |
| Other required names | `SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY`, `ALLOWED_ORIGIN` = PRESENT |

**Conclusion:** The missing `ADMIN_PROFILE_ID` secret name is the concrete configuration gap that matches the `admin-login` `misconfigured` branch at `supabase/functions/admin-login/index.ts:82`. `ADMIN_ACCESS_CODE` is present, so the line 59 branch is not supported by the secret-presence evidence.

**Important boundary:** This inspection confirms secret-name presence only (not values, not runtime injection beyond presence metadata). No secret values were retrieved or printed.

---

## 6) Safest recommended corrective action (no changes performed)

1. Under separate authorized change control, set/restore `ADMIN_PROFILE_ID` for staging project `xjouxhpmojxpdjbqmstj` using the approved secure secrets process (value handled outside chat/logs).
2. Do not print or paste the value into chat.
3. After configuration is confirmed (name presence only), rerun the controlled authenticated integration test.
4. No code change is indicated.

---

## Final status

**ROOT CAUSE IDENTIFIED (CONFIGURATION): `ADMIN_PROFILE_ID` secret name is ABSENT on staging (`xjouxhpmojxpdjbqmstj`), matching `admin-login` misconfigured branch (line 82).** 

Read-only inspection only; no configuration changed.