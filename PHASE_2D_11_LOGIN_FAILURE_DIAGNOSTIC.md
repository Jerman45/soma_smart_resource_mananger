# PHASE 2D.11 — Login Failure Diagnostic Report (Read-Only)
## SOMA SMART Resource Manager

**Date:** 2026-12-23  
**Mode:** Read-only investigation. No source/config/DB/secret/role/remote changes. No credentials/tokens requested or printed.

**Observed error (reported):** `Invalid email or password.`

---

## Evidence

### 1) Flutter Supabase configuration (verified)
`lib/core/config/supabase_config.dart`:
- URL default: `https://xjouxhpmojxpdjbqmstj.supabase.co` (matches staging ref)
- Project ref default: `xjouxhpmojxpdjbqmstj`
- Publishable/anon key default: present (non-empty, `sb_publishable_...` format) — value not reproduced here
- `adminSessionFunctionUrl` / `adminLogoutFunctionUrl` derived from same URL (`/functions/v1/admin-session`, `/functions/v1/admin-logout`)
- Supports `--dart-define` overrides; if not overridden, staging defaults apply.

**Conclusion:** Flutter is configured to the correct staging project by default. No evidence of wrong-project URL/ref mismatch.

### 2) Sign-in implementation (verified)
`lib/data/services/supabase_auth_service.dart`:
- Initializes Supabase with `url=SupabaseConfig.url`, `publishableKey=SupabaseConfig.anonKey` (same staging config).
- Calls `signInWithPassword(email: email.trim(), password: password)`.
- Catches `AuthException`; if message contains `invalid login credentials` (case-insensitive) it throws `AuthFailure('Invalid email or password.', code: 'invalid_credentials')`.
- Only after successful sign-in does the controller call `verifyAdministrator()` (`admin-session`).

`lib/application/auth_controller.dart`:
- `signIn()` sets signingIn, performs Supabase sign-in, then server-side admin verification.
- On AuthFailure it surfaces the message to UI.

**Conclusion:** The exact displayed string `Invalid email or password.` is emitted by the app when Supabase Auth returns `invalid login credentials` during `signInWithPassword`.

### 3) Where the error originates
- **Originates from Supabase Auth (sign-in step), not from admin-session/backend authorization.**
- If admin verification failed after successful Supabase login, the app would show different messages (`verification unavailable`, `not authorized as administrator`, session-expired/unauthorized messages), not `Invalid email or password.`

### 4) Staging account state (read-only, non-sensitive)
Prior read-only SQL check (Phase 2D.6, no passwords/tokens): staging project has 1 auth user with matching `public.profiles` row, same UUID, `profile_role='admin'`, `email_confirmed=true`.

**Conclusion:** An admin account/profile exists in staging and is confirmed. This does not prove the entered password is correct.

### 5) What this is not
- Not a Flutter->wrong-project issue (URL/ref match staging).
- Not a missing publishable key issue (config has key; missing would throw config error).
- Not a backend admin-session 401/403/500 issue (sign-in fails before verification).
- Not an email-confirmation issue (code would show "Email is not confirmed..." and staging account is confirmed).

---

## Likely cause (most probable)

**Incorrect password for the existing staging Supabase Auth admin account** (or email not matching the existing account). Supabase Auth intentionally returns a generic invalid-credentials response for wrong password / unknown email.

## Evidence supporting likely cause
- App maps Supabase `invalid login credentials` -> `Invalid email or password.` (exact match).
- Correct staging project configured.
- Admin auth user/profile exists and is email-confirmed in staging.
- Failure occurs before admin-session verification.

## Safe next steps (no secrets shared)

1. Confirm the operator is using the email address of the existing staging admin account (the confirmed account already present in staging) — do not paste password.
2. If password is unknown, use Supabase Dashboard (staging project `xjouxhpmojxpdjbqmstj`) Auth user management to send a password reset / set a new password for that existing admin user (admin action in dashboard; no DB/role change).
3. Retry sign-in in Flutter.
4. If it still fails, capture only the Supabase Auth error code/message category (not credentials) and check whether the account is the same one (by user id/email in dashboard) — without exposing secrets.

**No source code changes made.**
