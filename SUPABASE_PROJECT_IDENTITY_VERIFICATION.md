# SUPABASE PROJECT IDENTITY VERIFICATION (Read-Only)
## SOMA SMART

**Date:** 2026-12-23  
**Mode:** Strictly read-only. No remote DB operations, no deploy, no link switch, no env/secret changes, no project pause/unpause. No secrets printed.

**Repos inspected:**
- Website/backend: `D:\jprojects\soma-smart\soma-smart`
- Flutter Resource Manager: `D:\jprojects\soma_smart_resource_mananger`

**Known staging ref (provided):** `xjouxhpmojxpdjbqmstj`

---

## Evidence (local)

### Website (`D:\jprojects\soma-smart\soma-smart`)

| Source | Evidence (no secret values) |
|---|---|
| `src/lib/supabase.ts` | Uses `VITE_SUPABASE_URL/ANON_KEY` in normal mode; uses `VITE_STAGING_SUPABASE_URL/ANON_KEY` when `import.meta.env.MODE === 'staging'`. No hardcoded project ref. |
| `.env.example` | Placeholder only (`https://your-project.supabase.co`). |
| `.env.staging.example` | Placeholder only (`https://YOUR-STAGING-PROJECT-REF.supabase.co`). |
| `.env.local` (names/shape only) | `VITE_SUPABASE_URL=https://xjouxhpmojxpdjbqmstj.supabase.co`; anon key present (redacted, `sb_publishable_...`, len 46). |
| `.env.staging.local` (names/shape only) | `VITE_STAGING_SUPABASE_URL=https://xjouxhpmojxpdjbqmstj.supabase.co`; staging anon key present (redacted, same prefix/length as local). |
| `package.json` | Has `dev:staging` / `build:staging` (`--mode staging`); depends on `@supabase/supabase-js`, includes `supabase` CLI dev dep. |
| `netlify.toml` / `.netlify` | Not present locally. |
| Source search | No `xjouxhpmojxpdjbqmstj` / `wpyyuvpykiwqxvzxkpvb` hardcoded in `src/`. |

**Observation:** Both normal and staging Vite modes are configured locally to the same Supabase project ref (`xjouxhpmojxpdjbqmstj`). No local evidence of a different "production" project ref.

### Flutter Resource Manager (`D:\jprojects\soma_smart_resource_mananger`)

| Source | Evidence |
|---|---|
| `lib/core/config/supabase_config.dart` | Defaults: `SUPABASE_URL=https://xjouxhpmojxpdjbqmstj.supabase.co`, `SUPABASE_PROJECT_REF=xjouxhpmojxpdjbqmstj`, publishable anon key present (redacted). Overridable via `--dart-define`. |
| `lib/data/services/supabase_auth_service.dart` | Uses `SupabaseConfig.url/anonKey`; status label: `Supabase Auth (staging)`; calls `admin-session`/`admin-logout` on configured URL. |
| `.env*` files | None found in repo root. |
| Source search | No other project ref found. |

### Supabase CLI / Edge Functions (website repo)

| Source | Evidence |
|---|---|
| `supabase/.temp/project-ref` | `xjouxhpmojxpdjbqmstj` (CLI linked project). |
| `supabase/.temp/pooler-url` | Present (not read for secrets). |
| `supabase/functions/*` | 11 admin Edge Functions present; Phase 2D.10 deployed to staging ref `xjouxhpmojxpdjbqmstj` (per deployment report / preflight). |
| `supabase/config.toml` | Not present. |

### Previously observed read-only CLI evidence (this session, no DB ops)

- `npx supabase projects list` (read-only, Phase 2D.10 preflight): showed `xjouxhpmojxpdjbqmstj` = "SOMA SMART STAGING", ACTIVE_HEALTHY, linked=true; also showed `wpyyuvpykiwqxvzxkpvb` = "Jerman45's Project", INACTIVE, linked=false. No local config references `wpyyuvpykiwqxvzxkpvb`.

---

## Comparison table

| Component | Configured project reference | Project purpose (evidence-based) | Evidence |
|---|---|---|---|
| Website (local normal mode) | `xjouxhpmojxpdjbqmstj` | Configured to SOMA SMART STAGING ref; actual "production website" purpose NOT proven by local files | `.env.local` URL + `supabase.ts` normal-mode vars |
| Website (local staging mode) | `xjouxhpmojxpdjbqmstj` | Staging (explicit by env name/mode) | `.env.staging.local` + `dev:staging`/`build:staging` |
| Flutter app | `xjouxhpmojxpdjbqmstj` (default) | Staging (explicit in code label/defaults) | `supabase_config.dart` defaults, `SupabaseAuthService.statusLabel` |
| Edge Functions (CLI linked/deployed) | `xjouxhpmojxpdjbqmstj` | Staging backend target (deployed/linked) | `supabase/.temp/project-ref`, Phase 2D.10 deployment report |
| Netlify | UNKNOWN (no local config) | UNKNOWN | No `netlify.toml` / `.netlify` / env export found locally |

---

## Are the two projects connected to the same application?

- **Local evidence shows one application codebase family (same owner/repos) configured to one Supabase ref: `xjouxhpmojxpdjbqmstj` (SOMA SMART STAGING).**
- **`wpyyuvpykiwqxvzxkpvb` ("Jerman45's Project") appears in prior read-only project list as INACTIVE and is not referenced by website/Flutter/CLI config in these repos.** No evidence it is the current SOMA SMART backend.
- **However, the real production website hosting (Netlify/dashboard) env is not visible locally.** It could point to `xjouxhpmojxpdjbqmstj` or to a different project; local files cannot prove it.
- The website's normal `.env.local` also points to the staging ref, which means local "non-staging mode" development is still wired to the staging project ref. This is a naming/config ambiguity, not proof of production.

## Conclusion / recommendation

- **Evidence-supported backend for the Resource Manager right now:** `xjouxhpmojxpdjbqmstj` (SOMA SMART STAGING). Flutter defaults, CLI link, deployed Edge Functions, and local website envs all point there.
- **Do NOT treat "Jerman45's Project" as SOMA SMART production without evidence.** It is unreferenced locally and was previously observed inactive.
- **Before calling any project "production"**, confirm Netlify (or actual hosting) environment variables for the public website and the Supabase dashboard project mapping. That check is outside this local read-only scope.
- **Recommendation for Resource Manager:** continue using `xjouxhpmojxpdjbqmstj` as the controlled staging backend until an explicitly identified production project/ref is evidenced and a separate approved migration plan exists. Do not switch Flutter/backend to Jerman45's Project based on name alone.

*No files/configs/secrets modified. No remote DB operations. No deploy/link switch.* 
