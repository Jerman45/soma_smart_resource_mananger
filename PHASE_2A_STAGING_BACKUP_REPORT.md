# PHASE 2A — Staging Backup Report
## SOMA SMART Resource Manager (read-only inspection + backup; NO DEPLOY)

**Mode:** Read-only remote staging inspection + local backup only. No deploy/update/delete, no DB/migrations/Storage/RLS/secrets/admin-role changes, no project linking/relinking, no Phase 2A source edits, no public website changes, no Phase 2B.  
**Date:** 2026-12-20

---

## 1) Confirmed remote project identity

- Command (authorized): `npx -y supabase@3.7.0 functions list --remote=xjouxhpmojxpdjbqmstj --output-format json`
- CLI target line: `Target: project SOMA SMART STAGING (xjouxhpmojxpdjbqmstj) · production`
- JSON target: `{"kind":"linked","project_ref":"xjouxhpmojxpdjbqmstj","project_name":"SOMA SMART STAGING","environment":"production"}`
- **Confirmed remote project ref:** `xjouxhpmojxpdjbqmstj` (matches expected)
- **Confirmed project name:** `SOMA SMART STAGING`

**Note:** Identity confirmed by explicit `--remote=xjouxhpmojxpdjbqmstj` command output; not inferred from local linked-project metadata alone.

---

## 2) Deployed function inventory (remote)

| Slug | Status | Version | verify_jwt | created_at | updated_at | ezbr_sha256 (remote metadata) |
|---|---|---:|---:|---:|---:|---|
| admin-taxonomy | ACTIVE | 16 | false | 1797425944518 | 1797529378022 | `a4f9bcc66dea4b1c01e43049d0efecde9e1be49754acafc89dc3888c18689a29` |
| admin-resource | ACTIVE | 16 | false | 1797425944518 | 1797529378022 | `091d11a642d8c80869673d30b33a22de4949cac94b6091477bd536c4943fd875` |
| admin-messages | ACTIVE | 16 | false | 1797425944518 | 1797529378022 | `774d72955a520fade1f77263936a5c5ae3020ba77b7acf4f69fb8c272ff7222e` |
| admin-session | ACTIVE | 17 | false | 1797425944518 | 1797529378022 | `ce942825ab2da4c16df94457896287f8635f5fcb632cf0b33951f37881dade91` |
| admin-upload | ACTIVE | 16 | false | 1797425944518 | 1797529378022 | `b468e903aad7904c93398e107c515a1881b5e5f72650556af10ba9e5f8dbd8b7` |
| admin-dashboard | ACTIVE | 16 | false | 1797425944518 | 1797529378022 | `33f44845d8a6686295570a02625a1082230da190032ef370b99665c6c0f27d9f` |
| admin-login | ACTIVE | 17 | false | 1797425944518 | 1797529378022 | `74aa5bd9ef7ee9e86e18a295aa0a920a052b2e73d808bd3d395dba8702e1dd0b` |
| admin-logout | ACTIVE | 17 | false | 1797425944518 | 1797529378022 | `48c06f0b8d3f348884b1f2fa0e8eff2a35e1a872067dcc2f4d12ac967ed04524` |
| admin-reports | ACTIVE | 16 | false | 1797425944518 | 1797529378022 | `8da8bade727f0e459d32971f6006df2e80f1092d87eb21e8118d379a18b7ad9f` |
| admin-profiles | ACTIVE | 16 | false | 1797425944518 | 1797529378022 | `895f5d7e535f9a660ae2e25dbe02f2bd3f042fb4a8cf2fcfad9491da707d58b1` |

- **Total deployed admin functions found:** 10
- **`admin-resource-list` present remotely:** **NO** (new local function; not deployed yet)

---

## 3) Backup directory

- Backup root: `D:\jprojects\soma-smart-staging-backup\20261220_phase2a_predeploy\`
- Download workdir used: `D:\jprojects\soma-smart-staging-backup\20261220_phase2a_predeploy` (contains `supabase/functions/...`)
- Metadata saved: `D:\jprojects\soma-smart-staging-backup\20261220_phase2a_predeploy\metadata\functions_list.json`
- Hash manifest saved: `D:\jprojects\soma-smart-staging-backup\20261220_phase2a_predeploy\metadata\backup_file_hashes.json`
- **Separate from website project:** YES (outside `D:\jprojects\soma-smart\soma-smart`)
- **No download into existing `supabase/functions`:** YES (workdir pointed to backup directory)

---

## 4) Downloaded functions and any missing functions

### Download command (authorized, read-only)
`npx -y supabase@3.7.0 functions download --remote=xjouxhpmojxpdjbqmstj --workdir "D:\jprojects\soma-smart-staging-backup\20261220_phase2a_predeploy" --use-api`

Observed result:
- `Downloaded Edge Function source.`
- Function slugs downloaded: `admin-dashboard`, `admin-messages`, `admin-session`, `admin-upload`, `admin-login`, `admin-profiles`, `admin-reports`, `admin-logout`, `admin-taxonomy`, `admin-resource` (10/10)

### Download status

| Function | Remote present | Downloaded | Backup path |
|---|---:|---:|---|
| admin-dashboard | Yes | Yes | `supabase/functions/admin-dashboard/index.ts` |
| admin-login | Yes | Yes | `supabase/functions/admin-login/index.ts` |
| admin-logout | Yes | Yes | `supabase/functions/admin-logout/index.ts` |
| admin-messages | Yes | Yes | `supabase/functions/admin-messages/index.ts` |
| admin-profiles | Yes | Yes | `supabase/functions/admin-profiles/index.ts` |
| admin-reports | Yes | Yes | `supabase/functions/admin-reports/index.ts` |
| admin-resource | Yes | Yes | `supabase/functions/admin-resource/index.ts` |
| admin-session | Yes | Yes | `supabase/functions/admin-session/index.ts` |
| admin-taxonomy | Yes | Yes | `supabase/functions/admin-taxonomy/index.ts` |
| admin-upload | Yes | Yes | `supabase/functions/admin-upload/index.ts` |
| admin-resource-list | **No (not deployed remotely)** | N/A | No remote source to back up |

### Shared files included in backup (downloaded with functions)
- `supabase/functions/_shared/cors.ts`
- `supabase/functions/_shared/db.ts`
- `supabase/functions/_shared/session.ts`
- `supabase/functions/_shared/util.ts`

---

## 5) Backup integrity/hash results

SHA-256 hashes computed for all downloaded backup files:

| Backup file | SHA-256 | Bytes |
|---|---|---:|
| `supabase/functions/_shared/cors.ts` | `4cbaaf83dc241e723af183ec53f0d9a33d4deb578489e8f5b8d7c5e306499922` | 2165 |
| `supabase/functions/_shared/db.ts` | `043eee884b4fa2b07eba23ec7d5e445f50393e44f8970f2eceb10329ef822ef7` | 780 |
| `supabase/functions/_shared/session.ts` | `0de8d2002fbbd10a2d4ebc194c29d30d87c50d472ef20f380a0f5589148468ba` | 3900 |
| `supabase/functions/_shared/util.ts` | `1006b001c0f4bfa35d484f5c63f4a2d34a02be98a0cd7cd8ecbd40eaf32cb068` | 3055 |
| `supabase/functions/admin-dashboard/index.ts` | `7d3d88a63729e36b54fc25261c8a9616d7d24912d33ef2bbe4894514980020db` | 2036 |
| `supabase/functions/admin-login/index.ts` | `44450658bc5a6348034a1b3ef634d134bedbca8005b6ba0b380b9d0e251db84a` | 4486 |
| `supabase/functions/admin-logout/index.ts` | `1ec69e5049422d04a958e3587f08e6c51e9742bbda5c761efaa262e57fd2abb2` | 1145 |
| `supabase/functions/admin-messages/index.ts` | `c9b62a9f27bd55fdfd658c21bae20875ea723a01e1b1706499eff8d18266b369` | 2434 |
| `supabase/functions/admin-profiles/index.ts` | `6599cfc2c1c9abb755331c0b0d7b1f083098f9f38fc950c7b101ea7b52f2469e` | 2774 |
| `supabase/functions/admin-reports/index.ts` | `66faee526901bdda16faa8b64ff4453cc8c3716f04abc4ab295894aa5f2543cf` | 2419 |
| `supabase/functions/admin-resource/index.ts` | `0fbf85d1cd220736f841c22fb2eda0db4f2ddf97e81b5db5b7224b39332ec89c` | 7368 |
| `supabase/functions/admin-session/index.ts` | `dea23e52aecec1f8bf530be02c21cea5a46ef9f53c0b25a000250a83f9f7ec52` | 1699 |
| `supabase/functions/admin-taxonomy/index.ts` | `93363176762590f65654c1f550e2ee8a4ec82d52a6e7860131515f9a6c986bf8` | 5015 |
| `supabase/functions/admin-upload/index.ts` | `d4478e571087152f45f7c6715de1bc1721e27f137a7d1ca70a697c33d10f1d18` | 3042 |

**Integrity notes:**
- All 10 deployed function source files downloaded and hashed.
- Shared dependency files downloaded and hashed.
- Backup metadata JSON saved.
- Website project `supabase/functions` was not overwritten (download used separate `--workdir` backup path; git status still shows existing local Phase 2A modifications/untracked files).

---

## 6) JWT configuration findings and limitations

### Findings (from remote `functions list` metadata)
- All 10 deployed admin functions report `verify_jwt: false`.
- This matches the custom in-function admin auth model.

### Limitations
- This is the metadata returned by `functions list`; it is the best available evidence from the authorized read-only inspection.
- No remote config mutation performed.
- Deployment must still preserve intended JWT-disabled configuration for these functions (use explicit deploy settings as appropriate on the authorized deployment machine). Do not enable gateway JWT verification for these custom-auth admin endpoints unless intentionally redesigned.

---

## 7) Rollback sufficiency assessment

### Sufficient for source rollback of currently deployed functions
- **YES for the 10 currently deployed admin functions** (source downloaded and hashed, separate backup).
- Shared dependencies used by those deployed functions are also backed up.

### Not sufficient / caveats
- `admin-resource-list` has no remote deployed source (new local function). Rollback would involve not deploying it / removing it only if it gets deployed later.
- Downloaded source backup does not capture Supabase secrets/env values (and secrets were not accessed).
- Downloaded source backup does not replace a full platform config backup; JWT setting is recorded from metadata but should be rechecked before deploy.
- If deployment changes function config unexpectedly, redeploy backup source with correct JWT setting (`verify_jwt` disabled) per function.

### Rollback readiness
- **Source rollback for existing 10 functions:** READY (backup verified).
- **Full deployment rollback confidence:** CONDITIONAL (depends on preserving JWT-disabled config and not using `--prune`).

---

## 8) Unresolved blockers

- Explicit deployment authorization not given.
- Staging smoke tests not yet executed (post-deploy).
- `admin-resource-list` is new and not yet deployed (expected).
- Phase 2A local changes remain uncommitted/untracked in website repo (operator decision).
- `deno.lock`/`package.json`/`package-lock.json` changes exist in website repo (from prior local work; not modified by this backup).

---

## Final decision

**BACKUP VERIFIED — READY FOR DEPLOYMENT REVIEW**

Backup of all 10 currently deployed staging admin functions (plus shared files) is complete, hashed, and stored separately from the working project. Remote identity and `verify_jwt:false` were confirmed via read-only inspection. No deployment performed. Stop here and await explicit deployment authorization/review.