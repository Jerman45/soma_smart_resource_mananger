# PASSWORD RECOVERY IMPLEMENTATION REPORT
## SOMA SMART Resource Manager

**Date:** 2026-12-24  
**Scope:** Local Flutter implementation + local verification only. No Supabase dashboard/DB/RLS/Edge Function/public-website changes. No secrets exposed.

**Project:** `D:\jprojects\soma_smart_resource_mananger`  
**Staging Supabase:** `xjouxhpmojxpdjbqmstj` (`https://xjouxhpmojxpdjbqmstj.supabase.co`)  
**Existing admin account (unchanged):** `edwardjonathan16151@gmail.com` (`f777de6b-c117-46ee-b3ce-8cffba00c6bd`)

---

## 1) Files created / modified

### Modified
- `pubspec.yaml` - added explicit `app_links: ^6.4.1` (already present transitively) for deep-link callback handling.
- `lib/core/config/supabase_config.dart` - added explicit `authCallbackUrl` (`SUPABASE_AUTH_CALLBACK_URL` dart-define, default `com.example.somasmartresourcemanager://login-callback`).
- `lib/domain/repositories/auth_repository.dart` - added `AuthEventType/AuthEvent`, `requestPasswordResetEmail`, `updatePassword`, `handleAuthCallbackUri`, and `authEvents()` stream.
- `lib/data/services/supabase_auth_service.dart` - implemented Supabase `resetPasswordForEmail(redirectTo: ...)`, callback handling via `getSessionFromUrl()`, password update via `updateUser(UserAttributes(password: ...))`, typed auth events; keeps secure local storage, no token/password logging.
- `lib/data/services/noop_auth_service.dart` - updated to satisfy new interface.
- `lib/application/auth_controller.dart` - added recovery states (`passwordRecovery`, `passwordResetting`), request/reset/cancel/callback handlers; blocks admin verification/navigation during recovery; signs out local session after successful password update so user must sign in normally and pass server-side admin verification.
- `lib/app/router.dart` - added `/reset-password` route and redirect guard for recovery mode.
- `lib/app/app.dart` - wrapped app with deep-link listener.
- `lib/presentation/screens/auth/login_screen.dart` - added "Forgot password?" flow (email dialog, generic success message, no account-existence disclosure).
- `lib/presentation/screens/settings/settings_screen.dart` - added recovery status labels.
- `android/app/src/main/AndroidManifest.xml` - added deep-link intent filter for `com.example.somasmartresourcemanager://login-callback`.
- `windows/runner/main.cpp` - registers per-user custom URL protocol (HKCU) and single-instance handoff/focus.

### Created
- `lib/app/deep_link_listener.dart` - listens for initial/stream deep links via `app_links` and forwards auth callbacks to controller.
- `lib/presentation/screens/auth/reset_password_screen.dart` - recovery-only new-password screen (new password + confirmation, validation, visibility toggles, busy/error states, cancel).
- `test/auth_controller_test.dart` updated with password-recovery coverage.
- `test/router_redirect_test.dart` updated with recovery route redirect coverage.
- `test/auth_service_contract_test.dart` updated with callback config assertion.
- `test/widget_test.dart` updated fake to new auth interface.

---

## 2) Recovery architecture

1. User clicks **Forgot password?** on login screen and enters email.
2. App calls Supabase `resetPasswordForEmail(email, redirectTo: SupabaseConfig.authCallbackUrl)`.
3. UI shows generic success message (does not reveal whether account exists).
4. User opens email recovery link on target device.
5. OS opens app via custom scheme (`com.example.somasmartresourcemanager://login-callback`).
6. `DeepLinkListener` receives URI (initial link or stream) and passes it to `AuthController.handleAuthCallbackUri()`.
7. `SupabaseAuthService.handleAuthCallbackUri()` calls `Supabase.auth.getSessionFromUrl(uri)`.
8. Supabase emits `AuthChangeEvent.passwordRecovery`; `AuthController` enters `passwordRecovery` state and routes to `/reset-password` (no admin verification, no dashboard access).
9. User sets new password + confirmation; app calls `Supabase.auth.updateUser(UserAttributes(password: ...))`.
10. On success, app signs out local recovery session and returns to login with success message. User must sign in normally; existing server-side `admin-session` admin verification remains required.

---

## 3) Android callback configuration

- **ApplicationId/namespace (actual):** `com.example.soma_smart_resource_mananger` (from `android/app/build.gradle.kts`).
- **Deep link registered (AndroidManifest):**
  - action: `android.intent.action.VIEW`
  - categories: `DEFAULT`, `BROWSABLE`
  - data: `scheme="com.example.somasmartresourcemanager" host="login-callback"`
- **Redirect URI to register in Supabase:** `com.example.somasmartresourcemanager://login-callback`
- **SDK compatibility:** `supabase_flutter ^2.18.5` (lock 2.18.5) with `app_links` 6.4.1; deep link handled via `getSessionFromUrl()`.

---

## 4) Windows callback configuration

- **Scheme:** `com.example.somasmartresourcemanager`
- **Redirect URI:** `com.example.somasmartresourcemanager://login-callback`
- **Registration:** `windows/runner/main.cpp` registers per-user protocol at startup under `HKCU\Software\Classes\com.example.somasmartresourcemanager` (no admin rights). Command: `"<exe>" "%1"`.
- **Launch handling:** app passes command-line args to Flutter/Dart; `app_links` receives initial link and `DeepLinkListener` forwards callback URI to Supabase `getSessionFromUrl()`.
- **Single-instance:** mutex `SomaSmartResourceManager.SingleInstance`; if already running, existing window is focused.
- **Limitation (important):** when the app is already running, the second-instance URL is not forwarded into the running Flutter `app_links` stream by this native code. The existing window is focused; for deterministic recovery in that case, close the app or click the recovery link when the app is not running. The "app not already running" case is handled.

---

## 5) Exact Supabase dashboard settings required (manual)

In Supabase project `xjouxhpmojxpdjbqmstj` (SOMA SMART STAGING):

1. **Authentication > URL Configuration > Redirect URLs**: add
   - `com.example.somasmartresourcemanager://login-callback`
2. **Authentication > URL Configuration > Site URL**: do **not** change for this mobile/desktop recovery flow (keep existing public website/site setting unless you have verified reason).
3. **Authentication > Providers > Email**: ensure Email provider is enabled and password recovery/email sign-in is allowed (manual confirmation only; not changed by code).
4. **Email template (optional but recommended):** confirm Reset Password template uses the default `{{ .ConfirmationURL }}` link.

No remote Supabase settings were changed by this implementation.

---

## 6) Security considerations

- No passwords, access tokens, refresh tokens, service-role keys, or full auth headers logged.
- Recovery email UI uses generic success/failure messaging (no account existence disclosure).
- Recovery session does **not** grant admin access; recovery state routes only to password reset screen.
- Password update requires active recovery session; on success local session is cleared and user must sign in again.
- Existing server-side `admin-session` verification (`requireAdminAuth`, Bearer token, DB `profiles.role='admin'`) remains unchanged and required.
- Existing 401/403/transient handling preserved.
- No service-role key added to Flutter; anon/publishable config remains public-only.
- No DB/RLS/role/account changes.

---

## 7) Tests executed (actual)

| Command | Result |
|---|---|
| `flutter pub get` | PASS (deps resolved) |
| `flutter analyze` | PASS (no errors/warnings; 45 info-level issues remain, including pre-existing SDK deprecation infos) |
| `flutter test` | PASS (`+35: All tests passed!`) |

New/updated test coverage includes: reset-email request success/failure, recovery event routing state, password update success, password update failure with valid session, missing recovery session, invalid/expired recovery callback, router redirect to `/reset-password`, config callback URL assertion.

---

## 8) Windows build result

- `flutter build windows` - **PASS**
- Output: `build\windows\x64\runner\Release\soma_smart_resource_mananger.exe`

## 9) Android build result

- `flutter build apk --debug` - **PASS** (Gradle task completed)
- Output: `build\app\outputs\flutter-apk\app-debug.apk`

---

## 10) Remaining manual configuration / testing

1. Add redirect URL `com.example.somasmartresourcemanager://login-callback` in Supabase Auth Redirect URLs (staging).
2. Confirm Email provider/password recovery is enabled in staging.
3. Manual end-to-end test on Android: request reset, open email link, app opens to reset screen, set new password, sign in with new password, confirm admin-session verification succeeds.
4. Manual end-to-end test on Windows: same flow; prefer opening link when app is not already running (see limitation above).
5. Confirm expired/invalid link shows safe error and does not grant access.
6. Do not deploy/public-site/DB/RLS/role changes as part of this task.
