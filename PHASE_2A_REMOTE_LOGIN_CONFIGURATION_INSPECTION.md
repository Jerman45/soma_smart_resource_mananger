# PHASE 2A — Remote Login Configuration Inspection (Read-Only)
## SOMA SMART Resource Manager

**Date:** 2026-12-20  
**Mode:** Read-only inspection only. No secret values retrieved/printed, no config/env changes, no deploy/redeploy, no login tests, no DB/RLS/storage/admin-role changes, no source changes.

**Supabase staging target:** `xjouxhpmojxpdjbqmstj`

---

## 1) Existing evidence reviewed

- `PHASE_2A_AUTHENTICATED_INTEGRATION_TEST_REPORT.md` — Login FAIL: HTTP 500, error `misconfigured`, no session token returned; subsequent authenticated tests NOT TESTED.
- `PHASE_2A_LOGIN_FAILURE_DIAGNOSIS.md` — Local source maps `misconfigured` to only two admin-login branches (ADMIN_ACCESS_CODE missing/empty; ADMIN_PROFILE_ID missing/empty).
- `PHASE_2A_DEPLOYMENT_EXECUTION_REPORT.md` — 11 Phase 2A functions deployed to staging `xjouxhpmojxpdjbqmstj`; remote inventory ACTIVE, `verify_jwt=false`.

---

## 2) Confirmed remote project identity

- Supabase CLI: 3.7.0 (`npx`).
- Read-only command targeted explicitly: `supabase secrets list --remote=xjouxhpmojxpdjbqmstj --output-format json` (names extracted only; no values/digests recorded/printed).
- Prior authorized remote commands in this session also targeted/confirmed `xjouxhpmojxpdjbqmstj` (SOMA SMART STAGING).
- **Confirmed project reference:** `xjouxhpmojxpdjbqmstj` — **PASS**.

---

## 3) Names-only secret presence table (NO VALUES)

**Method:** Supported names-only listing via Supabase CLI 3.7.0 `secrets list` with explicit `--remote=xjouxhpmojxpdjbqmstj`. Only secret names were extracted; values/digests were not retrieved, printed, passed to variables, or saved.

| Secret name | Presence |
|---|---|
| `ADMIN_ACCESS_CODE` | **PRESENT** |
| `ADMIN_PROFILE_ID` | **ABSENT** |
| `SUPABASE_URL` | **PRESENT** |
| `SUPABASE_SERVICE_ROLE_KEY` | **PRESENT** |
| `ALLOWED_ORIGIN` | **PRESENT** |

**Other secret names observed by presence only (not requested):** `SUPABASE_ANON_KEY`, `SUPABASE_DB_URL`, `SUPABASE_JWKS`, `SUPABASE_PUBLISHABLE_KEYS`, `SUPABASE_SECRET_KEYS`.

---

## 4) Safe function log metadata

| Check | Result |
|---|---|
| Supabase CLI 3.7.0 function log command available | **FAIL / UNAVAILABLE** (`supabase functions --help` shows no logs subcommand; available subcommands: list/delete/download/deploy/new/serve) |
| Safe log metadata collected (timestamp/function/error code/request ID) | **UNKNOWN** (no safe CLI log source available) |
| Request/response bodies, headers, auth/cookies, access codes, tokens, env values, personal data collected | **NONE** |

No new logging enabled. No log settings changed.

---

## 5) Evidence comparison with local source

### Local source evidence
- `supabase/functions/admin-login/index.ts:59` — reads `ADMIN_ACCESS_CODE`; if missing/empty returns `errorResponse(500, "misconfigured", headers)`.
- `supabase/functions/admin-login/index.ts:82` — reads `ADMIN_PROFILE_ID`; if missing/empty returns `errorResponse(500, "misconfigured", headers)`.
- `supabase/functions/_shared/db.ts:10` — throws `Error("SUPABASE_URL / SERVICE_ROLE_KEY missing")` if `SUPABASE_URL` or `SUPABASE_SERVICE_ROLE_KEY` missing (different failure mode than JSON `misconfigured`).

### Comparison

| Possible cause | Evidence | Assessment |
|---|---|---|
| Missing `ADMIN_ACCESS_CODE` | Line 59 would return 500 `misconfigured`. Secret-name presence shows `ADMIN_ACCESS_CODE` is PRESENT. | **Not supported** by presence evidence |
| Missing `ADMIN_PROFILE_ID` | Line 82 would return 500 `misconfigured`. Secret-name presence shows `ADMIN_PROFILE_ID` is ABSENT. | **Supported** |
| Missing `SUPABASE_URL` / `SUPABASE_SERVICE_ROLE_KEY` | `_shared/db.ts:10` would throw different error, not JSON `misconfigured`. Both names PRESENT. Prior deployed `admin-session`/`admin-resource-list` smoke tests returned proper 401 JSON responses. | **Not supported** |
| Other runtime problem | No log metadata available; could not be fully ruled out. But absent `ADMIN_PROFILE_ID` already explains the exact observed `misconfigured` response. | **UNKNOWN / secondary** |

---

## 6) Unknowns and limitations

- Secret values were not inspected (by design). Presence does not prove correctness of values.
- Function runtime logs unavailable via CLI 3.7.0; no timestamp/request-ID correlation for the exact failing request.
- Presence listing cannot prove runtime injection into a specific function instance beyond normal Supabase secret behavior.
- No login retry performed.

---

## 7) Evidence-based diagnosis

**Supported diagnosis:** `ADMIN_PROFILE_ID` secret name is **ABSENT** on staging project `xjouxhpmojxpdjbqmstj`. This matches the `admin-login` `misconfigured` branch at `admin-login/index.ts:82`.

**Not supported:** Missing `ADMIN_ACCESS_CODE` (name is PRESENT). Missing `SUPABASE_URL`/`SUPABASE_SERVICE_ROLE_KEY` (names PRESENT; failure mode would differ).

**Final diagnosis status:** **ROOT CAUSE IDENTIFIED (CONFIGURATION PRESENCE): `ADMIN_PROFILE_ID` ABSENT.**

---

## 8) Recommended next action (no corrective action authorized/performed)

- Under separate authorized change control, restore/set `ADMIN_PROFILE_ID` via secure Supabase secrets process (value handled outside chat/logs; never printed).
- After name-presence is confirmed, rerun the controlled authenticated integration test.
- No code change indicated.

**No corrective action performed.**