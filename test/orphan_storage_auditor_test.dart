import 'package:flutter_test/flutter_test.dart';
import 'package:soma_smart_resource_mananger/data/services/orphan_storage_auditor.dart';

void main() {
  final now = DateTime.now();
  final oldDate = now.subtract(const Duration(days: 7));

  StorageObjectInfo makeObj({
    required String path,
    required String bucket,
    int sizeBytes = 100,
    DateTime? lastModified,
  }) =>
      StorageObjectInfo(
        path: path,
        bucket: bucket,
        sizeBytes: sizeBytes,
        lastModified: lastModified ?? oldDate,
      );

  DbReference makeRef({
    required String path,
    String table = 'resources',
    String rowId = 'r1',
    bool isDraft = false,
  }) =>
      DbReference(
        path: path,
        table: table,
        rowId: rowId,
        isDraft: isDraft,
      );

  group('OrphanStorageAuditor', () {
    test('dry-run: no deletions when deleteEnabled=false', () {
      final auditor = const OrphanStorageAuditor(deleteEnabled: false);
      final report = auditor.audit(
        objects: [makeObj(path: 'documents/a.pdf', bucket: 'documents')],
        references: [],
      );
      expect(report.wouldDelete, isEmpty);
      expect(report.deleteEnabled, isFalse);
    });

    test('classifies unreferenced old object as orphan', () {
      final auditor = const OrphanStorageAuditor(
        gracePeriodHours: 24,
        deleteEnabled: false,
      );
      final report = auditor.audit(
        objects: [makeObj(path: 'documents/orphan.pdf', bucket: 'documents')],
        references: [],
      );
      expect(report.orphanObjects, 1);
      expect(report.classifications.first.classification, 'orphan');
      expect(report.hasOrphans, isTrue);
    });

    test('classifies referenced object as referenced', () {
      final auditor = const OrphanStorageAuditor();
      final report = auditor.audit(
        objects: [makeObj(path: 'documents/used.pdf', bucket: 'documents')],
        references: [makeRef(path: 'documents/used.pdf')],
      );
      expect(report.referencedObjects, 1);
      expect(report.classifications.first.classification, 'referenced');
      expect(report.orphanObjects, 0);
    });

    test('draft references count as referenced (non-published included)', () {
      final auditor = const OrphanStorageAuditor();
      final report = auditor.audit(
        objects: [makeObj(path: 'documents/draft.pdf', bucket: 'documents')],
        references: [makeRef(path: 'documents/draft.pdf', isDraft: true)],
      );
      expect(report.referencedObjects, 1);
      expect(report.orphanObjects, 0);
    });

    test('recent object excluded from orphan (grace period)', () {
      final auditor = const OrphanStorageAuditor(gracePeriodHours: 24);
      final recentDate = now.subtract(const Duration(minutes: 30));
      final report = auditor.audit(
        objects: [makeObj(path: 'documents/recent.pdf', bucket: 'documents', lastModified: recentDate)],
        references: [],
      );
      expect(report.recentExcluded, 1);
      expect(report.classifications.first.classification, 'recent');
      expect(report.orphanObjects, 0);
    });

    test('in-flight prefix excludes from orphan', () {
      final auditor = const OrphanStorageAuditor(
        inFlightPrefixes: {'in-flight/'},
      );
      final report = auditor.audit(
        objects: [makeObj(path: 'in-flight/upload.pdf', bucket: 'documents')],
        references: [],
      );
      expect(report.inFlightExcluded, 1);
      expect(report.classifications.first.classification, 'in_flight');
      expect(report.orphanObjects, 0);
    });

    test('missing referenced objects counted', () {
      final auditor = const OrphanStorageAuditor();
      final report = auditor.audit(
        objects: [],
        references: [makeRef(path: 'documents/missing.pdf')],
      );
      expect(report.missingReferencedObjects, 1);
      expect(report.hasMissingReferenced, isTrue);
    });

    test('deleteEnabled=true populates wouldDelete', () {
      final auditor = const OrphanStorageAuditor(deleteEnabled: true);
      final report = auditor.audit(
        objects: [makeObj(path: 'documents/orphan.pdf', bucket: 'documents')],
        references: [],
      );
      expect(report.wouldDelete, contains('documents/orphan.pdf'));
    });

    test('orphanBytes sums orphan sizes', () {
      final auditor = const OrphanStorageAuditor();
      final report = auditor.audit(
        objects: [
          makeObj(path: 'documents/a.pdf', bucket: 'documents', sizeBytes: 50),
          makeObj(path: 'documents/b.pdf', bucket: 'documents', sizeBytes: 75),
        ],
        references: [],
      );
      expect(report.orphanBytes, 125);
    });

    test('formatReport produces readable output', () {
      final auditor = const OrphanStorageAuditor();
      final report = auditor.audit(
        objects: [makeObj(path: 'documents/orphan.pdf', bucket: 'documents')],
        references: [],
      );
      final text = auditor.formatReport(report);
      expect(text, contains('Orphan Storage Audit'));
      expect(text, contains('documents/orphan.pdf'));
    });

    test('multiple buckets classified independently', () {
      final auditor = const OrphanStorageAuditor();
      final report = auditor.audit(
        objects: [
          makeObj(path: 'documents/a.pdf', bucket: 'documents'),
          makeObj(path: 'covers/b.jpg', bucket: 'covers'),
        ],
        references: [makeRef(path: 'documents/a.pdf')],
      );
      expect(report.totalObjects, 2);
      expect(report.referencedObjects, 1);
      expect(report.orphanObjects, 1);
    });
  });
}
