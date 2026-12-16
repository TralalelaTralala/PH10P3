import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:validation_layer/data/app_database.dart';
import 'package:validation_layer/data/student_repository.dart';
import 'package:validation_layer/validation/errors.dart';

void main() {
  sqfliteFfiInit();
  final db = AppDatabase.instance;
  final repo = StudentRepository();

  setUp(() async {
    await db.close();
    db.factoryOverride = databaseFactoryFfi;
    db.pathOverride = inMemoryDatabasePath;
  });
  tearDown(db.close);

  final valid = {
    'fullName': 'Іван Петренко',
    'email': 'ivan@kpi.ua',
    'age': '19',
    'groupCode': 'ІП-21',
  };

  test('valid data is saved cleaned', () async {
    final r = await repo.save({...valid, 'email': ' IVAN@KPI.UA '});
    expect(r.isSuccess, isTrue);
    final all = (await repo.getAll() as Success).value;
    expect(all.single.email, 'ivan@kpi.ua');
  });

  test('invalid data never reaches DB, error is logged', () async {
    final r = await repo.save({...valid, 'email': 'bad'});
    expect(r, isA<Failure>());
    expect((r as Failure).error, isA<ValidationException>());
    expect(((await repo.getAll()) as Success).value, isEmpty);
    final log = await repo.errorLog();
    expect(log.single.kind, 'validation');
  });

  test('UNIQUE email -> ConstraintException with field', () async {
    await repo.save(valid);
    final r = await repo.save({...valid, 'fullName': 'Петро Іваненко'});
    final e = (r as Failure).error;
    expect(e, isA<ConstraintException>());
    expect((e as ConstraintException).field, 'email');
    expect(e.message, contains('Email'));
  });

  test('DB CHECK stops data that bypassed validation', () async {
    final r = await repo.insertRawUnsafe({
      'fullName': 'X',
      'email': 'NOT-AN-EMAIL',
      'age': 5,
      'groupCode': 'ІП-21',
    });
    expect(r, isA<Failure>());
    expect((r as Failure).error.message, contains('CHECK'));
    expect((await repo.errorLog()).single.kind, 'constraint');
  });

  test('migration v1 -> v2 keeps data and adds columns', () async {
    await db.close();
    final path = inMemoryDatabasePath;
    // Відкриваємо «стару» БД версії 1 вручну.
    final old = await databaseFactoryFfi.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (d, _) => AppDatabase.createV1(d),
      ),
    );
    await old.insert('students', {
      'fullName': 'Стара Запис',
      'email': 'old@kpi.ua',
      'age': 20,
      'groupCode': 'ІП-11',
      'createdAt': '2025-01-01T00:00:00.000',
    });
    // in-memory БД живе лише поки відкрита, тому мігруємо на цьому ж зʼєднанні
    await old.execute('PRAGMA user_version = 1');
    await AppDatabase.migrateV1toV2(old);
    final cols = (await old.rawQuery('PRAGMA table_info(students)'))
        .map((c) => c['name']);
    expect(cols, containsAll(['github', 'updatedAt']));
    final row = (await old.query('students')).single;
    expect(row['updatedAt'], '2025-01-01T00:00:00.000');
    expect(
      await old.rawQuery(
        "SELECT name FROM sqlite_master WHERE name = 'error_log'",
      ),
      hasLength(1),
    );
    await old.close();
  });

  test('demo seed passes validation (dirty input cleaned)', () async {
    await repo.seedDemo();
    final all = ((await repo.getAll()) as Success).value as List;
    expect(all, hasLength(3));
    expect(await repo.errorCount(), 0);
  });
}
