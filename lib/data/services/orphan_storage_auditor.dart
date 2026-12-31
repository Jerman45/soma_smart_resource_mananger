/// Result of classifying a single storage object.
class OrphanObjectClassification {
  const OrphanObjectClassification({
    required this.path,
    required this.bucket,
    required this.sizeBytes,
    required this.lastModified,
    required this.isReferenced,
    required this.isRecent,
    required this.isInFlight,
    required this.classification,
  });

  /// Full storage path, e.g. `documents/uuid/uuid.pdf`.
  final String path;

  /// Bucket name, e.g. `documents` or `covers`.
  final String bucket;

  /// Object size in bytes.
  final int sizeBytes;

  /// Last modified timestamp (ISO-8601 or epoch ms, provider-dependent).
  final DateTime lastModified;

  /// True if any DB row (including drafts/non-published) references this path.
  final bool isReferenced;

  /// True if the object is within the grace period (recent upload).
  final bool isRecent;

  /// True if the object matches an in-flight upload marker/prefix.
  final bool isInFlight;

  /// One of `orphan`, `referenced`, `missing`, `recent`, `in_flight`.
  final String classification;
}

/// Dry-run audit report produced by [OrphanStorageAuditor].
class OrphanAuditReport {
  const OrphanAuditReport({
    required this.totalObjects,
    required this.orphanObjects,
    required this.referencedObjects,
    required this.missingReferencedObjects,
    required this.recentExcluded,
    required this.inFlightExcluded,
    required this.classifications,
    required this.gracePeriodHours,
    required this.deleteEnabled,
    required this.wouldDelete,
  });

  /// Total storage objects enumerated.
  final int totalObjects;

  /// Objects classified as orphans (unreferenced, outside grace/in-flight).
  final int orphanObjects;

  /// Objects referenced by at least one DB row (including drafts).
  final int referencedObjects;

  /// DB-referenced paths that have no corresponding storage object.
  final int missingReferencedObjects;

  /// Objects excluded due to the grace period.
  final int recentExcluded;

  /// Objects excluded due to in-flight markers.
  final int inFlightExcluded;

  /// Per-object classifications.
  final List<OrphanObjectClassification> classifications;

  /// Grace period in hours applied during this audit.
  final int gracePeriodHours;

  /// Whether destructive deletion is enabled (always false by default).
  final bool deleteEnabled;

  /// Paths that would be deleted if deleteEnabled were true.
  final List<String> wouldDelete;

  /// Total bytes of objects classified as orphans.
  int get orphanBytes =>
      classifications
          .where((c) => c.classification == 'orphan')
          .fold<int>(0, (sum, c) => sum + c.sizeBytes);

  /// Total bytes that would be freed if deletion were enabled.
  int get reclaimableBytes =>
      wouldDelete
          .map((p) => classifications.firstWhere(
            (c) => c.path == p,
            orElse: () => classifications.first,
          ).sizeBytes)
          .fold<int>(0, (sum, b) => sum + b);

  bool get hasOrphans => orphanObjects > 0;
  bool get hasMissingReferenced => missingReferencedObjects > 0;
}

/// Input describing a storage object as returned by a storage listing.
class StorageObjectInfo {
  const StorageObjectInfo({
    required this.path,
    required this.bucket,
    required this.sizeBytes,
    required this.lastModified,
  });

  final String path;
  final String bucket;
  final int sizeBytes;
  final DateTime lastModified;
}

/// Input describing a DB reference to a storage object.
class DbReference {
  const DbReference({
    required this.path,
    required this.table,
    required this.rowId,
    required this.isDraft,
  });

  /// Storage path referenced, e.g. `documents/uuid/uuid.pdf`.
  final String path;

  /// Table name, e.g. `resources` or `resource_drafts`.
  final String table;

  /// Row identifier.
  final String rowId;

  /// True if the referencing row is a draft (still counts as referenced).
  final bool isDraft;
}

/// Pure Dart orphan Storage auditor. No network, no Supabase client, no
/// secrets. Designed to be ported to a server-side Edge Function or tool
/// (separately authorized) that has service-role storage listing access.
///
/// All classification is local and deterministic. Destructive deletion is
/// disabled by default and can only be enabled explicitly via [deleteEnabled].
class OrphanStorageAuditor {
  const OrphanStorageAuditor({
    this.gracePeriodHours = 24,
    this.inFlightPrefixes = const {'in-flight/', 'staging/'},
    this.deleteEnabled = false,
  });

  /// Grace period in hours. Objects modified within this window are excluded
  /// from orphan classification (they may be in-flight uploads).
  final int gracePeriodHours;

  /// Path prefixes that mark an object as in-flight and exclude it from
  /// orphan classification.
  final Set<String> inFlightPrefixes;

  /// Whether destructive deletion is enabled. Defaults to false. When true,
  /// [audit] populates [OrphanAuditReport.wouldDelete] with orphan paths.
  final bool deleteEnabled;

  /// Audits [objects] against [references] and returns a dry-run report.
  ///
  /// No storage calls are made; the caller supplies both lists. The report
  /// classifies each object and identifies DB-referenced paths with no
  /// matching storage object.
  OrphanAuditReport audit({
    required List<StorageObjectInfo> objects,
    required List<DbReference> references,
  }) {
    final now = DateTime.now();
    final graceCutoff = now.subtract(Duration(hours: gracePeriodHours));

    // Build a set of all referenced paths (drafts included — non-published
    // rows still count as referenced per Phase 3D rules).
    final referencedPaths = <String>{};
    for (final ref in references) {
      referencedPaths.add(ref.path);
    }

    final classifications = <OrphanObjectClassification>[];
    for (final obj in objects) {
      final isReferenced = referencedPaths.contains(obj.path);
      final isRecent =
          obj.lastModified.isAfter(graceCutoff) ||
              obj.lastModified.difference(now).inMinutes.abs() < 5;
      final isInFlight = inFlightPrefixes.any(
        (prefix) => obj.path.startsWith(prefix),
      );

      String classification;
      if (isInFlight) {
        classification = 'in_flight';
      } else if (isRecent) {
        classification = 'recent';
      } else if (isReferenced) {
        classification = 'referenced';
      } else {
        classification = 'orphan';
      }

      classifications.add(OrphanObjectClassification(
        path: obj.path,
        bucket: obj.bucket,
        sizeBytes: obj.sizeBytes,
        lastModified: obj.lastModified,
        isReferenced: isReferenced,
        isRecent: isRecent,
        isInFlight: isInFlight,
        classification: classification,
      ));
    }

    // Find DB-referenced paths that have no matching storage object.
    final storedPaths = objects.map((o) => o.path).toSet();
    final missingReferencedCount = references.where(
      (ref) => !storedPaths.contains(ref.path),
    ).length;

    final orphanPaths = classifications
        .where((c) => c.classification == 'orphan')
        .map((c) => c.path)
        .toList();

    return OrphanAuditReport(
      totalObjects: objects.length,
      orphanObjects: classifications.where((c) => c.classification == 'orphan').length,
      referencedObjects: classifications.where((c) => c.classification == 'referenced').length,
      missingReferencedObjects: missingReferencedCount,
      recentExcluded: classifications.where((c) => c.classification == 'recent').length,
      inFlightExcluded: classifications.where((c) => c.classification == 'in_flight').length,
      classifications: classifications,
      gracePeriodHours: gracePeriodHours,
      deleteEnabled: deleteEnabled,
      wouldDelete: deleteEnabled ? orphanPaths : <String>[],
    );
  }

  /// Returns a human-readable dry-run summary of [report].
  String formatReport(OrphanAuditReport report) {
    final buf = StringBuffer();
    buf.writeln('=== Orphan Storage Audit (dry-run) ===');
    buf.writeln('Grace period: ${report.gracePeriodHours} hours');
    buf.writeln('Delete enabled: ${report.deleteEnabled}');
    buf.writeln();
    buf.writeln('Total objects enumerated: ${report.totalObjects}');
    buf.writeln('  Referenced: ${report.referencedObjects}');
    buf.writeln('  Orphans: ${report.orphanObjects} (${report.orphanBytes} bytes)');
    buf.writeln('  Recent (excluded): ${report.recentExcluded}');
    buf.writeln('  In-flight (excluded): ${report.inFlightExcluded}');
    buf.writeln('DB-referenced but missing from storage: ${report.missingReferencedObjects}');
    buf.writeln();
    if (report.hasOrphans) {
      buf.writeln('Orphan objects:');
      for (final c in report.classifications.where((c) => c.classification == 'orphan')) {
        buf.writeln('  ${c.bucket}/${c.path} (${c.sizeBytes} bytes, modified ${c.lastModified})');
      }
    }
    if (report.hasMissingReferenced) {
      buf.writeln('Missing referenced objects: ${report.missingReferencedObjects}');
    }
    if (report.deleteEnabled && report.wouldDelete.isNotEmpty) {
      buf.writeln();
      buf.writeln('Would delete (deleteEnabled=true):');
      for (final p in report.wouldDelete) {
        buf.writeln('  $p');
      }
    }
    return buf.toString();
  }

  List<DbReference> referencesWhereMissing({
    required List<StorageObjectInfo> objects,
    required List<DbReference> references,
  }) {
    final storedPaths = objects.map((o) => o.path).toSet();
    return references.where((ref) => !storedPaths.contains(ref.path)).toList();
  }
}
