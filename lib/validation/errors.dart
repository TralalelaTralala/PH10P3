import 'package:flutter/foundation.dart';

/// Базова помилка застосунку з повідомленням для користувача.
sealed class AppException implements Exception {
  final String message;
  const AppException(this.message);
  @override
  String toString() => message;
}

/// Дані не пройшли валідацію. [fieldErrors]: поле -> список помилок.
class ValidationException extends AppException {
  final Map<String, List<String>> fieldErrors;
  ValidationException(this.fieldErrors)
    : super(
        'Перевірте дані: ${fieldErrors.values.fold<int>(0, (s, e) => s + e.length)} помилок',
      );
}

/// Порушено обмеження БД (UNIQUE, CHECK, NOT NULL...).
class ConstraintException extends AppException {
  final String? field;
  const ConstraintException(super.message, {this.field});
}

/// Інша помилка зберігання.
class StorageException extends AppException {
  final Object cause;
  const StorageException(super.message, this.cause);
}

/// Результат операції без винятків: Success або Failure.
sealed class Result<T> {
  const Result();

  bool get isSuccess => this is Success<T>;

  R when<R>({
    required R Function(T value) success,
    required R Function(AppException error) failure,
  }) => switch (this) {
    Success<T>(:final value) => success(value),
    Failure<T>(:final error) => failure(error),
  };
}

class Success<T> extends Result<T> {
  final T value;
  const Success(this.value);
}

class Failure<T> extends Result<T> {
  final AppException error;
  const Failure(this.error);
}

/// Перетворення «сирих» помилок (SQLite, платформа) у зрозумілі AppException.
class ErrorHandler {
  const ErrorHandler._();

  /// Назви колонок для повідомлень про UNIQUE.
  static const _columns = {'email': 'Email', 'phone': 'Телефон'};

  static AppException map(Object error) {
    if (error is AppException) return error;
    final s = error.toString();

    final unique = RegExp(r'UNIQUE constraint failed: \w+\.(\w+)')
        .firstMatch(s);
    if (unique != null) {
      final col = unique.group(1)!;
      return ConstraintException(
        '${_columns[col] ?? col} вже використовується іншим записом',
        field: col,
      );
    }
    if (s.contains('CHECK constraint failed')) {
      return const ConstraintException('Дані порушують обмеження бази (CHECK)');
    }
    if (s.contains('NOT NULL constraint failed')) {
      return const ConstraintException('Не заповнено обовʼязкове поле');
    }
    if (s.contains('database is locked')) {
      return StorageException('База зайнята, спробуйте ще раз', error);
    }
    if (kDebugMode) debugPrint('Unhandled storage error: $s');
    return StorageException('Не вдалося зберегти дані', error);
  }

  /// Виконує дію й повертає Result замість винятку.
  static Future<Result<T>> guard<T>(
    Future<T> Function() action, {
    void Function(AppException e)? onError,
  }) async {
    try {
      return Success(await action());
    } catch (e) {
      final mapped = map(e);
      onError?.call(mapped);
      return Failure(mapped);
    }
  }
}
