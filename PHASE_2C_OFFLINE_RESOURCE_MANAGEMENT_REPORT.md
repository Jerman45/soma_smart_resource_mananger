# PHASE 2C — Offline Resource Management Report
## SOMA SMART Resource Manager

**Date:** 2026-12-21  
**Project:** `D:\jprojects\soma_smart_resource_mananger`  
**Scope:** Phase 2C only (offline resource preparation/management). No Phase 2D started.

---

## 1) Mandatory inspection summary (completed before implementation)

Inspected: existing source, SQLite schema/repository, Riverpod providers, router, all 8 screens, and tests.

### Already implemented (preserved)
- Phase 2B foundation: Flutter/Riverpod/GoRouter/Material 3 layered app, 8-screen shell, Windows/Android platform scaffolding.
- Local SQLite draft table + basic list/save/delete/count repository.
- Add Resource form with required-field validation and local save.
- Offline Drafts basic list/delete/empty state.
- Upload Queue/Sync Manager placeholders (no real sync/upload).
- Passing smoke test and Windows build baseline from Phase 2B.

### Gaps addressed in Phase 2C
- No edit/open draft details flow.
- Files were stored as original picked paths (not app-managed copies).
- No incomplete-vs-ready-for-upload distinction.
- No drafts search.
- No duplicate-draft warning.
- No DB migration path for schema evolution.
- No managed-file cleanup / missing-file handling.

---

## 2) Implementation plan

Saved before implementation:
- `PHASE_2C_OFFLINE_RESOURCE_MANAGEMENT_PLAN.md`

---

## 3) Features implemented

### Resource draft management
- Create resource drafts (local only).
- Display saved drafts (local SQLite).
- Open/view draft details (`/offline-drafts/:id`).
- Edit existing drafts (`/add-resource?draftId=...`).
- Save updated drafts.
- Delete drafts with confirmation.
- Required-field validation (title, subject, category).
- "Mark ready for upload (local)" action validates required metadata + existing local resource file.
- Useful success/error SnackBar messages.
- Duplicate prevention: create flow warns when a similar draft exists (same normalized title/subject/category/file name) and requires confirmation.

### Local file management
- File picker kept (existing dependency/API updated for installed version).
- Supported resource file picker types include PDF and other explicitly supported educational formats: `pdf, doc, docx, ppt, pptx, xls, xlsx, txt, png, jpg, jpeg, mp4, mp3`.
- Optional cover image picker (image).
- Selected files are copied into app-managed local storage under app support directory: `managed_drafts/<draftId>/...`.
- Stable managed local file references stored in SQLite (`file_path`, `cover_image_path`) plus original names/size metadata.
- Editing preserves existing managed files unless replaced/cleared.
- Legacy Phase 2B external file references are migrated/copied into managed storage on save when possible (non-destructive to source file).
- Missing/inaccessible files handled gracefully (UI warning, no crash; cannot mark ready if file missing).
- Delete removes only the draft's own managed folder/files (not shared with other drafts; avoids deleting other records' files).
- File existence validated before marking draft ready.
- No Supabase upload.

### Offline Drafts screen (complete management UI)
- Shows draft title, subject/category, document type, last updated, status.
- Search by title/subject/category/type.
- Open/detail action, Edit action, Delete action with confirmation.
- Useful empty states (no drafts / no search results).
- Missing local file indicator.
- Clearly distinguishes **Incomplete draft** vs **Ready for upload** (local only).

### Upload Queue / Sync Manager (prepared only)
- Upload Queue shows locally prepared "Ready for upload" items as **not uploaded** and shows no active upload engine.
- Sync Manager explicitly states sync is not connected and no resources are uploaded.
- No real uploads, no automatic sync, no background network operations, no fake success.

---

## 4) SQLite reliability / schema changes

### Schema (v2, safe migration)
- DB version bumped `1 -> 2`.
- Non-destructive `onUpgrade` migration adds columns only (no table drop, no data discard):
  - `original_file_name TEXT`
  - `original_cover_name TEXT`
  - `file_size_bytes INTEGER`
- Migration checks column existence before ALTER TABLE.
- Added indexes: `idx_resource_drafts_updated_at`, `idx_resource_drafts_status`.
- Existing v1 rows are preserved (including legacy `status='localDraft'` and existing file paths).

### Data compatibility
- Legacy `localDraft` status is mapped to `incomplete` in model parsing (safe/backward-compatible).
- Existing draft records remain readable after migration.

### Repository/service safety
- `LocalDraftRepository` supports `getDraftById`, duplicate lookup, and delete transaction for DB row removal.
- Managed file deletion is scoped to the draft's own managed folder.
- File copy/import validates source existence and copies into managed storage.

---

## 5) Files created and modified

### Created
- `PHASE_2C_OFFLINE_RESOURCE_MANAGEMENT_PLAN.md`
- `PHASE_2C_OFFLINE_RESOURCE_MANAGEMENT_REPORT.md`
- `lib/data/local/local_file_storage_service.dart`
- `lib/presentation/screens/offline_drafts/draft_detail_screen.dart`
- `test/resource_draft_model_test.dart`
- `test/app_database_migration_test.dart`

### Modified
- `lib/domain/models/resource_draft.dart`
- `lib/domain/repositories/draft_repository.dart`
- `lib/data/local/app_database.dart`
- `lib/data/local/local_draft_repository.dart`
- `lib/application/providers.dart`
- `lib/app/router.dart`
- `lib/presentation/screens/add_resource/add_resource_screen.dart`
- `lib/presentation/screens/offline_drafts/offline_drafts_screen.dart`
- `lib/presentation/screens/upload_queue/upload_queue_screen.dart`
- `lib/presentation/screens/sync_manager/sync_manager_screen.dart`
- `lib/presentation/screens/dashboard/dashboard_screen.dart`
- `test/widget_test.dart` (kept compatible smoke test; no Phase 2C regression)

### Not changed (by constraint)
- No public SOMA SMART website files.
- No Supabase DB tables/migrations/RLS/secrets/admin roles/Edge Functions.
- No fake authentication.
- No real resource uploads/sync.

---

## 6) Tests performed and actual results

### Static analysis
Command: `flutter analyze`
- Result: **20 issues found** (all **info**-level; **0 warnings, 0 errors**)
- Notes: all remaining infos are the same Flutter SDK/environment deprecation notice for `package:flutter/material.dart` on Flutter 3.50.3/Dart 3.14.3 (`material_ui` suggestion). Phase 2C warnings/errors were fixed.

### Automated tests
Command: `flutter test`
- Result: **All tests passed** (`+7`)
- Coverage added/kept:
  - `test/resource_draft_model_test.dart` (legacy status mapping + new field round-trip)
  - `test/app_database_migration_test.dart` (v1->v2 migration preserves existing rows/data; adds new columns)
  - `test/widget_test.dart` (desktop shell/dashboard smoke test)

### Windows build
Command: `flutter build windows`
- Result: **PASS**
- Output: `√ Built build\windows\x64\runner\Release\soma_smart_resource_mananger.exe`

### Android build
Command: `flutter build apk --debug`
- Result: **FAIL (environment/toolchain constraint)**
- Error: Android Gradle Plugin version in project (`9.1.0`) is lower than Flutter's minimum supported version (`9.1.1`).

Retry/validation attempts (requested): `flutter build apk --debug --android-skip-build-dependency-validation`
- Result: **FAIL (environment/Gradle incremental cache issue, not Phase 2C Dart code)**
- Error: `Could not close incremental caches ... build\android_file_picker\kotlin\compileDebugKotlin\cacheable\caches-jvm\jvm\kotlin ...` during Kotlin compile.
- Attempts made: after initial failure, ran `flutter clean`, stopped Gradle daemons, removed locked `build/` (the previously launched Windows Release exe was locking build files), retried again; same Kotlin incremental cache close error recurred.
- Limitation: Android APK build could not be completed in this environment due AGP version check + subsequent Gradle/Kotlin incremental cache failure. No Android/Gradle project changes were made.

---

## 7) Screenshots

- Not captured in this CLI session (no automated screenshot capture run). Windows build succeeded; app was previously launchable in Phase 2B.

---

## 8) Known limitations

- No real backend auth/upload/sync (intentional). Sync not connected.
- Android debug APK build not validated to completion in this environment (AGP/toolchain + Gradle Kotlin incremental cache issue; see exact results above).
- `flutter analyze` still reports SDK-level `material.dart` deprecation infos on this Flutter build (not Phase 2C code errors).
- Duplicate prevention is a confirmation guard (normalized metadata/file-name match), not a hard global unique constraint.
- File existence checks use local filesystem checks at view/save time; if a user deletes managed files externally, the app reports missing file but cannot recover the original source.
- No automated screenshot artifacts.

---

## 9) Stop point

Phase 2C implementation and local validation completed to the limits of the environment. **No Phase 2D started.** Awaiting review and explicit approval.
