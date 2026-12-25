# ADMIN LOGIN ROOT CAUSE INVESTIGATION (Read-Only)
## SOMA SMART Resource Manager

**Date:** 2026-12-23  
**Mode:** Strict read-only. No source/config/DB/RLS/secret/role/deploy changes. No sign-in attempts. No credentials requested or exposed.

**Reported symptom:** Flutter app shows `Invalid email or password.` when signing in with `edwardjonathan16151@gmail.com`.

**Confirmed account facts (provided by owner):**
- Email: `edwardjonathan16151@gmail.com`
- User ID: `f777de6b-c117-46ee-b3ce-8cffba00c6bd`
- Providers: `email`, `google`
- Email confirmed: yes
- Original sign-in method: Google

---

## 1) Verified facts (code/config evidence)

### Target project
- `lib/core/config/supabase_config.dart` defaults to staging:
  - URL: `https://xjouxhpmojxpdjbqmstj.supabase.co`
  - Project ref: `xjouxhpmojxpdjbqmstj`
  - Publishable anon key present (redacted)
  - Endpoints: `.../functions/v1/admin-session`, `.../functions/v1/admin-logout`
- `SupabaseAuthService` initializes Supabase with these same values and labels status `Supabase Auth (staging)`.
- No other project ref found in Flutter source.

### Actual auth flow implemented
1. `LoginScreen` (`lib/presentation/screens/auth/login_screen.dart`) collects **email + password** only. No Google/OAuth button or flow.
2. `_submit()` calls `AuthController.signIn(email, password)`.
3. `AuthController.signIn()` (`lib/application/auth_controller.dart`): sets `signingIn` -> calls `AuthRepository.signInWithPassword()` -> if session exists calls `verifyAdministrator()` (server-side `admin-session`) -> authenticated only on success.
4. `SupabaseAuthService.signInWithPassword()` (`lib/data/services/supabase_auth_service.dart`): calls `Supabase.instance.client.auth.signInWithPassword(email: email.trim(), password: password)`.
5. On `AuthException` with message containing `invalid login credentials` (case-insensitive), it throws `AuthFailure('Invalid email or password.', code: 'invalid_credentials')`.
6. Other auth exceptions are mapped to `Email is not confirmed...`, `Too many sign-in attempts...`, or the raw message.

### Session/verification behavior
- Session persistence uses `SecureLocalStorage` (`flutter_secure_storage`) via Supabase `authOptions`.
- After sign-in, app verifies admin via `GET /functions/v1/admin-session` with Bearer access token.
- Authorization/verification failures produce different UI states/messages (`Access denied`, `Verification unavailable`, session expired) — not `Invalid email or password`.

### OAuth/Google configuration in app
- `pubspec.yaml` includes `supabase_flutter` only; no `google_sign_in` / appauth package.
- No `signInWithOAuth` / `signInWithIdToken` / Google provider call in Dart source.
- Android `AndroidManifest.xml` has no Supabase/Google OAuth callback intent filter (only launcher intent).
- Windows runner has no custom OAuth/deeplink handler evidence (`win32_window.cpp` only standard window proc; no supabase callback handling).
- Supabase initialize uses PKCE + `detectSessionInUrl: true` (compatible with OAuth callback handling in general) but there is no OAuth initiation path in UI/code.

---

## 2) Exact root-cause assessment

### What the error means in this codebase
The displayed message `Invalid email or password.` is produced **only** by the local mapping in `SupabaseAuthService.signInWithPassword()` when Supabase Auth returns an `AuthException` whose message contains `invalid login credentials`.

### Most likely cause (evidence-supported)
**The account exists in the correct staging project but does not have a usable password for password-grant sign-in (Google-original account / password not set or not known), so Supabase Auth rejects `signInWithPassword` with invalid credentials.**

Why this fits:
- The app targets the correct staging project (`xjouxhpmojxpdjbqmstj`).
- The account is confirmed to exist in that staging project (same email/user id).
- The account has `google` provider and was originally Google sign-in; `email` provider presence does not prove a password is set/known.
- The app only attempts password auth and has no Google sign-in path.
- Supabase password sign-in failure for this case surfaces as invalid credentials, which the app maps to the exact observed message.

### What is not the cause (based on evidence)
- **Not wrong Supabase project:** Flutter config/defaults and endpoint URLs point to `xjouxhpmojxpdjbqmstj`.
- **Not admin-session / Edge Function rejection:** that happens after successful Supabase sign-in and would show different messages.
- **Not email-unconfirmed:** code would show "Email is not confirmed..." and account is reported confirmed.
- **Not missing Flutter Supabase config:** missing config throws a config error before sign-in.

---

## 3) Unresolved questions (cannot prove read-only)

- Whether the `email` provider on this user currently has a password hash set (cannot inspect Supabase Auth admin data safely from here without remote privileged access; do not do it).
- Whether the operator-entered password is simply wrong for an actually-password-enabled account.
- Whether staging Supabase Auth provider settings (Google/email) are configured as intended for this admin workflow (dashboard setting; not locally verifiable).
- Whether Google OAuth redirect URLs are configured for Android/Windows in Supabase dashboard (not locally verifiable).

These do not block the diagnosis: the immediate blocker is that the app only supports password sign-in and the observed Supabase response is invalid-credentials.

---

## 4) Smallest safe recommended correction (no implementation performed)

**Smallest safe correction (preferred for this project phase):** set a known password for the existing staging admin user (`f777de6b-c117-46ee-b3ce-8cffba00c6bd`) via Supabase Dashboard Auth admin action (password reset / set password), then retry password sign-in in the existing Flutter flow. No code/DB schema/RLS/role changes.

Why this is smallest/safest:
- Preserves existing architecture (password + server-side admin-session verification).
- No OAuth client config/deep-link changes.
- No account/role changes.
- Works on Windows and Android with current code.

**Alternative (larger, not smallest):** add Supabase Google OAuth sign-in to Flutter + platform redirect/deep-link configuration + Supabase provider redirect config. This is more work and platform-sensitive; not needed to unblock admin access.

**Do not** create a second admin account or alter roles.

---

## 5) Recommendation

Treat this as an **authentication method mismatch / missing usable password for a Google-origin admin account**, not as a Flutter staging wiring defect. Apply the password-reset/set-password admin action in Supabase Dashboard for the existing account, then rerun Phase 2D.11 live validation.

*Read-only investigation only. No changes made.*
