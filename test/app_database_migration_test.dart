import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:soma_smart_resource_mananger/data/local/app_database.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  test('v1 to v2 migration preserves existing drafts and adds columns', () async {
    final dir = await Directory.systemTemp.createTemp('soma_db_test_');
    final dbPath = '${dir.path}/test.db';
    final db = await databaseFactoryFfi.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, version) async {
          await db.execute('''
            CREATE TABLE resource_drafts (
              id TEXT PRIMARY KEY,
              title TEXT NOT NULL,
              description TEXT NOT NULL DEFAULT '',
              subject TEXT NOT NULL DEFAULT '',
              category TEXT NOT NULL DEFAULT '',
              type TEXT NOT NULL,
              level TEXT NOT NULL,
              status TEXT NOT NULL,
              created_at TEXT NOT NULL,
              updated_at TEXT NOT NULL,
              file_path TEXT,
              cover_image_path TEXT,
              last_error TEXT
            )
          ''');
        },
      ),
    );

    await db.insert('resource_drafts', {
      'id': 'legacy-1',
      'title': 'Legacy Draft',
      'description': 'old',
      'subject': 'Math',
      'category': 'Notes',
      'type': 'pdf',
      'level': 'secondary',
      'status': 'localDraft',
      'created_at': DateTime(2026, 1, 1).toIso8601String(),
      'updated_at': DateTime(2026, 1, 1).toIso8601String(),
      'file_path': r'C:\old\file.pdf',
      'cover_image_path': null,
      'last_error': null,
    });

    await AppDatabase.migrateV1ToV2(db);

    final rows = await db.query('resource_drafts');
    expect(rows.length, 1);
    final row = rows.single;
    expect(row['id'], 'legacy-1');
    expect(row['title'], 'Legacy Draft');
    expect(row['status'], 'localDraft'); // preserved; app maps it to incomplete
    expect(row['file_path'], r'C:\old\file.pdf');
    expect(row.containsKey('original_file_name'), isTrue);
    expect(row.containsKey('original_cover_name'), isTrue);
    expect(row.containsKey('file_size_bytes'), isTrue);
    expect(row['original_file_name'], isNull);

    await db.close();
    await dir.delete(recursive: true);
  });
}
