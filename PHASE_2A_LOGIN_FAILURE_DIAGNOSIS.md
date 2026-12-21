# PHASE 2A — Login Failure Diagnosis (Read-Only)
## SOMA SMART Resource Manager (Staging)

**Date:** 2026-12-20  
**Mode:** Read-only investigation. No redeploy, no secret/env changes, no DB changes, no login retry, no source changes.

**Observed failure (from `PHASE_2A_AUTHENTICATED_INTEGRATION_TEST_REPORT.md`):**
- Login: **FAIL** — HTTP 500, error `misconfigured`
- No session token returned
- Subsequent authenticated tests skipped

---

## 1) Exact failure location in local source

The `misconfigured` JSON error is produced only by `admin-login`:

| File | Line | Condition | Code |
|---|---:|---|---|
| `supabase/functions/admin-login/index.ts` | 59 | `ADMIN_ACCESS_CODE` env var is missing/empty | `const expected = Deno.env.get("ADMIN_ACCESS_CODE"); if (!expected) return errorResponse(500, "misconfigured", headers);` |
| `supabase/functions/admin-login/index.ts` | 82 | `ADMIN_PROFILE_ID` env var is missing/empty | `const adminProfileId = Deno.env.get("ADMIN_PROFILE_ID"); if (!adminProfileId) return errorResponse(500, "misconfigured", headers);` |

No other function returns `misconfigured` (confirmed by source search).

### Relevant execution path (`admin-login/index.ts`)
1. Lines 18-24: origin gate + method check.
2. Line 26: compute client IP hash.
3. Lines 28-35: parse JSON body, require `code`.
4. Line 37: `makeServiceClient()` (throws if `SUPABASE_URL` / `SUPABASE_SERVICE_ROLE_KEY` missing).
5. Lines 40-55: DB lockout check / stale lock cleanup.
6. **Line 58-59:** reads `ADMIN_ACCESS_CODE`; if missing => **500 `misconfigured`** (before code compare, before attempt recording).
7. Line 60: constant-time code compare.
8. Lines 63-76: records real outcome via `admin_login_attempt` RPC; may return 429 or 500 `server_error`.
9. Line 76: invalid code => 401 `invalid_code`.
10. Line 79: reset rate limit.
11. **Line 81-82:** reads `ADMIN_PROFILE_ID`; if missing => **500 `misconfigured`** (after successful code verification + reset).
12. Lines 84-105: load config, create session row.
13. Lines 107-129: return success (cookie + native token JSON for no-Origin).

---

## 2) Required environment variable names (names only; values not retrieved/printed)

| Variable name | Used by | Missing effect |
|---|---|---|
| `ADMIN_ACCESS_CODE` | `admin-login` (line 58) | Returns 500 `misconfigured` at line 59 |
| `ADMIN_PROFILE_ID` | `admin-login` (line 81) | Returns 500 `misconfigured` at line 82 |
| `SUPABASE_URL` | `_shared/db.ts` (line 8) | `makeServiceClient()` throws `"SUPABASE_URL / SERVICE_ROLE_KEY missing"` (would not produce JSON `misconfigured`) |
| `SUPABASE_SERVICE_ROLE_KEY` | `_shared/db.ts` (line 9) | Same throw as above |
| `ALLOWED_ORIGIN` | `_shared/cors.ts` | Not required for function to run; controls browser origin allowlist |

---

## 3) Possible causes, ranked by evidence

| Rank | Cause | Evidence | Confidence |
|---:|---|---|---|
| 1 | `ADMIN_ACCESS_CODE` is missing/empty in staging Edge Function environment for `admin-login` (or not available to the deployed function) | Exact match: line 59 returns JSON 500 `misconfigured`; failure occurs before code comparison and before attempt recording. Also consistent with "no session token returned". | **Likely** |
| 2 | `ADMIN_PROFILE_ID` is missing/empty in staging Edge Function environment | Exact match: line 82 returns JSON 500 `misconfigured`; but this path occurs only after successful code verification and rate-limit reset. Cannot be distinguished externally. | **Possible** |
| 3 | Env var present in project secrets but not available to deployed function runtime (deployment/config mismatch) | Deployment was function code only; no secrets/env changes performed. Supabase secrets are normally project-scoped, but runtime availability cannot be confirmed without authorized inspection. | **Possible** |
| 4 | `SUPABASE_URL` / `SUPABASE_SERVICE_ROLE_KEY` missing | Would cause `makeServiceClient()` throw (line 10 in `db.ts`), not JSON `misconfigured`. Also other deployed admin functions (`admin-session`, `admin-resource-list`) returned expected 401 JSON responses during smoke tests, indicating service client/DB path worked for those requests. | **Unlikely** (contradicted) |
| 5 | Database/network/runtime failure unrelated to config | Would produce different errors (`server_error`, thrown exception, or DB error path), not the explicit `misconfigured` branch. | **Unlikely** (contradicted) |

---

## 4) What can be confirmed locally

- The only local code paths returning JSON 500 `misconfigured` are `admin-login/index.ts` lines 59 and 82.
- Line 59 = missing `ADMIN_ACCESS_CODE`; line 82 = missing `ADMIN_PROFILE_ID`.
- `SUPABASE_URL`/`SUPABASE_SERVICE_ROLE_KEY` missing would throw a different error (not JSON `misconfigured`).
- Deployed staging admin endpoints that reached DB-backed auth validation (`admin-session`, `admin-resource-list`) returned proper 401 JSON responses in prior smoke tests, indicating Supabase URL/service-role runtime access was functioning for those functions.
- No source change or redeploy was performed after the deployment execution report.

---

## 5) What requires separate authorized read-only staging inspection

- Confirm whether `ADMIN_ACCESS_CODE` and `ADMIN_PROFILE_ID` secrets/env vars are configured for the staging project/functions (names/presence only; never values).
- Confirm whether the deployed `admin-login` function runtime has access to those variables.
- If needed, inspect function logs for the specific 500 event timestamp (authorized, no secret values) to distinguish line 59 vs 82.
- Confirm no recent secret/env changes were made outside this workflow.

---

## 6) Safest recommended corrective action

1. **No code change first.** Perform an authorized read-only staging secrets/config presence check (names only) for `ADMIN_ACCESS_CODE` and `ADMIN_PROFILE_ID` on project `xjouxhpmojxpdjbqmstj`.
2. If either is missing, restore/configure it through the normal authorized Supabase secrets process (values handled outside chat/logs).
3. After configuration is confirmed (not values), rerun the same controlled authenticated integration test.
4. If both are present, obtain authorized function-log evidence for the failing request to determine which branch triggered.

---

## 7) Is a code change actually necessary?

**No code change indicated by current evidence.**

The local implementation correctly validates required config and returns a safe 500 `misconfigured` when required admin login configuration is absent. The failure is consistent with staging environment configuration/secrets availability, not a Phase 2A code defect.

---

## Final status

**LIKELY CAUSE IDENTIFIED — REMOTE VERIFICATION REQUIRED**

Most likely: `ADMIN_ACCESS_CODE` (or less likely `ADMIN_PROFILE_ID`) is missing/unavailable to staging `admin-login` runtime. Remote presence/log verification (authorized, read-only, names/log metadata only) is required to confirm which variable/branch.