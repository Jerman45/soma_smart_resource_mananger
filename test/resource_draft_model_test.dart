import 'package:flutter_test/flutter_test.dart';
import 'package:soma_smart_resource_mananger/domain/models/resource.dart';
import 'package:soma_smart_resource_mananger/domain/models/resource_draft.dart';
import 'package:soma_smart_resource_mananger/domain/models/sync_state.dart';

void main() {
  group('DraftStatus', () {
    test('maps legacy localDraft to incomplete', () {
      expect(DraftStatus.fromName('localDraft'), DraftStatus.incomplete);
    });

    test('maps known statuses', () {
      expect(DraftStatus.fromName('incomplete'), DraftStatus.incomplete);
      expect(DraftStatus.fromName('readyForUpload'), DraftStatus.readyForUpload);
      expect(DraftStatus.fromName('pendingUpload'), DraftStatus.pendingUpload);
      expect(DraftStatus.fromName('failed'), DraftStatus.failed);
    });

    test('unknown maps to incomplete', () {
      expect(DraftStatus.fromName('something-else'), DraftStatus.incomplete);
      expect(DraftStatus.fromName(null), DraftStatus.incomplete);
    });
  });

  group('ResourceDraft', () {
    test('fromMap handles legacy localDraft and missing new columns', () {
      final draft = ResourceDraft.fromMap({
        'id': 'd1',
        'title': 'Draft',
        'description': 'desc',
        'subject': 'Math',
        'category': 'Notes',
        'type': 'pdf',
        'level': 'secondary',
        'status': 'localDraft',
        'created_at': DateTime(2026, 1, 1).toIso8601String(),
        'updated_at': DateTime(2026, 1, 2).toIso8601String(),
        'file_path': '/tmp/file.pdf',
        'cover_image_path': null,
        'last_error': null,
      });

      expect(draft.status, DraftStatus.incomplete);
      expect(draft.originalFileName, isNull);
      expect(draft.fileSizeBytes, isNull);
      expect(draft.displayFileName, 'file.pdf');
      expect(draft.hasRequiredMetadata, isTrue);
      expect(draft.hasFile, isTrue);
    });

    test('toMap/fromMap round trip preserves new fields', () {
      final draft = ResourceDraft(
        id: 'd2',
        title: 'T',
        description: 'D',
        subject: 'S',
        category: 'C',
        type: ResourceType.pdf,
        level: AcademicLevel.secondary,
        status: DraftStatus.readyForUpload,
        createdAt: DateTime(2026, 1, 1),
        updatedAt: DateTime(2026, 1, 2),
        filePath: '/managed/file.pdf',
        coverImagePath: '/managed/cover.jpg',
        originalFileName: 'file.pdf',
        originalCoverName: 'cover.jpg',
        fileSizeBytes: 1234,
      );
      final map = draft.toMap();
      final restored = ResourceDraft.fromMap(map);
      expect(restored.status, DraftStatus.readyForUpload);
      expect(restored.originalFileName, 'file.pdf');
      expect(restored.originalCoverName, 'cover.jpg');
      expect(restored.fileSizeBytes, 1234);
      expect(restored.displayFileName, 'file.pdf');
    });
  });
}
