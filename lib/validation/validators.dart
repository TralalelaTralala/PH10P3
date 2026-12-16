/// Валідатор: повертає текст помилки або null, якщо значення коректне.
/// Валідатори працюють з уже очищеним (sanitized) рядком.
abstract class Validator {
  const Validator();

  /// Назва для показу (runtimeType у release-збірці мінімізується).
  String get name;

  String? validate(String value);

  /// Порожнє значення пропускаємо: за обовʼязковість відповідає [Required].
  bool skipEmpty(String v) => v.isEmpty;
}

class Required extends Validator {
  @override
  String get name => 'Required';
  final String message;
  const Required([this.message = 'Обовʼязкове поле']);

  @override
  String? validate(String value) => value.trim().isEmpty ? message : null;
}

class MinLength extends Validator {
  @override
  String get name => 'MinLength';
  final int min;
  const MinLength(this.min);

  @override
  String? validate(String value) =>
      skipEmpty(value) || value.runes.length >= min
      ? null
      : 'Мінімум $min символи';
}

class MaxLength extends Validator {
  @override
  String get name => 'MaxLength';
  final int max;
  const MaxLength(this.max);

  @override
  String? validate(String value) => value.runes.length <= max
      ? null
      : 'Максимум $max символів (зараз ${value.runes.length})';
}

class Pattern extends Validator {
  @override
  String get name => 'Pattern';
  final RegExp regex;
  final String message;
  const Pattern(this.regex, this.message);

  @override
  String? validate(String value) =>
      skipEmpty(value) || regex.hasMatch(value) ? null : message;
}

/// Email: локальна частина, @, домен з крапкою, TLD від 2 літер.
class Email extends Validator {
  @override
  String get name => 'Email';
  const Email();

  static final _re = RegExp(
    r"^[a-z0-9.!#$%&'*+/=?^_`{|}~-]+@[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?(?:\.[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?)*\.[a-z]{2,}$",
  );

  @override
  String? validate(String value) {
    if (skipEmpty(value)) return null;
    if (!value.contains('@')) return 'Email має містити @';
    if (value.contains('..')) return 'Email не може містити ".."';
    if (!_re.hasMatch(value)) return 'Некоректний email';
    return null;
  }
}

/// Український мобільний у нормалізованому вигляді +380XXXXXXXXX.
class PhoneUa extends Validator {
  @override
  String get name => 'PhoneUa';
  const PhoneUa();

  static const _operators = {
    '39',
    '50',
    '63',
    '66',
    '67',
    '68',
    '73',
    '89',
    '91',
    '92',
    '93',
    '94',
    '95',
    '96',
    '97',
    '98',
    '99',
  };

  @override
  String? validate(String value) {
    if (skipEmpty(value)) return null;
    if (!RegExp(r'^\+380\d{9}$').hasMatch(value)) {
      return 'Формат: +380XXXXXXXXX (12 цифр)';
    }
    if (!_operators.contains(value.substring(4, 6))) {
      return 'Невідомий код оператора ${value.substring(4, 6)}';
    }
    return null;
  }
}

/// Ціле число в діапазоні.
class IntRange extends Validator {
  @override
  String get name => 'IntRange';
  final int min;
  final int max;
  const IntRange(this.min, this.max);

  @override
  String? validate(String value) {
    if (skipEmpty(value)) return null;
    final n = int.tryParse(value);
    if (n == null) return 'Має бути цілим числом';
    if (n < min || n > max) return 'Від $min до $max';
    return null;
  }
}

/// Дробове число в діапазоні.
class NumRange extends Validator {
  @override
  String get name => 'NumRange';
  final double min;
  final double max;
  const NumRange(this.min, this.max);

  @override
  String? validate(String value) {
    if (skipEmpty(value)) return null;
    final n = double.tryParse(value);
    if (n == null || n.isNaN || n.isInfinite) return 'Має бути числом';
    if (n < min || n > max) return 'Від ${_f(min)} до ${_f(max)}';
    return null;
  }

  static String _f(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : '$v';
}

/// URL з http/https і доменом. [host] - якщо потрібен конкретний сайт.
class Url extends Validator {
  @override
  String get name => 'Url';
  final String? host;
  const Url({this.host});

  @override
  String? validate(String value) {
    if (skipEmpty(value)) return null;
    final uri = Uri.tryParse(value);
    if (uri == null ||
        !(uri.scheme == 'http' || uri.scheme == 'https') ||
        !uri.host.contains('.')) {
      return 'Некоректне посилання';
    }
    if (host != null && uri.host != host && !uri.host.endsWith('.$host')) {
      return 'Посилання має вести на $host';
    }
    return null;
  }
}

/// Довільна перевірка.
class Custom extends Validator {
  @override
  String get name => 'Custom';
  final String? Function(String value) check;
  const Custom(this.check);

  @override
  String? validate(String value) => check(value);
}

/// Не пропускає підозрілі конструкції (на випадок, якщо дані обійшли санітизацію).
class NoMarkup extends Validator {
  @override
  String get name => 'NoMarkup';
  const NoMarkup();

  static final _danger = RegExp(
    r'<\s*/?\s*[a-z]|javascript:|on\w+\s*=',
    caseSensitive: false,
  );

  @override
  String? validate(String value) =>
      _danger.hasMatch(value) ? 'Недопустимий HTML / скрипт' : null;
}
