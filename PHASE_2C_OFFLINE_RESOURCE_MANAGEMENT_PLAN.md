# PHASE 2C — Offline Resource Management Plan
## SOMA SMART Resource Manager

**Date:** 2026-12-21  
**Project:** `D:\jprojects\soma_smart_resource_mananger`  
**Scope:** Complete reliable offline resource preparation/management (no backend/sync/upload/auth changes)

## 1) Inspection summary (before implementation)

### Already implemented (preserve)
- Flutter/Riverpod/GoRouter/Material 3 layered foundation and 8-screen shell.
- Local SQLite DB (`resource_drafts`) with basic create/list/delete/count via `LocalDraftRepository`.
- Add Resource form with required title/subject/category validation and local draft save.
- Offline Drafts list (local-only), delete confirmation, basic empty state.
- Upload Queue / Sync Manager placeholders clearly stating no real sync/upload.
- Windows build + widget smoke test passed in Phase 2B.

### Gaps to complete for Phase 2C
- No edit/open draft details flow; Add Resource only creates new drafts.
- File picker stores original device path only (not copied to app-managed storage).
- No managed-file cleanup/reference-safety rules; no missing-file handling.
- No incomplete-vs-ready-for-upload distinction (only `localDraft`).
- No drafts search; drafts screen shows only `localDraft` status.
- No duplicate-record prevention.
- DB schema has no migration path beyond v1; repository lacks getById/update-specific handling.
- Tests cover only shell smoke.

## 2) Implementation plan

### A. Domain/data model updates
- Extend `DraftStatus` to distinguish local states: `incomplete`, `readyForUpload` (local only), keep `pendingUpload`/`failed` for future queue compatibility.
- Map legacy `localDraft` DB value to `incomplete` safely when reading.
- Add draft fields: `originalFileName`, `originalCoverName`, `fileSizeBytes`, `managedFilePath`/`managedCoverPath` semantics (use existing path columns as managed paths), `missingFile` computed at runtime.
- Add domain helpers: `isReadyForUpload` validation (required metadata + required resource file exists in managed storage).

### B. SQLite schema/migration (safe)
- Bump DB to version 2 with `onUpgrade` migration using `ALTER TABLE ... ADD COLUMN` only (non-destructive).
- New columns: `original_file_name TEXT`, `original_cover_name TEXT`, `file_size_bytes INTEGER`.
- Keep existing rows/data; no drops, no silent discard.
- Add DB helper methods for getById.

### C. Local file management service
- Add `LocalFileStorageService` (app-managed storage under app support dir, e.g. `managed_drafts/<draftId>/`).
- Copy picked resource/cover files into managed storage; store stable managed paths + original names/size.
- When editing: preserve existing managed files unless replaced; delete replaced draft-owned files only.
- When deleting draft: delete only draft-owned managed folder/files.
- Validate file existence before marking ready.
- Handle missing/inaccessible files gracefully (status/message, no crash).

### D. Repository/use-case behavior
- Extend `DraftRepository`: `getDraftById`, `saveDraft` (create/update), `deleteDraft` with file cleanup coordination.
- Prevent accidental duplicates: on create, detect same normalized title+subject+category+original file name; require user confirmation.
- Save flow computes status: incomplete vs readyForUpload (local only).

### E. UI/flow updates
- **Add Resource**: support create + edit mode (`draftId` route param); load existing draft; preserve files; show save/update messages; validate; choose save as incomplete/mark ready when valid.
- **Offline Drafts**: full management UI with search, title/subject/category/type/updated/status, missing-file indicator, open/view details, edit, delete confirmation, empty state; clearly distinguish incomplete vs ready for upload.
- **Upload Queue**: show only future-upload states / ready items summary without fake upload; clearly "not connected/no uploads performed".
- **Sync Manager**: keep explicit not-connected messaging.
- **Dashboard**: counts reflect local draft states accurately.

### F. Tests/validation
- Add/update unit/widget tests for draft model/repository logic where practical (pure Dart tests for model/status/migration-safe mapping; repository test with sqflite ffi).
- Run `flutter analyze`, `flutter test`, `flutter build windows`, `flutter build apk --debug`.
- Document Android limitation if build unavailable.

### G. Safety constraints
- No public website/Supabase schema/RLS/secrets/admin-role/Edge Function changes.
- No fake auth, no real uploads/sync, no fake success.

## 3) Files expected to change/create
- Modify: `lib/domain/models/resource_draft.dart`, `lib/domain/repositories/draft_repository.dart`, `lib/data/local/app_database.dart`, `lib/data/local/local_draft_repository.dart`, `lib/application/providers.dart`, `lib/app/router.dart`, `lib/presentation/screens/add_resource/add_resource_screen.dart`, `lib/presentation/screens/offline_drafts/offline_drafts_screen.dart`, `lib/presentation/screens/upload_queue/upload_queue_screen.dart`, `lib/presentation/screens/sync_manager/sync_manager_screen.dart`, `lib/presentation/screens/dashboard/dashboard_screen.dart`, `pubspec.yaml` only if needed.
- Create: `lib/data/local/local_file_storage_service.dart`, `lib/presentation/screens/offline_drafts/draft_detail_screen.dart` (or dialog in same area), tests under `test/`, plan/report docs.

## 4) Risks/notes
- Existing local DB rows must remain readable after migration.
- Managed-file copy must not delete user original source files.
- Android build may fail if local Android SDK/JDK/toolchain is incomplete; will be reported factually.
