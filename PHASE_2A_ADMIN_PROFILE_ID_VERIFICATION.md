# PHASE 2A — Administrator Profile ID Verification (Read-Only)
## SOMA SMART Resource Manager

**Date:** 2026-12-21  
**Mode:** Read-only verification only. No profiles/roles/secrets/functions/DB records modified. No login tests. No secret values accessed/printed.

**Target Supabase staging project:** `xjouxhpmojxpdjbqmstj` (SOMA SMART STAGING)

---

## 1) Existing evidence reviewed

- `PHASE_2A_LOGIN_FAILURE_DIAGNOSIS.md` — `admin-login` returns HTTP 500 `misconfigured` when `ADMIN_ACCESS_CODE` is missing (line 59) or `ADMIN_PROFILE_ID` is missing (line 82).
- `PHASE_2A_REMOTE_LOGIN_CONFIGURATION_INSPECTION.md` — secret-name presence (names only): `ADMIN_ACCESS_CODE` PRESENT, `ADMIN_PROFILE_ID` ABSENT, `SUPABASE_URL` PRESENT, `SUPABASE_SERVICE_ROLE_KEY` PRESENT, `ALLOWED_ORIGIN` PRESENT.

---

## 2) Schema / administrator role definition (local evidence)

From `supabase/migrations/202611040001_initial_schema.sql` (inspected previously in Phase 2A):
- `public.profiles` table includes `id uuid` (PK, references `auth.users.id`) and `role text not null default 'student' check (role in ('student', 'admin'))`.
- Admin identity is represented by `profiles.role = 'admin'`.

From `supabase/functions/admin-login/index.ts` (deployed Phase 2A source):
- Reads `ADMIN_PROFILE_ID` env var and uses it as `admin_profile_id` when creating admin session rows.
- If missing, returns 500 `misconfigured` (line 82).

---

## 3) Read-only staging query (explicit project)

Command (read-only):
```powershell
npx -y supabase@3.7.0 db query --remote=xjouxhpmojxpdjbqmstj --read-only --output-format json \
  "select id, role, created_at, updated_at from public.profiles where role = 'admin' order by created_at asc;"
```

Result (safe fields only; no personal/profile name data selected):
- Row count: **1**
- Row:
  - `id`: `f777de6b-c117-46ee-b3ce-8cffba00c6bd`
  - `role`: `admin`
  - `created_at`: `2026-12-15 15:47:29.661382+00`
  - `updated_at`: `2026-12-16 12:57:33.494917+00`

---

## 4) Result

| Check | Result |
|---|---|
| Confirmed project reference | `xjouxhpmojxpdjbqmstj` — **PASS** |
| Administrator profile count | **1** |
| Exactly one administrator exists | **YES** |
| Correct profile ID (unambiguous) | `f777de6b-c117-46ee-b3ce-8cffba00c6bd` |

---

## 5) Evidence supporting the result

- Staging read-only query targeted explicitly to `xjouxhpmojxpdjbqmstj` returned exactly one `profiles` row with `role='admin'`.
- This ID is the only unambiguous administrator profile identifier matching the schema's admin role definition.
- This matches the login implementation's expected `ADMIN_PROFILE_ID` usage (session `admin_profile_id` binding).

---

## 6) Limitations

- Query selected only non-personal fields (`id, role, created_at, updated_at`); no profile names/emails retrieved.
- This report identifies the profile ID only; it does **not** set or verify the `ADMIN_PROFILE_ID` secret value.
- No login test was run.

**No corrective action performed.**