import 'resource.dart';
import 'sync_state.dart';

enum DraftStatus {
  incomplete('Incomplete draft'),
  readyForUpload('Ready for upload'),
  pendingUpload('Pending upload'),
  failed('Upload failed');

  const DraftStatus(this.label);
  final String label;

  static DraftStatus fromName(String? value) {
    switch (value) {
      case 'readyForUpload':
        return DraftStatus.readyForUpload;
      case 'pendingUpload':
        return DraftStatus.pendingUpload;
      case 'failed':
        return DraftStatus.failed;
      case 'incomplete':
      case 'localDraft': // legacy value from Phase 2B
      default:
        return DraftStatus.incomplete;
    }
  }

  bool get isLocalDraft =>
      this == DraftStatus.incomplete || this == DraftStatus.readyForUpload;
}

class ResourceDraft {
  const ResourceDraft({
    required this.id,
    required this.title,
    required this.description,
    required this.subject,
    required this.category,
    required this.type,
    required this.level,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
    this.filePath,
    this.coverImagePath,
    this.originalFileName,
    this.originalCoverName,
    this.fileSizeBytes,
    this.lastError,
    this.syncState,
    this.serverResourceId,
    this.idempotencyKey,
    this.attemptCount,
    this.lastAttemptAt,
    this.remoteFilePath,
    this.lastSafeErrorCode,
  });

  final String id;
  final String title;
  final String description;
  final String subject;
  final String category;
  final ResourceType type;
  final AcademicLevel level;
  final DraftStatus status;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String? filePath; // managed local file path
  final String? coverImagePath; // managed local cover image path
  final String? originalFileName;
  final String? originalCoverName;
  final int? fileSizeBytes;
  final String? lastError;

  /// Local sync state for this draft's journey to the backend.
  /// Defaults to `notSynced` when absent (existing v1/v2 rows).
  final SyncState? syncState;

  /// Server-assigned resource id once create succeeds and is confirmed.
  final String? serverResourceId;

  /// Client-generated idempotency identity (defaults to the draft UUID).
  final String? idempotencyKey;

  /// Number of upload/create attempts made for this draft.
  final int? attemptCount;

  /// Timestamp of the last attempt (ISO-8601).
  final String? lastAttemptAt;

  /// Remote storage path returned by `admin-upload` (set after successful upload).
  final String? remoteFilePath;

  /// Last safe/machine-readable error code from a failed attempt.
  final String? lastSafeErrorCode;

  String get displayFileName {
    final original = originalFileName?.trim();
    if (original != null && original.isNotEmpty) return original;
    final path = filePath?.trim();
    if (path == null || path.isEmpty) return 'No file selected';
    return path.split(RegExp(r'[\\/]')).last;
  }

  String? get displayCoverName {
    final original = originalCoverName?.trim();
    if (original != null && original.isNotEmpty) return original;
    final path = coverImagePath?.trim();
    if (path == null || path.isEmpty) return null;
    return path.split(RegExp(r'[\\/]')).last;
  }

  bool get hasRequiredMetadata =>
      title.trim().isNotEmpty &&
      subject.trim().isNotEmpty &&
      category.trim().isNotEmpty;

  bool get hasFile => filePath != null && filePath!.trim().isNotEmpty;

  ResourceDraft copyWith({
    String? id,
    String? title,
    String? description,
    String? subject,
    String? category,
    ResourceType? type,
    AcademicLevel? level,
    DraftStatus? status,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? filePath,
    String? coverImagePath,
    String? originalFileName,
    String? originalCoverName,
    int? fileSizeBytes,
    String? lastError,
    bool clearFilePath = false,
    bool clearCoverImagePath = false,
    bool clearOriginalFileName = false,
    bool clearOriginalCoverName = false,
    bool clearFileSizeBytes = false,
    bool clearLastError = false,
    bool clearSyncState = false,
    bool clearServerResourceId = false,
    bool clearIdempotencyKey = false,
    bool clearAttemptCount = false,
    bool clearLastAttemptAt = false,
    bool clearRemoteFilePath = false,
    bool clearLastSafeErrorCode = false,
  }) {
    return ResourceDraft(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      subject: subject ?? this.subject,
      category: category ?? this.category,
      type: type ?? this.type,
      level: level ?? this.level,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      filePath: clearFilePath ? null : (filePath ?? this.filePath),
      coverImagePath:
          clearCoverImagePath ? null : (coverImagePath ?? this.coverImagePath),
      originalFileName: clearOriginalFileName
          ? null
          : (originalFileName ?? this.originalFileName),
      originalCoverName: clearOriginalCoverName
          ? null
          : (originalCoverName ?? this.originalCoverName),
      fileSizeBytes:
          clearFileSizeBytes ? null : (fileSizeBytes ?? this.fileSizeBytes),
      lastError: clearLastError ? null : (lastError ?? this.lastError),
      syncState: clearSyncState ? null : (syncState ?? syncState),
      serverResourceId: clearServerResourceId ? null : serverResourceId,
      idempotencyKey: clearIdempotencyKey ? null : idempotencyKey,
      attemptCount: clearAttemptCount ? null : attemptCount,
      lastAttemptAt: clearLastAttemptAt ? null : lastAttemptAt,
      remoteFilePath: clearRemoteFilePath ? null : remoteFilePath,
      lastSafeErrorCode:
          clearLastSafeErrorCode ? null : lastSafeErrorCode,
    );
  }

  Map<String, Object?> toMap() {
    return {
      'id': id,
      'title': title,
      'description': description,
      'subject': subject,
      'category': category,
      'type': type.name,
      'level': level.name,
      'status': status.name,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
      'file_path': filePath,
      'cover_image_path': coverImagePath,
      'original_file_name': originalFileName,
      'original_cover_name': originalCoverName,
      'file_size_bytes': fileSizeBytes,
      'last_error': lastError,
      'sync_state': syncState?.name,
      'server_resource_id': serverResourceId,
      'idempotency_key': idempotencyKey,
      'attempt_count': attemptCount,
      'last_attempt_at': lastAttemptAt,
      'remote_file_path': remoteFilePath,
      'last_safe_error_code': lastSafeErrorCode,
    };
  }

  static ResourceDraft fromMap(Map<String, Object?> map) {
    return ResourceDraft(
      id: map['id']! as String,
      title: map['title']! as String,
      description: (map['description'] as String?) ?? '',
      subject: (map['subject'] as String?) ?? '',
      category: (map['category'] as String?) ?? '',
      type: ResourceType.values.firstWhere(
        (e) => e.name == map['type'],
        orElse: () => ResourceType.other,
      ),
      level: AcademicLevel.values.firstWhere(
        (e) => e.name == map['level'],
        orElse: () => AcademicLevel.general,
      ),
      status: DraftStatus.fromName(map['status'] as String?),
      createdAt: DateTime.parse(map['created_at']! as String),
      updatedAt: DateTime.parse(map['updated_at']! as String),
      filePath: map['file_path'] as String?,
      coverImagePath: map['cover_image_path'] as String?,
      originalFileName: map['original_file_name'] as String?,
      originalCoverName: map['original_cover_name'] as String?,
      fileSizeBytes: (map['file_size_bytes'] as num?)?.toInt(),
      lastError: map['last_error'] as String?,
      syncState: SyncState.fromName(map['sync_state'] as String?),
      serverResourceId: map['server_resource_id'] as String?,
      idempotencyKey: map['idempotency_key'] as String?,
      attemptCount: (map['attempt_count'] as num?)?.toInt(),
      lastAttemptAt: map['last_attempt_at'] as String?,
      remoteFilePath: map['remote_file_path'] as String?,
      lastSafeErrorCode: map['last_safe_error_code'] as String?,
    );
  }
}
