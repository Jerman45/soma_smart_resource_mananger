# PHASE 2A — Final Deployment Authorization Review
## SOMA SMART Resource Manager (READ-ONLY review; NO DEPLOY)

**Mode:** Read-only review only. No deploy, no restore, no download, no remote function listing, no configuration changes, no secret access, no source code modification, no Phase 2B.  
**Date:** 2026-12-20

**Inputs reviewed (local artifacts):**
- `D:\jprojects\soma_smart_resource_mananger\PHASE_2A_DEPLOYMENT_AND_ROLLBACK_PLAN.md`
- `D:\jprojects\soma_smart_resource_mananger\PHASE_2A_STAGING_BACKUP_REPORT.md`
- `D:\jprojects\soma_smart_resource_mananger\PHASE_2A_FINAL_CODE_VERIFICATION.md`
- Local source: `D:\jprojects\soma-smart\soma-smart\supabase\functions\`
- Backup: `D:\jprojects\soma-smart-staging-backup\20261220_phase2a_predeploy\`

**Expected staging project ref:** `xjouxhpmojxpdjbqmstj`

---

## 1) Verified facts vs assumptions

| Item | Classification | Evidence / note |
|---|---|---|
| Remote project identity previously confirmed as SOMA SMART STAGING (`xjouxhpmojxpdjbqmstj`) | Verified fact (from prior authorized read-only inspection) | Recorded in staging backup report; explicit `--remote=xjouxhpmojxpdjbqmstj` used. |
| 10 admin functions deployed remotely, all ACTIVE, all `verify_jwt:false` | Verified fact (prior inspection) | Backup report inventory from `functions list --remote=xjouxhpmojxpdjbqmstj`. |
| `admin-resource-list` not deployed remotely | Verified fact (prior inspection) | Backup report. |
| Backup contains original source of 10 deployed functions + shared files, hashed | Verified fact | Backup dir + hash manifest. |
| Local Phase 2A source contains 11 admin function folders + modified `_shared/cors.ts` | Verified fact | Local `supabase/functions` listing/status. |
| Deno unit tests 25 passed, 0 failed | Verified fact (user-reported/local recorded) | Final code verification report. |
| CLI 3.7.0 supports `--remote`, `--no-verify-jwt`, `functions list/download`, `--use-api`; `--prune` deletes remote functions | User-supplied verified CLI finding | Deployment plan. |
| Deploy commands below are syntactically compatible with CLI 3.7.0 | Assumption (high confidence) | Based on user-supplied CLI 3.7.0 help; not executed in this environment. |
| `admin-resource-list` should be deployed with `--no-verify-jwt` | Assumption (strong) | All 10 existing functions are `verify_jwt:false`; new function uses same custom admin-session auth model. |
| `--use-api` is required for deploy | Assumption: not required | It was used for download; deploy help indicated availability but not requirement. Consistency is optional. |
| Remote secrets/env config remain correctly set | Assumption / unverified | No secret access performed. |

---

## 2) Verification checklist (requested)

1. **All 10 existing remote functions have matching local Phase 2A implementations.** — **VERIFIED LOCALLY (source present/reviewed).** Local repo contains Phase 2A-modified implementations for: `admin-dashboard`, `admin-login`, `admin-logout`, `admin-messages`, `admin-profiles`, `admin-reports`, `admin-resource`, `admin-session`, `admin-taxonomy`, `admin-upload`. Prior code review/security corrections/unit tests passed locally. Not byte-compared to remote deployed bundles beyond backup/metadata.
2. **New `admin-resource-list` function is included.** — **YES.** `supabase/functions/admin-resource-list/index.ts` exists locally.
3. **Backup contains original source of all 10 currently deployed functions.** — **YES.** Backup has all 10 function `index.ts` files plus `_shared/cors.ts`, `db.ts`, `session.ts`, `util.ts`; hashes recorded.
4. **All 11 deployment commands explicitly specify `--remote=xjouxhpmojxpdjbqmstj`.** — **YES** (see section 3).
5. **All 11 commands explicitly preserve `--no-verify-jwt`.** — **YES** (see section 3). This preserves the verified remote `verify_jwt:false` state for the 10 existing functions and applies the same intended setting to `admin-resource-list`.
6. **No command uses `--prune`.** — **YES.** No `--prune` appears.
7. **Deployment commands compatible with Supabase CLI 3.7.0.** — **ASSUMED (high confidence).** Uses verified `deploy <name> --remote=<ref>` syntax and `--no-verify-jwt` flag.
8. **Should `--use-api` be used consistently?** — **OPTIONAL, recommend consistency only if chosen.** `--use-api` was used for download (server-side unbundling, no Docker). Deploy may also support it per CLI 3.7.0; not required. If used, apply consistently to all 11 deploy commands and all rollback deploy commands. Do not mix without reason. Default plan below omits `--use-api` for simplicity; an equivalent `--use-api` variant is noted.
9. **Exact deployment order and dependencies.** — **CONFIRMED** (section 5). Shared `_shared/cors.ts` is bundled into each function deploy; no separate shared deploy.
10. **Rollback commands restore 10 original functions from separate backup and do not accidentally deploy the new function.** — **YES** (section 4). Rollback commands deploy only the 10 original functions, run with `--workdir` pointing to backup dir, include `--remote` and `--no-verify-jwt`, and exclude `admin-resource-list`.
11. **Configuration/secrets/remote metadata not restorable from source backup.** — **IDENTIFIED** (section 7).
12. **Public student website frontend remains outside deployment scope.** — **CONFIRMED.** Commands deploy only Edge Functions; no frontend build/deploy, no website source changes.

---

## 3) Deployment scope and exact 11 commands (NOT EXECUTED)

### Scope
- **Remote target (explicit):** `xjouxhpmojxpdjbqmstj` (SOMA SMART STAGING)
- **Deploy:** 10 modified admin functions + 1 new `admin-resource-list` = **11 functions**
- **Include shared dependency:** `_shared/*` bundled automatically by CLI
- **Do not deploy:** `_shared/*_test.ts`, website frontend, migrations, DB/RLS/Storage/secrets changes
- **Do not use:** `--prune`

### Exact deployment commands (PowerShell, NOT EXECUTED)

```powershell
# PREPARED ONLY — DO NOT EXECUTE
# Run from: D:\jprojects\soma-smart\soma-smart
# Target: SOMA SMART STAGING (xjouxhpmojxpdjbqmstj)

supabase functions deploy admin-session --remote=xjouxhpmojxpdjbqmstj --no-verify-jwt
supabase functions deploy admin-logout --remote=xjouxhpmojxpdjbqmstj --no-verify-jwt
supabase functions deploy admin-login --remote=xjouxhpmojxpdjbqmstj --no-verify-jwt
supabase functions deploy admin-dashboard --remote=xjouxhpmojxpdjbqmstj --no-verify-jwt
supabase functions deploy admin-resource-list --remote=xjouxhpmojxpdjbqmstj --no-verify-jwt
supabase functions deploy admin-resource --remote=xjouxhpmojxpdjbqmstj --no-verify-jwt
supabase functions deploy admin-upload --remote=xjouxhpmojxpdjbqmstj --no-verify-jwt
supabase functions deploy admin-taxonomy --remote=xjouxhpmojxpdjbqmstj --no-verify-jwt
supabase functions deploy admin-reports --remote=xjouxhpmojxpdjbqmstj --no-verify-jwt
supabase functions deploy admin-messages --remote=xjouxhpmojxpdjbqmstj --no-verify-jwt
supabase functions deploy admin-profiles --remote=xjouxhpmojxpdjbqmstj --no-verify-jwt
```

**Optional consistent variant (only if operator chooses):** append `--use-api` to every command above (and to every rollback command). Do not mix.

---

## 4) Rollback commands (NOT EXECUTED)

**Purpose:** Restore original source for the 10 previously deployed functions from the separate backup.  
**Does NOT deploy:** `admin-resource-list`.  
**Uses backup workdir:** `D:\jprojects\soma-smart-staging-backup\20261220_phase2a_predeploy` (contains `supabase/functions` backup source).

```powershell
# PREPARED ONLY — DO NOT EXECUTE
# Rollback: redeploy ORIGINAL backed-up source for the 10 existing functions only.
# Run from: D:\jprojects\soma-smart-staging-backup\20261220_phase2a_predeploy

supabase functions deploy admin-session --remote=xjouxhpmojxpdjbqmstj --no-verify-jwt --workdir "D:\jprojects\soma-smart-staging-backup\20261220_phase2a_predeploy"
supabase functions deploy admin-logout --remote=xjouxhpmojxpdjbqmstj --no-verify-jwt --workdir "D:\jprojects\soma-smart-staging-backup\20261220_phase2a_predeploy"
supabase functions deploy admin-login --remote=xjouxhpmojxpdjbqmstj --no-verify-jwt --workdir "D:\jprojects\soma-smart-staging-backup\20261220_phase2a_predeploy"
supabase functions deploy admin-dashboard --remote=xjouxhpmojxpdjbqmstj --no-verify-jwt --workdir "D:\jprojects\soma-smart-staging-backup\20261220_phase2a_predeploy"
supabase functions deploy admin-resource --remote=xjouxhpmojxpdjbqmstj --no-verify-jwt --workdir "D:\jprojects\soma-smart-staging-backup\20261220_phase2a_predeploy"
supabase functions deploy admin-upload --remote=xjouxhpmojxpdjbqmstj --no-verify-jwt --workdir "D:\jprojects\soma-smart-staging-backup\20261220_phase2a_predeploy"
supabase functions deploy admin-taxonomy --remote=xjouxhpmojxpdjbqmstj --no-verify-jwt --workdir "D:\jprojects\soma-smart-staging-backup\20261220_phase2a_predeploy"
supabase functions deploy admin-reports --remote=xjouxhpmojxpdjbqmstj --no-verify-jwt --workdir "D:\jprojects\soma-smart-staging-backup\20261220_phase2a_predeploy"
supabase functions deploy admin-messages --remote=xjouxhpmojxpdjbqmstj --no-verify-jwt --workdir "D:\jprojects\soma-smart-staging-backup\20261220_phase2a_predeploy"
supabase functions deploy admin-profiles --remote=xjouxhpmojxpdjbqmstj --no-verify-jwt --workdir "D:\jprojects\soma-smart-staging-backup\20261220_phase2a_predeploy"
```

**Rollback notes:**
- Excludes `admin-resource-list` intentionally. If `admin-resource-list` was already deployed and must be removed, that is a separate authorized decision (CLI delete behavior must be confirmed; not included here).
- Uses same `--no-verify-jwt` and `--remote` to preserve known config.
- `--workdir` ensures backup source is deployed, not the working Phase 2A source.

---

## 5) Pre-deployment checklist

- [ ] Explicit user authorization given for staging deployment.
- [ ] Operator confirms target project ref is `xjouxhpmojxpdjbqmstj` before running commands.
- [ ] No `--prune` in any command.
- [ ] All 11 commands include `--remote=xjouxhpmojxpdjbqmstj` and `--no-verify-jwt`.
- [ ] Backup verified at `D:\jprojects\soma-smart-staging-backup\20261220_phase2a_predeploy\`.
- [ ] Working source is the reviewed Phase 2A state (`D:\jprojects\soma-smart\soma-smart`).
- [ ] No unrelated files deployed (tests not deployed as functions).
- [ ] Supabase CLI 3.7.0 available on deployment machine; operator logged in with authorized access.
- [ ] Secrets/env names exist in staging (`ALLOWED_ORIGIN`, `ADMIN_ACCESS_CODE`, `ADMIN_PROFILE_ID`, `SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY`) — values not inspected.
- [ ] Rollback commands ready and understood.

---

## 6) Post-deployment smoke-test checklist

(Use placeholders only; never real admin access code. Manual/authorized tests after deploy.)

- [ ] **Trusted browser Origin preflight** (OPTIONS, trusted Origin) => 204 + exact ACAO + credentials.
- [ ] **Untrusted Origin** => 403 `origin_not_allowed`.
- [ ] **Browser login** (trusted Origin, placeholder code) => 200, cookie set, JSON has **no** `session_token`.
- [ ] **Native login** (no Origin, placeholder code) => 200, JSON includes `session_token` + `token_type: Bearer` + `expires_at` + `admin_profile_id`.
- [ ] **Missing/invalid auth** to protected endpoint => 401.
- [ ] **Bearer session validation** (`admin-session` with Bearer token) => 200 valid response.
- [ ] **Logout** => 200, cookie cleared; old token rejected afterward.
- [ ] **`admin-resource-list`** authenticated => 200 with published+unpublished items/page/total; unauthenticated => 401.
- [ ] **Public website** still shows only published resources (no frontend deploy/change).

---

## 7) Remaining risks and limitations

- **No live staging smoke tests executed yet** (post-deploy only).
- **Remote project identity not re-confirmed in this review session** (relies on prior authorized backup report).
- **Secrets/env values not verified** (names only; no access).
- **Rollback of new function:** `admin-resource-list` has no prior remote source; if deployed and problematic, removal/disablement requires separate authorized action.
- **Config/metadata not in backup:** dashboard-level settings, secrets, logs, deployment revisions beyond recorded metadata.
- **`deno.lock` / package files modified in website repo** (preexisting local changes) — not part of function deploy but noted.
- **`--use-api` choice** not standardized; pick one and be consistent.
- **CLI not installed in this environment**; syntax confidence is based on user-supplied CLI 3.7.0 findings.

---

## 8) Final decision

**READY FOR EXPLICIT DEPLOYMENT AUTHORIZATION**

All requested review checks pass based on verified local artifacts and prior authorized staging inspection. The 11 deploy commands and 10-function rollback commands are explicit (`--remote=xjouxhpmojxpdjbqmstj`, `--no-verify-jwt`, no `--prune`, rollback excludes `admin-resource-list` and uses backup `--workdir`). Deployment remains **not executed**. Final go/no-go requires explicit user authorization and post-deploy staging smoke tests.