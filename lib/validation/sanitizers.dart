/// Санітайзер: перетворює сирий ввід на безпечне нормалізоване значення.
/// Виконуються ДО валідації, по черзі.
abstract class Sanitizer {
  const Sanitizer();

  /// Коротка назва для журналу кроків.
  String get name;

  String apply(String input);
}

/// Обрізає пробіли на краях.
class Trim extends Sanitizer {
  const Trim();
  @override
  String get name => 'trim';
  @override
  String apply(String input) => input.trim();
}

/// Кілька пробілів, табуляцій, переносів -> один пробіл.
class CollapseWhitespace extends Sanitizer {
  final bool keepNewLines;
  const CollapseWhitespace({this.keepNewLines = false});
  @override
  String get name => 'collapseWhitespace';
  @override
  String apply(String input) {
    if (!keepNewLines) return input.replaceAll(RegExp(r'\s+'), ' ');
    return input
        .split('\n')
        .map((l) => l.replaceAll(RegExp(r'[ \t\r\f\v]+'), ' ').trim())
        .join('\n')
        .replaceAll(RegExp(r'\n{3,}'), '\n\n');
  }
}

/// Прибирає керуючі символи (NUL, BEL ...), невидимі символи нульової ширини.
class RemoveControlChars extends Sanitizer {
  const RemoveControlChars();
  @override
  String get name => 'removeControlChars';
  @override
  String apply(String input) => input.replaceAll(
    RegExp(r'[\u0000-\u0008\u000B\u000C\u000E-\u001F\u007F​-‍﻿]'),
    '',
  );
}

/// Видаляє HTML: блоки script/style разом із вмістом, теги, коментарі;
/// декодує базові HTML-сутності.
class StripHtml extends Sanitizer {
  const StripHtml();
  @override
  String get name => 'stripHtml';

  static const _entities = {
    '&amp;': '&',
    '&lt;': '<',
    '&gt;': '>',
    '&quot;': '"',
    '&#39;': "'",
    '&nbsp;': ' ',
  };

  @override
  String apply(String input) {
    var s = input.replaceAll(
      RegExp(
        r'<(script|style|iframe)[^>]*>[\s\S]*?</\1\s*>',
        caseSensitive: false,
      ),
      '',
    );
    s = s.replaceAll(RegExp(r'<!--[\s\S]*?-->'), '');
    s = s.replaceAll(RegExp(r'<br\s*/?>|</p\s*>', caseSensitive: false), '\n');
    s = s.replaceAll(RegExp(r'<[^>]*>'), '');
    _entities.forEach((k, v) => s = s.replaceAll(k, v));
    // Після декодування могли знову зʼявитися < > - прибираємо, щоб не було тегів.
    return s.replaceAll(RegExp(r'<[^>]*>'), '').replaceAll('javascript:', '');
  }
}

/// «іВАН   пЕТРЕНКО-шевченко» -> «Іван Петренко-Шевченко».
/// Апострофи ' ` ’ замінюються на український ʼ.
class NameCase extends Sanitizer {
  const NameCase();
  @override
  String get name => 'nameCase';
  @override
  String apply(String input) {
    final s = input.replaceAll(RegExp("['`’‘]"), 'ʼ').toLowerCase();
    return s.replaceAllMapped(
      RegExp(r'(^|[\s\-])(\S)'),
      (m) => '${m[1]}${m[2]!.toUpperCase()}',
    );
  }
}

class LowerCase extends Sanitizer {
  const LowerCase();
  @override
  String get name => 'lowerCase';
  @override
  String apply(String input) => input.toLowerCase();
}

class UpperCase extends Sanitizer {
  const UpperCase();
  @override
  String get name => 'upperCase';
  @override
  String apply(String input) => input.toUpperCase();
}

/// Email: прибирає пробіли всередині, mailto:, нижній регістр.
class NormalizeEmail extends Sanitizer {
  const NormalizeEmail();
  @override
  String get name => 'normalizeEmail';
  @override
  String apply(String input) => input
      .replaceAll(RegExp(r'\s'), '')
      .replaceFirst(RegExp('^mailto:', caseSensitive: false), '')
      .toLowerCase();
}

/// Телефон: «(099) 123-45-67», «0991234567», «380991234567» -> «+380991234567».
class NormalizePhone extends Sanitizer {
  const NormalizePhone();
  @override
  String get name => 'normalizePhone';
  @override
  String apply(String input) {
    final digits = input.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) return '';
    if (digits.length == 10 && digits.startsWith('0')) return '+38$digits';
    if (digits.length == 12 && digits.startsWith('380')) return '+$digits';
    if (digits.length == 9) return '+380$digits';
    return input.trim().startsWith('+') ? '+$digits' : digits;
  }
}

/// Число: «4,5» -> «4.5», прибирає пробіли між розрядами.
class NormalizeNumber extends Sanitizer {
  const NormalizeNumber();
  @override
  String get name => 'normalizeNumber';
  @override
  String apply(String input) =>
      input.replaceAll(RegExp(r'[\s ]'), '').replaceAll(',', '.');
}

/// Тільки цифри.
class DigitsOnly extends Sanitizer {
  const DigitsOnly();
  @override
  String get name => 'digitsOnly';
  @override
  String apply(String input) => input.replaceAll(RegExp(r'\D'), '');
}

/// URL: додає https://, хост у нижній регістр, прибирає кінцевий слеш.
class NormalizeUrl extends Sanitizer {
  const NormalizeUrl();
  @override
  String get name => 'normalizeUrl';
  @override
  String apply(String input) {
    var s = input.replaceAll(RegExp(r'\s'), '');
    if (s.isEmpty) return s;
    if (!RegExp(r'^[a-z]+://', caseSensitive: false).hasMatch(s)) {
      s = 'https://$s';
    }
    final uri = Uri.tryParse(s);
    if (uri == null) return s;
    var out = uri
        .replace(scheme: uri.scheme.toLowerCase(), host: uri.host.toLowerCase())
        .toString();
    if (out.endsWith('/') && !uri.hasQuery) {
      out = out.substring(0, out.length - 1);
    }
    return out;
  }
}

/// Код групи: «іп 21», «іп_21» -> «ІП-21».
class GroupCode extends Sanitizer {
  const GroupCode();
  @override
  String get name => 'groupCode';
  @override
  String apply(String input) => input
      .toUpperCase()
      .replaceAll(RegExp(r'[\s_\u2013\u2014]+'), '-')
      .replaceAll(RegExp(r'-+'), '-');
}

/// Обрізає до [max] символів.
class Truncate extends Sanitizer {
  final int max;
  const Truncate(this.max);
  @override
  String get name => 'truncate($max)';
  @override
  String apply(String input) => input.runes.length <= max
      ? input
      : String.fromCharCodes(input.runes.take(max));
}
