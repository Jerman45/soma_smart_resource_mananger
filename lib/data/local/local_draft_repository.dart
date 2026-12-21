import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../domain/models/resource_draft.dart';
import '../../domain/repositories/draft_repository.dart';
import 'app_database.dart';
import 'local_file_storage_service.dart';

class LocalDraftRepository implements DraftRepository {
  LocalDraftRepository(this._db, this._fileStorage);

  final AppDatabase _db;
  final LocalFileStorageService _fileStorage;

  Future<Database> get _database => _db.database;

  @override
  Future<List<ResourceDraft>> getDrafts() async {
    final db = await _database;
    final rows = await db.query('resource_drafts', orderBy: 'updated_at DESC');
    return rows.map(ResourceDraft.fromMap).toList();
  }

  @override
  Future<ResourceDraft?> getDraftById(String id) async {
    final db = await _database;
    final rows = await db.query(
      'resource_drafts',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return ResourceDraft.fromMap(rows.first);
  }

  @override
  Future<void> saveDraft(ResourceDraft draft) async {
    final db = await _database;
    await db.insert(
      'resource_drafts',
      draft.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<void> deleteDraft(String id) async {
    final db = await _database;
    // Read first so we know file paths (safety/logical clarity), then delete row in a transaction.
    await db.transaction((txn) async {
      await txn.delete('resource_drafts', where: 'id = ?', whereArgs: [id]);
    });
    // Delete only this draft's managed folder (never touches other drafts' files).
    await _fileStorage.deleteDraftFiles(id);
  }

  @override
  Future<int> countDrafts() async {
    final db = await _database;
    final result = await db.rawQuery(
      "SELECT COUNT(*) AS c FROM resource_drafts WHERE status IN (?, ?, ?)",
      [DraftStatus.incomplete.name, DraftStatus.readyForUpload.name, 'localDraft'],
    );
    return (result.first['c'] as int?) ?? 0;
  }

  @override
  Future<int> countPendingUploads() async {
    final db = await _database;
    final result = await db.rawQuery(
      "SELECT COUNT(*) AS c FROM resource_drafts WHERE status IN (?, ?)",
      [DraftStatus.pendingUpload.name, DraftStatus.failed.name],
    );
    return (result.first['c'] as int?) ?? 0;
  }

  @override
  Future<List<ResourceDraft>> findPotentialDuplicates({
    required String title,
    required String subject,
    required String category,
    String? originalFileName,
    String? excludeId,
  }) async {
    final drafts = await getDrafts();
    final normTitle = _norm(title);
    final normSubject = _norm(subject);
    final normCategory = _norm(category);
    final normFile = _norm(originalFileName ?? '');

    return drafts.where((d) {
      if (excludeId != null && d.id == excludeId) return false;
      final sameMeta = _norm(d.title) == normTitle &&
          _norm(d.subject) == normSubject &&
          _norm(d.category) == normCategory;
      if (!sameMeta) return false;
      if (normFile.isEmpty) return true;
      return _norm(d.originalFileName ?? '') == normFile;
    }).toList();
  }

  String _norm(String value) => value.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
}
