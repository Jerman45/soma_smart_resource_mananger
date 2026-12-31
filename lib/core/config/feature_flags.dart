/// Feature flags for Phase 3E staging validation.
///
/// These are compile-time flags that can be overridden with --dart-define.
/// All Phase 3 features are disabled by default until explicitly enabled
/// for staging validation or production rollout.
class FeatureFlags {
  const FeatureFlags._();

  /// Enable the sync runner and offline upload pipeline (Phase 3A-3C).
  /// Default: false. Enable with --dart-define=ENABLE_SYNC_RUNNER=true
  static const bool enableSyncRunner = bool.fromEnvironment(
    'ENABLE_SYNC_RUNNER',
    defaultValue: false,
  );

  /// Enable real uploads to Supabase Storage via admin-upload.
  /// Default: false. Enable with --dart-define=ENABLE_REAL_UPLOADS=true
  /// Requires enableSyncRunner=true and admin-session 500 resolved.
  static const bool enableRealUploads = bool.fromEnvironment(
    'ENABLE_REAL_UPLOADS',
    defaultValue: false,
  );

  /// Enable orphan storage audit tooling (Phase 3D).
  /// Default: false. Enable with --dart-define=ENABLE_ORPHAN_AUDIT=true
  /// Destructive deletion always requires additional explicit flag.
  static const bool enableOrphanAudit = bool.fromEnvironment(
    'ENABLE_ORPHAN_AUDIT',
    defaultValue: false,
  );

  /// Enable destructive orphan deletion (requires enableOrphanAudit=true).
  /// Default: false. Enable with --dart-define=ENABLE_ORPHAN_DELETE=true
  /// WARNING: Only enable after dry-run review and explicit approval.
  static const bool enableOrphanDelete = bool.fromEnvironment(
    'ENABLE_ORPHAN_DELETE',
    defaultValue: false,
  );

  /// Enable staging E2E test mode (verbose logging, extra diagnostics).
  /// Default: false. Enable with --dart-define=STAGING_E2E_MODE=true
  static const bool stagingE2eMode = bool.fromEnvironment(
    'STAGING_E2E_MODE',
    defaultValue: false,
  );

  /// Human-readable summary of all flags for diagnostics.
  static String summary() {
    return 'FeatureFlags{'
        'syncRunner=$enableSyncRunner, '
        'realUploads=$enableRealUploads, '
        'orphanAudit=$enableOrphanAudit, '
        'orphanDelete=$enableOrphanDelete, '
        'stagingE2e=$stagingE2eMode'
        '}';
  }
}
