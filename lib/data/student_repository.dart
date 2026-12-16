import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../models/student.dart';
import '../validation/errors.dart';
import '../validation/schema.dart';
import 'app_database.dart';

/// Запис журналу помилок.
class ErrorLogEntry {
  final int id;
  final DateTime at;
  final String operation;
  final String kind;
  final String message;
  final String details;
  const ErrorLogEntry(
    this.id,
    this.at,
    this.operation,
    this.kind,
    this.message,
    this.details,
  );

  factory ErrorLogEntry.fromMap(Map<String, Object?> m) => ErrorLogEntry(
    m['id'] as int,
    DateTime.parse(m['at'] as String),
    m['operation'] as String,
    m['kind'] as String,
    m['message'] as String,
    m['details'] as String,
  );
}

/// Репозиторій: ЄДИНИЙ шлях запису в БД - через валідаційний шар.
///
///   сирі дані -> Schema (sanitize + validate) -> Student -> SQLite (CHECK)
///                     |                                      |
///                     +---- ValidationException    ConstraintException
///                                     \\                  /
///                                      error_log + Result.failure
class StudentRepository {
  final AppDatabase _db;
  final Schema schema;
  StudentRepository({AppDatabase? db, Schema? schema})
    : _db = db ?? AppDatabase.instance,
      schema = schema ?? studentSchema;

  /// Створити або оновити студента з сирих даних форми.
  Future<Result<Student>> save(
    Map<String, String?> raw, {
    Student? existing,
  }) async {
    final op = existing == null ? 'create' : 'update';
    final v = schema.validate(raw);
    if (!v.isValid) {
      final e = ValidationException(v.errors);
      await _log(op, e, details: jsonEncode(v.errors));
      return Failure(e);
    }
    final student = Student.fromClean(
      v.cleanData,
      id: existing?.id,
      createdAt: existing?.createdAt,
    );
    return ErrorHandler.guard(() async {
      final db = await _db.database;
      if (existing == null) {
        final id = await db.insert(
          'students',
          student.toMap(),
          conflictAlgorithm: ConflictAlgorithm.abort,
        );
        return Student.fromMap({...student.toMap(), 'id': id});
      }
      await db.update(
        'students',
        student.toMap(),
        where: 'id = ?',
        whereArgs: [existing.id],
      );
      return student;
    }, onError: (e) => _log(op, e, details: jsonEncode(v.cleanData)));
  }

  /// ДЕМО: запис в обхід валідації. Показує, що CHECK/UNIQUE у БД
  /// все одно не пропустять погані дані (defense in depth).
  Future<Result<int>> insertRawUnsafe(Map<String, Object?> row) =>
      ErrorHandler.guard(
        () async => (await _db.database).insert('students', {
          'createdAt': DateTime.now().toIso8601String(),
          'updatedAt': DateTime.now().toIso8601String(),
          ...row,
        }),
        onError: (e) => _log('rawInsert', e, details: jsonEncode(row)),
      );

  Future<Result<List<Student>>> getAll({String search = ''}) =>
      ErrorHandler.guard(() async {
        final db = await _db.database;
        final rows = await db.query('students', orderBy: 'fullName');
        final q = search.trim().toLowerCase();
        return rows
            .map(Student.fromMap)
            .where(
              (s) =>
                  q.isEmpty ||
                  s.fullName.toLowerCase().contains(q) ||
                  s.email.contains(q) ||
                  s.groupCode.toLowerCase().contains(q),
            )
            .toList();
      });

  Future<Result<void>> delete(int id) => ErrorHandler.guard(() async {
    await (await _db.database).delete(
      'students',
      where: 'id = ?',
      whereArgs: [id],
    );
  }, onError: (e) => _log('delete', e));

  // ---------------------------- журнал помилок ----------------------------

  Future<void> _log(
    String operation,
    AppException e, {
    String details = '',
  }) async {
    try {
      final kind = switch (e) {
        ValidationException() => 'validation',
        ConstraintException() => 'constraint',
        StorageException() => 'storage',
      };
      await (await _db.database).insert('error_log', {
        'at': DateTime.now().toIso8601String(),
        'operation': operation,
        'kind': kind,
        'message': e.message,
        'details': details,
      });
    } catch (_) {
      // Журнал не повинен ламати основну операцію.
    }
  }

  /// Неочікувані помилки (FlutterError / PlatformDispatcher).
  Future<void> logUnexpected(Object error, StackTrace? st) async {
    try {
      await (await _db.database).insert('error_log', {
        'at': DateTime.now().toIso8601String(),
        'operation': 'runtime',
        'kind': 'unexpected',
        'message': error.toString(),
        'details': st?.toString().split('\n').take(5).join('\n') ?? '',
      });
    } catch (_) {}
  }

  Future<List<ErrorLogEntry>> errorLog() async {
    final rows = await (await _db.database).query(
      'error_log',
      orderBy: 'at DESC',
      limit: 200,
    );
    return rows.map(ErrorLogEntry.fromMap).toList();
  }

  Future<int> errorCount() async =>
      Sqflite.firstIntValue(
        await (await _db.database).rawQuery('SELECT COUNT(*) FROM error_log'),
      ) ??
      0;

  Future<void> clearLog() async => (await _db.database).delete('error_log');

  /// Демо-записи, теж через валідацію (сирі «брудні» дані).
  Future<void> seedDemo() async {
    const raw = [
      {
        'fullName': '  олена   КОВАЛЕНКО ',
        'email': ' Olena.Kovalenko@KPI.ua ',
        'phone': '(067) 123-45-67',
        'age': '19',
        'groupCode': 'іп 21',
        'average': '92,5',
        'github': 'github.com/olenak',
        'notes': '<b>Староста</b> групи',
      },
      {
        'fullName': "андрій мельник-д'ярко",
        'email': 'andriy.m@ukr.net',
        'phone': '0501112233',
        'age': '20',
        'groupCode': 'ІП_22',
        'average': '78',
        'github': '',
        'notes': '',
      },
      {
        'fullName': 'Марія Шевчук',
        'email': 'MARIA@gmail.com',
        'phone': '',
        'age': '18',
        'groupCode': 'кн-21',
        'average': '88',
        'github': 'https://GitHub.com/maria-sh/',
        'notes': 'Олімпіада з програмування',
      },
    ];
    for (final r in raw) {
      await save(r);
    }
  }
}
