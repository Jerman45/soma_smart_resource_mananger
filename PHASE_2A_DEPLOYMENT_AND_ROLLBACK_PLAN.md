# PHASE 2A — Deployment and Rollback Plan (Staging)
## SOMA SMART Resource Manager (READ-ONLY planning; NO DEPLOY)

**Mode:** STRICT READ-ONLY. No deploy, no remote Supabase commands, no migrations, no project linking, no source/config changes, no tool installs, no env/secret changes, no production actions, no Phase 2B.  
**Date:** 2026-12-20 (local workspace date; revised with user-supplied CLI findings)

---

## NEW CLI VERIFICATION — SUPABASE CLI 3.7.0

**Source of findings:** User-supplied CLI help output (not executed by this agent; Supabase CLI is not installed in this environment). Treated as verified CLI facts for planning; local runtime verification remains unavailable here.

| CLI finding (user-verified) | Planning impact |
|---|---|
| Supabase CLI version: **3.7.0** | Use 3.7.0 syntax/flags. |
| Deployment syntax supports `--remote=<ref|branch>` | Use explicit `--remote=xjouxhpmojxpdjbqmstj` (do not rely on implicit linked project). |
| `--no-verify-jwt` disables gateway JWT verification | Must be used only when intended config is "JWT verification disabled" for that function. Wrong use can expose or break endpoints. |
| `functions list` is available | Can be used (with authorization) to inspect remote functions before deploy; not run here. |
| `functions download` is available | Can be used (with authorization) to back up deployed source before deploy; not run here. |
| `--prune` can delete remote functions | **MUST NOT be used.** |
| `--use-api` is available for server-side bundling | Optional bundling mode; not required by this plan. Use only if explicitly chosen. |

**Unverified here:** actual local/remote execution behavior, remote project identity, remote JWT settings, currently deployed revisions, permissions/token state.

---

## LOCAL TOOLING AND WEBSITE BUILD VERIFICATION — 2026-12-20

**Scope:** Local checks only. These results are **not** remote Supabase deployment verification, not staging smoke tests, and not proof of remote project identity/JWT config/deployed source backup.

1. Supabase CLI 3.7.0 is available through `npx` in the Windows project environment.
2. Supabase CLI deployment, download and list help commands were inspected.
3. Vite updated from 8.3.5 to 8.4.4 using `npm audit fix`.
4. `npm audit` reports zero vulnerabilities.
5. `npm run build` passed: 2,104 modules transformed.
6. `npm run build:staging` passed: 2,104 modules transformed.

**Distinction:** Items 1-2 confirm local tooling/help availability only (no remote Supabase commands were run; no functions deployed/downloaded/listed remotely). Items 3-6 confirm local website build/audit status only; they do **not** verify Edge Function deployment, remote JWT settings, deployed source backup, staging identity, or staging runtime behavior.

---

## 1) Supabase CLI version and relevant local help output

### Local environment check (this machine)
```powershell
supabase --version
supabase functions deploy --help
supabase functions --help
```

Observed (local, earlier check): `supabase` command not found on PATH; no `supabase*.exe` found in common local paths.  
**Local result (updated):** Supabase CLI 3.7.0 is available through `npx` in the Windows project environment. Deployment, download, and list help commands were inspected. No remote Supabase commands were run.

### User-supplied verified CLI findings (Supabase CLI 3.7.0)
- Version: 3.7.0
- `functions deploy` supports `--remote=<ref|branch>`
- `--no-verify-jwt` disables gateway JWT verification
- `functions list` available
- `functions download` available
- `--prune` can delete remote functions (dangerous; forbidden)
- `--use-api` available for server-side bundling

---

## 2) Confirmed deployment target from local metadata

| Item | Value | Evidence |
|---|---|---|
| Expected staging project ref | `xjouxhpmojxpdjbqmstj` | User instruction / prior records |
| Local `.temp/project-ref` | `xjouxhpmojxpdjbqmstj` | `D:\jprojects\soma-smart\soma-smart\supabase\.temp\project-ref` |
| Local config project id | `soma-smart` | `supabase/config.jsonc` |
| Match (expected vs local metadata) | **YES (local only)** | Same ref |

**Remote identity verification (required before any deploy, not executed):**
- Use `supabase functions list --remote=xjouxhpmojxpdjbqmstj` only after explicit authorization to confirm access to the intended staging project.
- Confirm the project ref shown/used is exactly `xjouxhpmojxpdjbqmstj`.
- Do not rely on implicit linked project. Do not link/relink.
- If identity cannot be confirmed, STOP.

---

## 3) Exact deployment commands (PREPARED ONLY — DO NOT EXECUTE)

> **Do not execute.** Requires explicit user authorization, pre-deploy backup, and JWT/config confirmation.

### Deployment scope (exactly 11 functions)
Modified (10): `admin-dashboard`, `admin-login`, `admin-logout`, `admin-messages`, `admin-profiles`, `admin-reports`, `admin-resource`, `admin-session`, `admin-taxonomy`, `admin-upload`  
New (1): `admin-resource-list`  
Shared dependency bundled: `supabase/functions/_shared/cors.ts` (and other imported `_shared` files)

### Prepared commands (PowerShell, one per function)

```powershell
# PREPARED ONLY - DO NOT EXECUTE
supabase functions deploy admin-dashboard --remote=xjouxhpmojxpdjbqmstj
supabase functions deploy admin-login --remote=xjouxhpmojxpdjbqmstj
supabase functions deploy admin-logout --remote=xjouxhpmojxpdjbqmstj
supabase functions deploy admin-messages --remote=xjouxhpmojxpdjbqmstj
supabase functions deploy admin-profiles --remote=xjouxhpmojxpdjbqmstj
supabase functions deploy admin-reports --remote=xjouxhpmojxpdjbqmstj
supabase functions deploy admin-resource --remote=xjouxhpmojxpdjbqmstj
supabase functions deploy admin-session --remote=xjouxhpmojxpdjbqmstj
supabase functions deploy admin-taxonomy --remote=xjouxhpmojxpdjbqmstj
supabase functions deploy admin-upload --remote=xjouxhpmojxpdjbqmstj
supabase functions deploy admin-resource-list --remote=xjouxhpmojxpdjbqmstj
```

### Per-command explanation

| Command | Deploys | Effect on existing deployed function | DB/Storage side effects |
|---|---|---|---|
| `... deploy admin-dashboard --remote=xjouxhpmojxpdjbqmstj` | Local `admin-dashboard` + bundled imports | Replaces deployed `admin-dashboard` source/config for that deployment | None |
| `... deploy admin-login --remote=xjouxhpmojxpdjbqmstj` | Local `admin-login` + bundled imports | Replaces deployed `admin-login` source; includes H1 browser/native response split | None |
| `... deploy admin-logout --remote=xjouxhpmojxpdjbqmstj` | Local `admin-logout` + bundled imports | Replaces deployed `admin-logout` source | None |
| `... deploy admin-messages --remote=xjouxhpmojxpdjbqmstj` | Local `admin-messages` + bundled imports | Replaces deployed `admin-messages` source | None |
| `... deploy admin-profiles --remote=xjouxhpmojxpdjbqmstj` | Local `admin-profiles` + bundled imports | Replaces deployed `admin-profiles` source | None |
| `... deploy admin-reports --remote=xjouxhpmojxpdjbqmstj` | Local `admin-reports` + bundled imports | Replaces deployed `admin-reports` source | None |
| `... deploy admin-resource --remote=xjouxhpmojxpdjbqmstj` | Local `admin-resource` + bundled imports | Replaces deployed `admin-resource` source | None |
| `... deploy admin-session --remote=xjouxhpmojxpdjbqmstj` | Local `admin-session` + bundled imports | Replaces deployed `admin-session` source | None |
| `... deploy admin-taxonomy --remote=xjouxhpmojxpdjbqmstj` | Local `admin-taxonomy` + bundled imports | Replaces deployed `admin-taxonomy` source | None |
| `... deploy admin-upload --remote=xjouxhpmojxpdjbqmstj` | Local `admin-upload` + bundled imports | Replaces deployed `admin-upload` source | None |
| `... deploy admin-resource-list --remote=xjouxhpmojxpdjbqmstj` | Local `admin-resource-list` + bundled imports | Creates/updates deployed `admin-resource-list` source | None |

**Forbidden in deploys:** `--prune` (can delete remote functions). No migrations, no secrets updates, no DB/Storage/RLS changes, no production ref.

---

## 4) JWT verification configuration (`--no-verify-jwt`)

### Verified CLI fact
- `--no-verify-jwt` disables gateway JWT verification.

### Actual function auth model (code evidence)
All 11 functions use custom in-function authorization, not Supabase gateway Auth JWT user sessions:
- `admin-login`: access code + rate limit/lockout + server-side session creation.
- 10 protected admin functions: custom admin session token (cookie/Bearer) validated server-side via `validateSessionWithConfig()`.

### Effect of `--no-verify-jwt`
- **If applied:** Supabase gateway will not require/verify a Supabase Auth JWT before invoking the function. The function's own auth logic runs.
- **If omitted when gateway JWT is enabled:** Gateway may reject requests before function code executes (breaking custom admin login/session flow), depending on existing project/function config.
- **If applied incorrectly to a function that should require gateway JWT:** Would weaken gateway-level protection (not intended here).

### Intended configuration for all 11 functions (planning assumption, must be confirmed remotely)
- Because all 11 use custom auth, they likely require gateway JWT verification **disabled**.
- Therefore deployment commands may need `--no-verify-jwt` for each function **only if** that matches the existing/intended staging configuration.

**Prepared variant (ONLY if confirmed intended):**
```powershell
# PREPARED ONLY - USE ONLY IF JWT-DISABLED IS CONFIRMED FOR THE TARGET FUNCTION
supabase functions deploy <function-name> --remote=xjouxhpmojxpdjbqmstj --no-verify-jwt
```

### Unresolved blocker
- The remote/JWT setting currently deployed for each function cannot be verified from local files and was not checked remotely.
- Local config has no per-function JWT settings (`config.jsonc` only; no `config.toml`).
- **Before deploy:** confirm current JWT verification setting per function (dashboard/CLI metadata where authorized) and preserve intended setting.

---

## 5) Backup / download plan (pre-deploy)

### Goal
Back up currently deployed staging function source into a separate backup directory without overwriting or mixing with current local Phase 2A source.

### Prepared approach (DO NOT EXECUTE)
1. Create a separate backup directory outside `supabase/functions`, e.g.:
   - `D:\jprojects\soma-smart\_backup_staging_functions_before_phase2a_<YYYYMMDD_HHMMSS>\`
2. Run `functions list` (authorized, remote) to confirm remote functions and project identity.
3. Download each affected function into the backup directory/workflow supported by CLI 3.7.0. Verify the exact `functions download` syntax from `supabase functions download --help` on the deployment machine first.
4. Preserve a copy of deployment metadata notes (project ref, timestamp, operator, command output, JWT setting per function, function list output).

### Example command shapes (syntax must be confirmed from local `--help`; DO NOT EXECUTE)
```powershell
# PREPARED ONLY - confirm exact syntax via `supabase functions download --help`
supabase functions list --remote=xjouxhpmojxpdjbqmstj
supabase functions download admin-login --remote=xjouxhpmojxpdjbqmstj
# Repeat for all affected functions; store in separate backup directory/workflow.
```

### Safety requirements
- Do not download into/over `D:\jprojects\soma-smart\soma-smart\supabase\functions` current working source.
- Do not overwrite local Phase 2A changes.
- Do not use `--prune`.

### Sufficiency for rollback
Downloaded source is **helpful but not sufficient alone** for guaranteed rollback. Also preserve:
- Current deployed source per function (downloaded backup).
- JWT verification setting per function (gateway config).
- Function list/revision metadata available from CLI/dashboard.
- Environment secret names/values state (values not recorded; no changes).
- Any project/function config outside source files.
- Exact project ref and deploy timestamp.

**Rollback blocker:** currently deployed staging source/revisions/JWT settings are unknown and not backed up.

---

## 6) Required permissions for listing/downloading remote functions

- Authorized Supabase account access to the staging project (`xjouxhpmojxpdjbqmstj`).
- Supabase CLI authentication/token with sufficient project permissions (operator-managed; do not expose secrets).
- Network access to Supabase.
- Local filesystem permission to write backup directory.

**Not verified/performed here.**

---

## 7) Deployment order, checkpoints, and rollback decision checkpoints

### Deployment order
| Order | Functions | Checkpoint |
|---:|---|---|
| 1 | `admin-session`, `admin-logout` | Session validation/logout behavior OK; unauthenticated rejected. |
| 2 | `admin-login` | Browser login: cookie + JSON without `session_token`. Native no-Origin: token after successful auth. Invalid code/rate limit unchanged. |
| 3 | `admin-dashboard`, `admin-resource-list` | Admin-only read endpoints OK; unpublished resources visible only to authenticated admin. |
| 4 | `admin-resource`, `admin-upload`, `admin-taxonomy` | Mutating admin operations OK. |
| 5 | `admin-reports`, `admin-messages`, `admin-profiles` | Remaining admin endpoints OK. |

### Rollback decision checkpoints
- **Before Order 1:** Stop if remote project identity, JWT settings, or backup incomplete.
- **After Order 2:** If login/session broken, rollback auth/session functions immediately.
- **After Order 3:** If admin-resource-list exposes data incorrectly or fails auth, rollback `admin-resource-list` and affected shared-dependent functions.
- **After Order 4/5:** If regressions found, rollback affected group.
- **Any point:** If wrong project ref or unexpected function deletion risk (`--prune`) appears, STOP.

---

## 8) Post-deployment smoke tests

No live tests executed. Use placeholders only; never use real admin access code.

1. **Trusted browser Origin preflight** — OPTIONS with trusted Origin => 204 + exact ACAO + credentials.
2. **Untrusted Origin rejection** — untrusted Origin => 403 `origin_not_allowed`.
3. **Browser login** — trusted Origin + placeholder code => 200 cookie set, JSON has no `session_token`.
4. **Native login** — no Origin + placeholder code => 200 JSON includes `session_token`/Bearer/expiry/admin_profile_id.
5. **Missing/invalid auth rejected** — protected endpoints without/invalid token => 401.
6. **Bearer session validation** — valid Bearer token => 200.
7. **Logout/session revocation** — logout clears cookie/revokes; old token rejected.
8. **Admin resource listing** — authenticated admin gets published+unpublished; public website remains published-only.

---

## 9) Unresolved risks and blockers

- Supabase CLI 3.7.0 is available via `npx` and help commands were inspected, but no remote Supabase deployment/list/download verification was performed.
- Remote JWT verification settings per function unknown.
- Currently deployed staging source/revision/config not backed up.
- Remote project identity not confirmed by live command.
- `admin-resource-list` is new; create/config behavior must be confirmed.
- `deno.lock` modified and Phase 2A changes uncommitted/untracked locally.
- Staging smoke tests pending.
- Downloaded source alone may be insufficient for full rollback (config/metadata/secrets state also matter).

---

## 10) Final decision

**NOT READY**

The plan is updated with the user-supplied Supabase CLI 3.7.0 syntax/findings, but deployment is not ready for execution until: (1) remote project identity is confirmed on the authorized machine, (2) current remote function JWT settings are confirmed/preserved (`--no-verify-jwt` decision per function), (3) currently deployed staging sources/config metadata are backed up to a separate directory, and (4) explicit deployment authorization is given. No deployment/remote command was run.