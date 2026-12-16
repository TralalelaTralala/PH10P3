import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'db_factory_stub.dart'
    if (dart.library.js_interop) 'db_factory_web.dart';

/// Singleton БД. Версія 2: додано github, updatedAt і журнал помилок.
/// CHECK-обмеження - остання лінія захисту, якщо дані обійдуть валідацію.
class AppDatabase {
  AppDatabase._();
  static final AppDatabase instance = AppDatabase._();

  static const version = 2;
  DatabaseFactory? factoryOverride;
  String? pathOverride;
  Database? _db;

  Future<Database> get database async => _db ??= await _open();

  Future<void> close() async {
    await _db?.close();
    _db = null;
  }

  Future<Database> _open() async {
    final factory = factoryOverride ?? platformDatabaseFactory();
    final path =
        pathOverride ?? p.join(await factory.getDatabasesPath(), 'students.db');
    return factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: version,
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: (db, v) async {
          await createV1(db);
          await migrateV1toV2(db);
        },
        onUpgrade: (db, from, to) async {
          if (from < 2) await migrateV1toV2(db);
        },
      ),
    );
  }

  /// Схема першої версії.
  static Future<void> createV1(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE students (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        fullName TEXT NOT NULL CHECK (length(fullName) BETWEEN 5 AND 80),
        email TEXT NOT NULL UNIQUE CHECK (email LIKE '%_@_%._%' AND email = lower(email)),
        phone TEXT UNIQUE CHECK (phone IS NULL OR (length(phone) = 13 AND phone LIKE '+380%')),
        age INTEGER NOT NULL CHECK (age BETWEEN 16 AND 99),
        groupCode TEXT NOT NULL CHECK (length(groupCode) BETWEEN 4 AND 7),
        average REAL CHECK (average IS NULL OR average BETWEEN 0 AND 100),
        notes TEXT NOT NULL DEFAULT '' CHECK (length(notes) <= 500),
        createdAt TEXT NOT NULL
      )''');
    await db.execute('CREATE INDEX idx_students_group ON students (groupCode)');
  }

  /// Міграція 1 -> 2.
  static Future<void> migrateV1toV2(DatabaseExecutor db) async {
    await db.execute('ALTER TABLE students ADD COLUMN github TEXT');
    await db.execute('ALTER TABLE students ADD COLUMN updatedAt TEXT');
    await db.execute(
      'UPDATE students SET updatedAt = createdAt WHERE updatedAt IS NULL',
    );
    await db.execute('''
      CREATE TABLE error_log (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        at TEXT NOT NULL,
        operation TEXT NOT NULL,
        kind TEXT NOT NULL,
        message TEXT NOT NULL,
        details TEXT NOT NULL DEFAULT ''
      )''');
    await db.execute('CREATE INDEX idx_error_log_at ON error_log (at)');
  }
}
