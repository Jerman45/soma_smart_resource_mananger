# PHASE 2A — Staging Readiness Assessment
## SOMA SMART Resource Manager (read-only assessment)

**Mode:** STRICT READ-ONLY. No deploy, no migrations, no remote Supabase operations, no project linking changes, no DB/RLS/Storage changes, no secret reads/prints/requests/modifications, no source/config changes, no Phase 2B.  
**Date:** 2026-12-20 (local workspace date)

---

## 1) Confirmed local project reference

- Local Supabase CLI metadata file: `D:\jprojects\soma-smart\soma-smart\supabase\.temp\project-ref`
- Confirmed local linked/reference value: `xjouxhpmojxpdjbqmstj`
- Local Supabase config: `D:\jprojects\soma-smart\soma-smart\supabase\config.jsonc` (`project_id: "soma-smart"`, DB major version 17)
- No `supabase/config.toml` found; project uses `config.jsonc`.

**Evidence limitation:** This confirms local metadata only. No remote Supabase operation was performed to confirm the remote project identity or deployment state.

---

## 2) Expected versus actual staging project reference

| Item | Value |
|---|---|
| Expected staging project reference (from previous project records) | `xjouxhpmojxpdjbqmstj` |
| Actual local `.temp/project-ref` | `xjouxhpmojxpdjbqmstj` |
| Match | **YES (local metadata matches expected)** |

**Discrepancy:** None found in local metadata.  
**Remaining uncertainty:** Remote project linkage/deployed state not verified (read-only/no remote ops).

---

## 3) Complete list of functions requiring deployment

### Phase 2A-involved local Edge Functions (all under `supabase/functions/`)

| Function | Status | Deploy required for Phase 2A | Notes |
|---|---|---:|---|
| `admin-dashboard` | Modified (tracked) | Yes | Origin gate update. |
| `admin-login` | Modified (tracked) | Yes | Origin gate + H1 correction (browser JSON omits `session_token`; native no-Origin gets token after successful auth). |
| `admin-logout` | Modified (tracked) | Yes | Origin gate update. |
| `admin-messages` | Modified (tracked) | Yes | Origin gate update. |
| `admin-profiles` | Modified (tracked) | Yes | Origin gate update. |
| `admin-reports` | Modified (tracked) | Yes | Origin gate update. |
| `admin-resource` | Modified (tracked) | Yes | Origin gate update. |
| `admin-session` | Modified (tracked) | Yes | Origin gate update. |
| `admin-taxonomy` | Modified (tracked) | Yes | Origin gate update. |
| `admin-upload` | Modified (tracked) | Yes | Origin gate update. |
| `admin-resource-list` | **New (untracked)** | Yes | New admin-only resource listing endpoint (M3/M4 corrections applied). |

### Shared modules (bundled with function deployments; not deployed as standalone functions)
| File | Status | Notes |
|---|---|---|
| `_shared/cors.ts` | Modified (tracked) | Core origin/CORS gate used by all admin functions. Must be included when deploying functions. |
| `_shared/session.ts` | Unchanged | Session extraction/validation. |
| `_shared/db.ts` | Unchanged | Service-role client factory. |
| `_shared/util.ts` | Unchanged | Helpers. |
| `_shared/ratelimit.ts` | Unchanged | Rate-limit helper. |

### Not to deploy (tests/docs)
- `_shared/cors_test.ts` (untracked, local Deno test)
- `_shared/util_test.ts` (untracked, local Deno test)
- `_shared/session_test.ts` (untracked, local Deno test)

### Other changed tracked file (not an Edge Function)
- `deno.lock` (modified tracked) — likely updated by local Deno test execution; review before commit/deploy workflow but not an Edge Function deployment artifact.

---

## 4) Required environment configuration (names only; no values)

### Runtime/config names referenced by Phase 2A functions
| Name | Purpose | Required |
|---|---|---:|
| `ALLOWED_ORIGIN` | Exact trusted browser origin allowlist (comma-separated). Missing Origin handled as native transport (not auth). | Yes (production/staging should be explicitly set) |
| `ADMIN_ACCESS_CODE` | Server-side admin access-code verification (login). | Yes |
| `ADMIN_PROFILE_ID` | Single-admin profile binding for session creation. | Yes |
| `SUPABASE_URL` | Supabase project URL for service-role client. | Yes (standard runtime) |
| `SUPABASE_SERVICE_ROLE_KEY` | Service-role key for server-side Edge Function DB/storage operations. | Yes (standard runtime secret) |

**No secret values were read, printed, requested, or modified.**

---

## 5) Deployment sequence (proposed; DO NOT EXECUTE without explicit authorization)

1. **Pre-deploy authorization gate**
   - Obtain explicit user authorization for staging deployment.
   - Confirm target is staging project ref `xjouxhpmojxpdjbqmstj` in the deployment command/context (operator action outside this read-only assessment).
2. **Pre-deploy code/state checks**
   - Ensure working tree intended changes are reviewed (note `deno.lock` modified and Phase 2A files untracked/modified).
   - Confirm no unrelated files are deployed.
3. **Deploy shared-dependent admin functions (staging)**
   - Deploy all modified admin functions: `admin-dashboard`, `admin-login`, `admin-logout`, `admin-messages`, `admin-profiles`, `admin-reports`, `admin-resource`, `admin-session`, `admin-taxonomy`, `admin-upload`.
   - Deploy new function: `admin-resource-list`.
   - (Shared `_shared/*` code is bundled with each function; no separate shared deploy.)
4. **Post-deploy staging smoke tests (required)**
   - Trusted browser login: cookie set, JSON has no `session_token`.
   - Native no-Origin login (authorized test only): returns `session_token` after successful auth.
   - Missing Origin + missing/invalid auth to protected endpoint: rejected (401).
   - Untrusted browser `Origin`: 403 `origin_not_allowed`.
   - Bearer session validation (`admin-session`) works.
   - Logout revokes session and clears cookie.
   - `admin-resource-list` returns admin data only when authenticated; includes unpublished resources for admin; public website remains unaffected.
5. **Post-deploy decision**
   - Only after smoke tests pass: consider Phase 2B authorization planning (no Phase 2B started).

---

## 6) Rollback strategy

- **Primary rollback:** Redeploy previous known-good Edge Function source versions for the 10 modified functions and remove/disable use of `admin-resource-list` (or redeploy previous state as applicable).
- **Scope of rollback:** Edge Functions only (no DB/RLS/storage/schema changes were made in Phase 2A).
- **Data/schema rollback:** Not required for Phase 2A (no migrations, no table/RLS/storage policy changes).
- **Session impact:** Existing sessions remain governed by server-side session table rules; if rollback removes native token JSON behavior, native clients would lose new login contract but browser cookie flow remains.
- **Operational prerequisite:** Keep previous deployed function revisions/source available before deployment.

---

## 7) Risks and blockers

### Risks
- **Local-vs-remote drift:** local ref matches expected staging, but remote deployed function state was not verified.
- **Uncommitted changes:** Phase 2A code/tests are modified/untracked in the website repo; accidental omission is possible if deploy is done from wrong state.
- **`deno.lock` modified:** tracked change not directly related to runtime function logic; should be reviewed before commit/deploy workflow.
- **Native/browser contract change:** H1 corrected behavior must be smoke-tested on staging (browser JSON must not contain `session_token`; native must).
- **No live integration tests run:** only local Deno unit tests passed.

### Blockers (for "ready to deploy now")
- No explicit user authorization to deploy.
- Staging smoke tests not yet executed (pending; require deployed staging functions).
- Remote staging target/deployed revision not confirmed by remote check (forbidden in this assessment).

---

## 8) Deno test results / final verification report status

- Local Deno unit tests (reported and recorded): **25 passed, 0 failed**.
  - `deno test --allow-env supabase/functions/_shared/cors_test.ts` — 9 passed, 0 failed
  - `deno test --allow-env supabase/functions/_shared/util_test.ts` — 6 passed, 0 failed
  - `deno test --allow-env supabase/functions/_shared/session_test.ts` — 10 passed, 0 failed
- Final verification report present: `D:\jprojects\soma_smart_resource_mananger\PHASE_2A_FINAL_CODE_VERIFICATION.md` (PASS WITH CONDITIONS; staging smoke tests pending).

---

## 9) Final decision

**READY FOR AUTHORIZATION**

**Meaning:** Local Phase 2A code review, security corrections, and local unit tests are in place, and local project-ref metadata matches the expected staging project (`xjouxhpmojxpdjbqmstj`). However, this is **not** approval to deploy and **not** deployment readiness by itself. Staging deployment may be authorized only with explicit user approval, followed by mandatory staging smoke tests. No remote operations were performed.