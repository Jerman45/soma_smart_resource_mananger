# JERMAN45 PHASE 2A — AUTH CONFIGURATION AUDIT (Read-Only)

**Date:** 2026-12-27  
**Mode:** STRICT READ-ONLY. No users created. No Auth settings changed. No email templates modified. No redirect URLs modified. No credentials, tokens, or secrets exposed. No functions deployed. No website or Flutter files modified.

**Target project:** Jerman45 (`wpyyuvpykiwqxvzxkpvb`), ACTIVE_HEALTHY, eu-west-1  
**Inspection method:** Read-only SQL queries against `auth.*` schema tables via `npx supabase db query --remote=wpyyuvpykiwqxvzxkpvb --read-only`  
**Baseline:** `JERMAN45_PHASE2_BACKEND_IMPLEMENTATION_PLAN.md`, `JERMAN45_PHASE1_EXECUTION_REPORT.md`

---

## Executive summary

Jerman45's Supabase Auth is configured for **email/password authentication**, which is confirmed enabled via read-only database inspection. One Auth user exists with a confirmed email and an `email` identity provider. A password recovery token exists, indicating password recovery is functional. However, several critical Auth **platform-level settings cannot be verified** without Management API / Supabase Dashboard access, including: email confirmation requirement, password policy, session/refresh-token TTL, and redirect URL configuration. These must be confirmed via the Supabase Dashboard before administrator provisioning can proceed securely.

---

## Verification method and limitations

### What was inspected (read-only SQL queries)

| Query target | Purpose |
|---|---|
| `auth.users` | Count users, check email confirmation status |
| `auth.identities` | Identify authentication providers |
| `auth.sessions` | Count active sessions |
| `auth.refresh_tokens` | Count active refresh tokens |
| `auth.one_time_tokens` | Check password recovery / email confirmation tokens |
| `auth.instances` | Attempt to read instance-level configuration |

### What could NOT be inspected (no Management API access)

The following Auth platform settings are **not stored in the `auth.*` database schema** and require Supabase Dashboard or Management API access (which requires an access token that is not available in this environment):

- Email/password authentication toggle (enable/disable at platform level) — *inferred, not directly verified*
- Email confirmation requirement (on/off)
- Password policy (minimum length, complexity, etc.)
- Session TTL and refresh token TTL
- Redirect URLs / allowed callback URLs
- Email templates (confirmation, recovery, magic link)
- Rate limiting configuration
- SMS/phone authentication settings

**Note:** Email/password is inferred as enabled because an `email` identity provider exists in `auth.identities` and a user has signed up with it. This is strong indirect evidence but not a direct platform-level confirmation.

---

## Auth configuration findings

### 1. Email/password authentication

| Item | Finding |
|---|---|
| Current value/state | **INFERRED ENABLED** — `auth.identities` contains 1 row with provider `email`; 1 user in `auth.users` has an email identity |
| Directly verified | **No** (indirect evidence only; no Management API access) |
| Meets SOMA SMART requirements | **Likely yes** — SOMA SMART uses Supabase Auth email/password for administrator sign-in |
| Potential risks | If platform-level email/password is disabled, no new users can sign up or log in via email |
| Recommended configuration | Confirm email/password is enabled in Supabase Dashboard > Authentication > Settings |
| Dashboard location | Authentication > Settings > "Enable email authentications" |

### 2. Email confirmation requirement

| Item | Finding |
|---|---|
| Current value/state | **UNKNOWN at platform level** — The existing 1 user has `email_confirmed_at` populated (True), confirming that user's email is confirmed. However, this does not prove whether email confirmation is *required* by platform policy. |
| Directly verified | **Partially** — Individual user's confirmation status verified; platform requirement not verified |
| Meets SOMA SMART requirements | **Cannot determine** — SOMA SMART Flutter login flow handles `email_not_confirmed` error; either setting could work, but must be consistent |
| Potential risks | If email confirmation is required but admin user's email is not confirmed, admin cannot log in. If not required, security is slightly reduced. |
| Recommended configuration | Confirm email confirmation setting matches operational intent. If required, ensure admin's email is confirmed before relying on admin access. |
| Dashboard location | Authentication > Settings > "Enable email confirmations" |

### 3. Password policy

| Item | Finding |
|---|---|
| Current value/state | **NOT VERIFIED** — Password policy settings (minimum length, complexity, etc.) are platform-level and not visible in `auth.*` tables |
| Directly verified | **No** |
| Meets SOMA SMART requirements | **Cannot determine** |
| Potential risks | Weak password policy could allow weak admin passwords; overly strict policy could lock out legitimate users |
| Recommended configuration | Confirm password policy meets security requirements (recommend minimum 12 characters) |
| Dashboard location | Authentication > Settings > "Password policy" |

### 4. Session and refresh-token configuration

| Item | Finding |
|---|---|
| Current value/state | **NOT VERIFIED** — Session TTL and refresh token TTL are platform-level settings |
| Observed state (read-only) | `auth.sessions` count = 0; `auth.refresh_tokens` count = 0 (no active sessions currently) |
| Directly verified | **No** (TTL values not verifiable) |
| Meets SOMA SMART requirements | **Cannot determine** |
| Potential risks | Short session TTL causes frequent re-authentication; long refresh token TTL increases window for stolen token misuse |
| Recommended configuration | Confirm session TTL and refresh token TTL are appropriate for admin workflow |
| Dashboard location | Authentication > Settings > "Session lifetime" / "Refresh token lifetime" |

### 5. Redirect URL and deep-link compatibility

| Item | Finding |
|---|---|
| Current value/state | **NOT VERIFIED** — Redirect URLs are platform-level settings, not visible in database |
| Flutter configured callback | `com.example.somasmartresourcemanager://login-callback` (confirmed in `supabase_config.dart` and `deep_link_listener.dart`) |
| Flutter localhost callback | `http://localhost/login-callback` (desktop testing, confirmed in `deep_link_listener.dart`) |
| Website callback | Not configured in website source (website uses PKCE with `detectSessionInUrl: true`) |
| Directly verified | **No** — redirect URLs not stored in `auth.*` tables |
| Meets SOMA SMART requirements | **Cannot determine** — must match what's configured in Supabase Dashboard |
| Potential risks | If redirect URL not registered, password recovery links and OAuth callbacks will fail; Flutter deep-link handling may not receive the token |
| Recommended configuration | Register `com.example.somasmartresourcemanager://login-callback` (and `http://localhost/login-callback` for desktop dev) in Supabase Dashboard |
| Dashboard location | Authentication > URL Configuration > "Redirect URLs" |

### 6. Website vs Flutter redirect configuration

| Item | Finding |
|---|---|
| Website | Uses Supabase client with `detectSessionInUrl: true`, PKCE flow. Website routes do not include auth callback handling in source reviewed. The website is public-facing (browsing resources) and does not implement administrator sign-in. |
| Flutter | Implements full administrator sign-in flow with `signInWithPassword`, `verifyAdministrator` (calls `admin-session` Edge Function), password reset via `resetPasswordForEmail` with redirect to `authCallbackUrl`, and deep-link listener for `com.example.somasmartresourcemanager://login-callback` |
| Same redirect needed? | **Yes** — both should use the same Supabase project's Auth configuration. Flutter requires the custom scheme redirect; website does not require a redirect URL for public browsing. |
| Directly verified | **Partially** — Flutter callback URL confirmed in source; whether it's registered on Jerman45 not verified |

### 7. Administrator account provisioning (secure, no service-role exposure)

| Item | Finding |
|---|---|
| Current state | 1 Auth user exists (ID `1cba983c-...`, email confirmed). 0 profiles in `public.profiles`. |
| Can be done securely? | **Yes, conditionally** — Admin user can be created via Supabase Dashboard (no service-role key needed). Profile auto-provisioned by `on_auth_user_created` trigger → `handle_new_user()` (both verified present on Jerman45). Role promotion to `admin` requires controlled SQL or service-role operation (separately authorized). |
| Service-role exposure | **None** — Dashboard-based user creation does not expose service-role credentials. |
| Directly verified | User count and trigger presence verified; provisioning process not yet executed |

### 8. Settings that could prevent login, recovery, refresh, or logout

| Setting | Verified state | Risk if misconfigured |
|---|---|---|
| Email/password enabled | INFERRED enabled (email identity exists) | Login impossible if disabled |
| Email confirmation | User's email confirmed; platform requirement unknown | Login blocked for unconfirmed users if required |
| Password policy | NOT VERIFIED | Weak or overly strict passwords |
| Session TTL | NOT VERIFIED | Frequent re-auth or long-lived sessions |
| Refresh token TTL | NOT VERIFIED | Token theft window |
| Redirect URLs | NOT VERIFIED | Password recovery links and OAuth callbacks fail |
| Password recovery token | 1 `recovery_token` exists in `auth.one_time_tokens` | Recovery is functional (at least one token was issued) |
| Active sessions | 0 | No current sessions to disrupt |
| Refresh tokens | 0 | No current refresh tokens |

---

## Summary table: verified vs unverified

| Auth setting | Status | Verified? | Source |
|---|---|---|---|
| Email/password authentication | INFERRED ENABLED | Indirectly | `auth.identities` provider=`email` |
| Email confirmation (user-level) | Confirmed for existing user | Yes | `auth.users.email_confirmed_at` |
| Email confirmation (platform required) | UNKNOWN | No | Requires Management API |
| Password policy | UNKNOWN | No | Requires Management API |
| Session TTL | UNKNOWN | No | Requires Management API |
| Refresh token TTL | UNKNOWN | No | Requires Management API |
| Redirect URLs registered | UNKNOWN | No | Requires Management API |
| Password recovery functional | Likely yes (recovery token exists) | Yes | `auth.one_time_tokens` |
| `on_auth_user_created` trigger | Present | Yes | `pg_trigger` (Phase 1) |
| `handle_new_user()` function | Present | Yes | `pg_proc` (Phase 1) |
| Active sessions | 0 | Yes | `auth.sessions` |
| Refresh tokens | 0 | Yes | `auth.refresh_tokens` |

---

## Risks

1. **Cannot confirm email/password is platform-enabled** — Indirect evidence only. If disabled, administrator sign-in cannot proceed.
2. **Cannot confirm email confirmation requirement** — If required and admin email not confirmed, admin login blocked.
3. **Cannot confirm password policy** — May not meet security standards.
4. **Cannot confirm redirect URLs** — Flutter's `com.example.somasmartresourcemanager://login-callback` must be registered; password recovery will fail if not.
5. **Cannot confirm session/refresh TTL** — May affect admin session longevity.
6. **No service-role access** — Cannot use Management API to inspect or modify these settings without a token.

---

## Recommended next steps (require authorization)

1. **Access Supabase Dashboard for Jerman45** (`wpyyuvpykiwqxvzxkpvb`) and verify:
   - Authentication > Settings: Email authentications enabled, email confirmation requirement, password policy, session/refresh TTL
   - Authentication > URL Configuration: Redirect URLs include `com.example.somasmartresourcemanager://login-callback` (and `http://localhost/login-callback` for desktop dev)
2. **Provision administrator** (separately authorized):
   - Create admin Auth user via Dashboard (no service-role key needed)
   - Verify `public.profiles` row auto-created via `on_auth_user_created` trigger
   - Promote profile to `role='admin'` via controlled SQL
3. **Test admin sign-in flow**: Flutter sign-in → `admin-session` 200 → protected routes accessible

---

## Confirmation

- No users created
- No Auth settings changed
- No email templates modified
- No redirect URLs modified
- No credentials, tokens, or secrets exposed
- No functions deployed
- No website or Flutter files modified
- No administrator accounts created or promoted

**STOP: Read-only auth configuration audit complete. Report produced. Awaiting review and authorization.**
