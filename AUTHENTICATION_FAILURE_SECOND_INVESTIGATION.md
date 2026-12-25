# AUTHENTICATION FAILURE — SECOND INVESTIGATION (Read-Only)
## SOMA SMART Resource Manager

**Date:** 2026-12-23  
**Mode:** Strict read-only investigation. No source/config/DB/RLS/secret/role/deploy/auth-setting changes. No sign-in attempts. No credentials requested/exposed.

**Reported symptom:** Administrator still cannot sign in after a password was reset/established for the existing account. Earlier observed UI error: `Invalid email or password.` (current exact message not re-quoted; investigation covers full flow).

**Account (owner-provided):**
- Email: `edwardjonathan16151@gmail.com`
- User ID: `f777de6b-c117-46ee-b3ce-8cffba00c6bd`
- Project: `xjouxhpmojxpdjbqmstj` (staging)
- Providers: `email`, `google`; email confirmed; originally Google-created

---

## 1) Confirmed project identity

| Item | Evidence |
|---|---|
| Flutter default Supabase URL | `https://xjouxhpmojxpdjbqmstj.supabase.co` (`lib/core/config/supabase_config.dart`) |
| Flutter default project ref | `xjouxhpmojxpdjbqmstj` |
| Flutter publishable key | Present, redacted (`sb_publishable_...`); public client key only |
| Admin endpoints | Derived from same URL: `/functions/v1/admin-session`, `/functions/v1/admin-logout` |
| Supabase client init | `SupabaseAuthService.initialize()` uses `SupabaseConfig.url` + `SupabaseConfig.anonKey` (`lib/data/services/supabase_auth_service.dart`) |
| Overrides | Only via `--dart-define` (`SUPABASE_URL/ANON_KEY/PROJECT_REF`); no `.env`/launch config override found in repo |
| CLI linked backend | `supabase/.temp/project-ref` = `xjouxhpmojxpdjbqmstj` (website repo) |
| Windows/Android build config | No platform-specific Supabase URL/key override found (Android `local.properties` has SDK/Flutter only; no manifest OAuth callback; no Windows deeplink handler) |

**Conclusion:** The app code/config consistently targets staging `xjouxhpmojxpdjbqmstj` by default. A wrong-project runtime override cannot be ruled out without seeing the actual launch command, but no repo evidence supports it.

---

## 2) Exact current login flow

1. **UI** (`lib/presentation/screens/auth/login_screen.dart`): email + password form; trims email for validation only; calls `AuthController.signIn(email, password)`.
2. **Controller** (`lib/application/auth_controller.dart`): blocks duplicate in-flight sign-in; sets `signingIn`; calls `_repo.signInWithPassword(email,password)`; then if session exists sets `verifying` and calls `_verifySession()`; returns error message or null.
3. **Service sign-in** (`SupabaseAuthService.signInWithPassword`): `Supabase.initialize()` if needed; calls `client.auth.signInWithPassword(email: email.trim(), password: password)`; maps session; throws mapped `AuthFailure` on `AuthException`.
4. **Service verification** (`verifyAdministrator`): refreshes session if near expiry; GET `admin-session` with `Authorization: Bearer <accessToken>`; maps 200->authorized, 401->refresh once then retry once then unauthorized, 403->forbidden, 5xx/network/timeout->transient verification unavailable.
5. **Controller post-verify**: authenticated on success; authorizationDenied on forbidden; verificationUnavailable on transient; unauthenticated+clear local session on real unauthorized/expired.
6. **Session restore**: on startup/subscription, loads current session; if present verifies; transient failure preserves local session but blocks access (`verificationUnavailable`).

---

## 3) Error mapping (critical)

`SupabaseAuthService._toAuthFailure`:
- `invalid login credentials` (message contains, case-insensitive) => **`Invalid email or password.`** (`invalid_credentials`)
- `email not confirmed` => `Email is not confirmed...`
- `over_email_send_rate_limit` / `rate limit` => rate-limit message
- any other `AuthException` => `Sign-in failed: ${e.message}` (raw Supabase message surfaced)

Also catches `SocketException`/`TimeoutException` => network sign-in error.

**Implication:** The exact `Invalid email or password.` UI string means Supabase Auth returned an invalid-credentials-class response. A different Supabase Auth error (provider disabled, etc.) would usually surface as `Sign-in failed: ...` unless it also contains `invalid login credentials`.

---

## 4) Backend contract compatibility (local reviewed implementation)

- `admin-session` (`supabase/functions/admin-session/index.ts`) uses `requireAdminAuth` with `GET, POST, OPTIONS`; returns 200 `{ok:true,user_id,email,admin_profile_id,role}` for valid admin.
- `_shared/auth.ts` requires allowed origin (or missing origin for native), Bearer token, server-side `getUser(token)`, then DB `profiles.role==='admin'`. Returns 401 for missing/invalid/expired token; 403 for non-admin/missing profile.
- Flutter sends GET with Bearer token to configured staging URL. **Compatible.**
- Deployed staging functions were smoke-tested after Phase 2D.10: missing/invalid token => 401 (no 500).

No evidence of Flutter/backend contract mismatch.

---

## 5) Possible causes (ranked)

### Rank 1 — Password reset applied to wrong project/account (most likely given evidence)
- The app targets staging `xjouxhpmojxpdjbqmstj`. The admin account exists there.
- Owner confirmed a password was reset, but symptom remains the same invalid-credentials message.
- Earlier identity confusion existed (Jerman45's Project vs SOMA SMART STAGING). A reset performed in the wrong project or for a different user would leave the staging account's password unchanged.
- **Manual verification required (Dashboard):** confirm the password was reset for user `f777de6b-c117-46ee-b3ce-8cffba00c6bd` in project `xjouxhpmojxpdjbqmstj` (Auth > Users > that user).

### Rank 2 — Password sign-in still failing for the correct account (unknown credential state)
- If reset was in correct project, Supabase may still reject password (e.g., password not actually set by the chosen flow, or operator entering different password). Cannot be verified from code.
- Supabase generic invalid-credentials response makes this indistinguishable client-side.

### Rank 3 — Email/password provider disabled or restricted in staging Supabase Auth
- Would need dashboard verification. Some configurations may return invalid-credentials-like or explicit errors; current mapping would show raw message for non-"invalid login credentials" cases.
- Manual check: Auth Providers > Email enabled; password sign-ins allowed.

### Rank 4 — Runtime app pointed to a different project than repo default
- No repo evidence. Possible only if launched with `--dart-define` overrides. Would explain "reset in staging but app uses other project". Manual check: confirm actual run command/build args.

### Rank 5 — Input handling issue (low)
- Email is trimmed before sign-in (good). Password is passed as-is (correct; spaces could be intentional, but accidental trailing whitespace from paste is possible). Not provable.
- No evidence of case/whitespace mangling beyond trim.

### Rank 6 — Auth succeeds but admin-session fails (lower, but must distinguish)
- Would produce **different UI** (`Verification unavailable`, `Access denied`, or expired-session message), not `Invalid email or password`.
- Only possible if user reports "login problem remains" but actual message changed. Needs exact current message/screenshot text (no secrets).

---

## 6) Differences between expected and actual behavior

| Expected | Actual (reported) |
|---|---|
| Admin enters valid staging email+password | UI shows `Invalid email or password.` |
| Supabase password sign-in returns session for valid credentials | Supabase appears to return invalid-credentials AuthException (per mapping) |
| After sign-in, app verifies admin via admin-session | Verification likely never reached (would show different message) |

---

## 7) Remaining facts requiring manual Supabase Dashboard verification

1. In project `xjouxhpmojxpdjbqmstj`, open Auth > Users > `edwardjonathan16151@gmail.com` (`f777de6b-c117-46ee-b3ce-8cffba00c6bd`): confirm providers and that a password was actually set/reset for this exact user in this exact project.
2. Confirm Email provider is enabled and password sign-in is allowed for the project.
3. Confirm no Auth rate limit / ban / lockout state for this user.
4. Confirm the operator is running the app without `--dart-define` overrides pointing to another project (or that overrides also target `xjouxhpmojxpdjbqmstj`).
5. Confirm the exact current error text shown by the app now (same `Invalid email or password.` or different).

Do not share passwords/tokens.

---

## 8) Smallest safe correction

**Smallest safe correction (after manual confirmation):** in Supabase Dashboard for **staging project `xjouxhpmojxpdjbqmstj`**, reset/set password for the exact user `f777de6b-c117-46ee-b3ce-8cffba00c6bd` (email `edwardjonathan16151@gmail.com`) using "Send password recovery" or admin-set-password flow; ensure it is this project/user, not Jerman45's Project. Then test sign-in on Windows.

No code change. No DB/RLS/role change. No account creation.

If the error message is actually different now (not invalid-credentials), next correction depends on that message.

---

## 9) Safe diagnostic evidence (if code change later approved)

Temporary debug-only logging (no secrets) should record:
- "auth: signIn start" (email domain only or masked email)
- "auth: signIn success, session present=true/false userId=<id>"
- "auth: signIn AuthException code=<e.code> status=<e.status> message=<safe message>"
- "auth: verify admin-session start"
- "auth: verify admin-session status=<http status> code=<error code>"
- "auth: verify result=authenticated/denied/unauthorized/transient"

Never log password, access/refresh tokens, Authorization header, service-role key, anon key.

---

## 10) Test plan (Windows and Android)

### Windows
1. Confirm app launched without overriding Supabase defines (or overrides point to staging).
2. Sign in with `edwardjonathan16151@gmail.com` and the newly set staging password.
3. Expected: sign-in succeeds -> admin-session 200 -> dashboard.
4. If fails: capture exact UI message and (if debug logging approved) safe error code/status.

### Android
1. Install debug build using same staging defaults (or same dart-defines).
2. Same sign-in test.
3. Confirm no platform-specific config difference (manifest has no OAuth callback; not needed for password flow).

### Distinguish stages
- `Invalid email or password.` => Supabase Auth rejected password sign-in.
- `Email is not confirmed...` => auth provider state.
- `Access denied` / 403 => sign-in succeeded but profile/role not admin.
- `Verification unavailable` => sign-in may have succeeded but admin-session verification failed transiently/network/server.
- `session expired/invalid` => token verification issue.

---

## 11) What is required

- **Most likely:** account-level/project-level correction in Supabase Dashboard (reset password for the correct staging user in the correct project). No code change.
- **Possible:** Supabase Auth configuration check (email provider/password sign-in enabled) — config change only if confirmed misconfigured.
- **Code change:** not indicated by current evidence unless a different error class is observed. If needed later, only add safe diagnostic logging or improve non-credential error mapping.

**Verified facts vs hypotheses:** Project targeting, flow, and error mapping are verified from code. The exact failing Supabase-side condition (wrong project reset vs password not set vs provider setting) is a hypothesis requiring manual Dashboard verification.

**Stop. No fixes implemented. No deployment.** 
