import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class AppDatabase {
  AppDatabase._();

  static final AppDatabase instance = AppDatabase._();

  Database? _database;
  bool _factoryInitialized = false;

  Future<Database> get database async {
    final existing = _database;
    if (existing != null) return existing;
    final opened = await _open();
    _database = opened;
    return opened;
  }

  Future<Database> _open() async {
    _ensureFactoryInitialized();
    final dir = await getApplicationSupportDirectory();
    await dir.create(recursive: true);
    final dbPath = p.join(dir.path, 'soma_smart_resource_manager.db');
    return databaseFactory.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: 3,
        onConfigure: (db) async {
          await db.execute('PRAGMA foreign_keys = ON');
        },
        onCreate: (db, version) async {
          await _createSchema(db);
        },
        onUpgrade: (db, oldVersion, newVersion) async {
          if (oldVersion < 2) {
            await _migrateV1ToV2Impl(db);
          }
          if (oldVersion < 3) {
            await _migrateV2ToV3Impl(db);
          }
        },
      ),
    );
  }

  Future<void> _createSchema(Database db) async {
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
        original_file_name TEXT,
        original_cover_name TEXT,
        file_size_bytes INTEGER,
        last_error TEXT,
        sync_state TEXT,
        server_resource_id TEXT,
        idempotency_key TEXT,
        attempt_count INTEGER,
        last_attempt_at TEXT,
        remote_file_path TEXT,
        last_safe_error_code TEXT
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_resource_drafts_updated_at ON resource_drafts(updated_at DESC)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_resource_drafts_status ON resource_drafts(status)',
    );
  }

  static Future<void> migrateV1ToV2(Database db) async {
    await _migrateV1ToV2Impl(db);
  }

  static Future<void> migrateV2ToV3(Database db) async {
    await _migrateV2ToV3Impl(db);
  }

  static Future<void> _migrateV2ToV3Impl(Database db) async {
    // Non-destructive migration: preserve all existing rows.
    await _addColumnIfMissing(db, 'resource_drafts', 'sync_state', 'TEXT');
    await _addColumnIfMissing(db, 'resource_drafts', 'server_resource_id', 'TEXT');
    await _addColumnIfMissing(db, 'resource_drafts', 'idempotency_key', 'TEXT');
    await _addColumnIfMissing(db, 'resource_drafts', 'attempt_count', 'INTEGER');
    await _addColumnIfMissing(db, 'resource_drafts', 'last_attempt_at', 'TEXT');
    await _addColumnIfMissing(db, 'resource_drafts', 'remote_file_path', 'TEXT');
    await _addColumnIfMissing(db, 'resource_drafts', 'last_safe_error_code', 'TEXT');
  }

  static Future<void> _migrateV1ToV2Impl(Database db) async {
    // Non-destructive migration: preserve all existing rows.
    await _addColumnIfMissing(db, 'resource_drafts', 'original_file_name', 'TEXT');
    await _addColumnIfMissing(db, 'resource_drafts', 'original_cover_name', 'TEXT');
    await _addColumnIfMissing(db, 'resource_drafts', 'file_size_bytes', 'INTEGER');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_resource_drafts_updated_at ON resource_drafts(updated_at DESC)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_resource_drafts_status ON resource_drafts(status)',
    );
  }

  static Future<void> _addColumnIfMissing(
    Database db,
    String table,
    String column,
    String type,
  ) async {
    final columns = await db.rawQuery('PRAGMA table_info($table)');
    final exists = columns.any((c) => c['name'] == column);
    if (!exists) {
      await db.execute('ALTER TABLE $table ADD COLUMN $column $type');
    }
  }

  void _ensureFactoryInitialized() {
    if (_factoryInitialized) return;
    if (!kIsWeb && (Platform.isWindows || Platform.isLinux || Platform.isMacOS)) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }
    _factoryInitialized = true;
  }
}

