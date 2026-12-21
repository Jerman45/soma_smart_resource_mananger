enum ResourceType {
  pdf('PDF'),
  video('Video'),
  image('Image'),
  document('Document'),
  audio('Audio'),
  link('Link'),
  other('Other');

  const ResourceType(this.label);
  final String label;
}

enum AcademicLevel {
  primary('Primary'),
  secondary('Secondary'),
  tertiary('Tertiary'),
  vocational('Vocational'),
  general('General');

  const AcademicLevel(this.label);
  final String label;
}

class Resource {
  const Resource({
    required this.id,
    required this.title,
    required this.description,
    required this.subject,
    required this.category,
    required this.type,
    required this.level,
    this.fileName,
    this.coverImageName,
    this.isPublished = false,
    this.sourceLabel = 'Sample',
    this.updatedAt,
  });

  final String id;
  final String title;
  final String description;
  final String subject;
  final String category;
  final ResourceType type;
  final AcademicLevel level;
  final String? fileName;
  final String? coverImageName;
  final bool isPublished;
  final String sourceLabel;
  final DateTime? updatedAt;
}
