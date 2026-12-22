# PHASE 2C — Android Build Compatibility Fix Report
## SOMA SMART Resource Manager

**Date:** 2026-12-21  
**Project:** `D:\jprojects\soma_smart_resource_mananger`  
**Scope:** Android build compatibility fix only (no app business logic/DB/Supabase/website changes, no Phase 2D)

---

## 1) Inspection (versions / config)

### Toolchain / environment
- Flutter: **3.50.3** (stable, 493b58a7f9)
- Dart: **3.14.3**
- Java: **OpenJDK 25.0.4.1 LTS** (Temurin-25.0.4.1+1)
- Gradle wrapper: **9.3.1** (`android/gradle/wrapper/gradle-wrapper.properties`)

### Android Gradle config (before fix)
- `android/settings.gradle.kts`:
  - `com.android.application` = **9.1.0** (apply false)
  - `org.jetbrains.kotlin.android` = **2.4.0** (apply false)
  - `dev.flutter.flutter-plugin-loader` = 1.0.0
- `android/gradle.properties`: `android.newDsl=false`, `android.builtInKotlin=false`, AndroidX enabled
- `android/app/build.gradle.kts`: uses Flutter plugin; Java/Kotlin target 17; no custom dependency changes
- `android/build.gradle.kts`: standard repo/buildDir config

### Relevant dependency
- `file_picker: 13.6.3` (resolved) with transitive `android_file_picker: 2.4.1` (plugin Kotlin compile participant)

---

## 2) Root cause analysis

### Issue A — AGP version check failure (confirmed)
- **Observed:** `flutter build apk --debug` failed with:
  - "Your project's Android Gradle Plugin version (Android Gradle Plugin version 9.1.0) is lower than Flutter's minimum supported version of Android Gradle Plugin version 9.1.1."
- **Actual cause:** `android/settings.gradle.kts` pinned AGP to **9.1.0**, but Flutter 3.50.3 build dependency validation requires **>= 9.1.1**.
- **Fix:** Minimal bump to AGP **9.1.1** in `settings.gradle.kts`.

### Issue B — Kotlin incremental cache close error (confirmed)
- **Observed (repeated):** Gradle build failed during Kotlin compile with:
  - `A failure occurred while executing org.jetbrains.kotlin.compilerRunner.btapi.BuildToolsApiCompilationWork`
  - `java.lang.Exception: Could not close incremental caches in D:\jprojects\soma_smart_resource_mananger\build\android_file_picker\kotlin\compileDebugKotlin\cacheable\caches-jvm\jvm\kotlin: class-fq-name-to-source.tab, source-to-classes.tab, internal-name-to-source.tab`
- **Context:** occurred while compiling plugin Kotlin code (`android_file_picker`), reproduced after retries/clean; also affected by stale locked build artifacts from a previously launched Windows Release exe (locks cleared). Error persisted after clean build directory.
- **Actual cause (practical):** Windows/Kotlin incremental compilation cache close/locking issue in the Gradle Kotlin incremental cache (environment/toolchain interaction), not application Dart/Flutter business logic.
- **Fix (minimal build-config workaround):** disabled Kotlin incremental compilation in `android/gradle.properties` (`kotlin.incremental=false`). This does **not** bypass Flutter/Android build validation and does **not** change app code/dependencies.

### Notes
- After successful build, Flutter emitted **warnings** (not failures) that support will soon be dropped for AGP 9.1.1 and Kotlin 2.4.10 (resolved). No further version bump applied to keep change minimal/risk-controlled.

---

## 3) Minimal safe correction plan (before changes)

1. Bump AGP only (`9.1.0` -> `9.1.1`) in `android/settings.gradle.kts`.
2. Add `kotlin.incremental=false` in `android/gradle.properties` to avoid the Windows Kotlin incremental cache-close failure.
3. Run `flutter clean` (justified: stale/locked previous build artifacts and Gradle cache state).
4. Run `flutter pub get`.
5. Run `flutter build apk --debug` (without validation-bypass flag).
6. Run `flutter analyze` and `flutter test`.
7. Record actual results.

No app logic, DB schema/migrations, Supabase, website, or unrelated dependency changes.

---

## 4) Files modified

- `android/settings.gradle.kts` (AGP version bump 9.1.0 -> 9.1.1)
- `android/gradle.properties` (added `kotlin.incremental=false` workaround comment + setting)

No other source/config files modified.

---

## 5) Commands executed and actual results

1. Inspection
   - `flutter --version` (PASS; Flutter 3.50.3 / Dart 3.14.3)
   - `java -version` (PASS; Temurin OpenJDK 25.0.4.1 LTS)
   - Read: `android/settings.gradle.kts`, `android/gradle/wrapper/gradle-wrapper.properties`, `android/app/build.gradle.kts`, `android/build.gradle.kts`, `android/gradle.properties`

2. Build/config fix validation
   - `flutter clean` (PASS; justified)
   - `flutter pub get` (PASS; dependencies resolved, no unrelated upgrades)
   - `flutter build apk --debug` (**PASS**)
     - Actual result: `√ Built build\app\outputs\flutter-apk\app-debug.apk`
     - Gradle task: `Running Gradle task 'assembleDebug'... 256.1s`
     - Warnings only (no failure): Flutter will soon drop support for AGP 9.1.1 and Kotlin 2.4.10 (resolved)

3. Post-fix checks
   - `flutter analyze` (PASS for code health; **20 info issues, 0 warnings, 0 errors** — existing Flutter SDK `material.dart` deprecation infos only)
   - `flutter test` (**PASS**; `00:06 +7: All tests passed!`)

---

## 6) Constraints confirmation

- No application business logic changed.
- No SQLite schema or migrations changed.
- No Supabase configuration/backend changed.
- No public SOMA SMART website changed.
- No unrelated dependencies upgraded.
- No permanent validation bypass used (build succeeded without `--android-skip-build-dependency-validation`).
- Phase 2D not started.

**Status:** Android build compatibility fix applied and validated. Stopped for review.
