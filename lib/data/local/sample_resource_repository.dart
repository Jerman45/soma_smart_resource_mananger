import '../../domain/models/resource.dart';
import '../../domain/repositories/resource_repository.dart';

/// Clearly identified sample data for visual development only.
/// Do NOT treat these as real backend records.
class SampleResourceRepository implements ResourceRepository {
  const SampleResourceRepository();

  static final List<Resource> sampleResources = [
    Resource(
      id: 'sample-1',
      title: 'Introduction to Algebra',
      description:
          'Sample resource for UI development. Covers foundational algebra concepts and practice exercises.',
      subject: 'Mathematics',
      category: 'Lesson Notes',
      type: ResourceType.pdf,
      level: AcademicLevel.secondary,
      fileName: 'intro-algebra.pdf',
      sourceLabel: 'Sample (local UI only)',
      updatedAt: DateTime(2026, 12, 10),
    ),
    Resource(
      id: 'sample-2',
      title: 'Cell Biology Basics',
      description:
          'Sample resource for UI development. Overview of cell structure and functions.',
      subject: 'Biology',
      category: 'Revision',
      type: ResourceType.video,
      level: AcademicLevel.secondary,
      fileName: 'cell-biology.mp4',
      sourceLabel: 'Sample (local UI only)',
      updatedAt: DateTime(2026, 12, 12),
    ),
    Resource(
      id: 'sample-3',
      title: 'English Grammar Workbook',
      description:
          'Sample resource for UI development. Grammar exercises for language practice.',
      subject: 'English',
      category: 'Workbook',
      type: ResourceType.document,
      level: AcademicLevel.primary,
      fileName: 'grammar-workbook.docx',
      sourceLabel: 'Sample (local UI only)',
      updatedAt: DateTime(2026, 12, 14),
    ),
    Resource(
      id: 'sample-4',
      title: 'Computer Studies Practical Guide',
      description:
          'Sample resource for UI development. Practical computer studies reference material.',
      subject: 'Computer Studies',
      category: 'Practical',
      type: ResourceType.pdf,
      level: AcademicLevel.tertiary,
      fileName: 'computer-practical-guide.pdf',
      sourceLabel: 'Sample (local UI only)',
      updatedAt: DateTime(2026, 12, 15),
    ),
  ];

  @override
  Future<List<Resource>> getResources() async {
    return sampleResources;
  }
}
