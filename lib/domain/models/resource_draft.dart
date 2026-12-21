import 'resource.dart';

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
    );
  }
}
