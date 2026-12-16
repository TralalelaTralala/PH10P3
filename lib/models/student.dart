import '../validation/sanitizers.dart';
import '../validation/schema.dart';
import '../validation/validators.dart';

/// Студент. Створюється ЛИШЕ з очищених і перевірених даних.
class Student {
  final int? id;
  final String fullName;
  final String email;
  final String? phone;
  final int age;
  final String groupCode;
  final double? average;
  final String? github;
  final String notes;
  final DateTime createdAt;
  final DateTime updatedAt;

  const Student({
    this.id,
    required this.fullName,
    required this.email,
    this.phone,
    required this.age,
    required this.groupCode,
    this.average,
    this.github,
    this.notes = '',
    required this.createdAt,
    required this.updatedAt,
  });

  /// З результату валідації (cleanData) -> модель.
  factory Student.fromClean(
    Map<String, String> d, {
    int? id,
    DateTime? createdAt,
  }) {
    String? opt(String k) => (d[k] ?? '').isEmpty ? null : d[k];
    final now = DateTime.now();
    return Student(
      id: id,
      fullName: d['fullName']!,
      email: d['email']!,
      phone: opt('phone'),
      age: int.parse(d['age']!),
      groupCode: d['groupCode']!,
      average: opt('average') == null ? null : double.parse(d['average']!),
      github: opt('github'),
      notes: d['notes'] ?? '',
      createdAt: createdAt ?? now,
      updatedAt: now,
    );
  }

  /// Модель -> сирі значення форми (для редагування).
  Map<String, String> toForm() => {
    'fullName': fullName,
    'email': email,
    'phone': phone ?? '',
    'age': '$age',
    'groupCode': groupCode,
    'average': average == null ? '' : _num(average!),
    'github': github ?? '',
    'notes': notes,
  };

  static String _num(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : '$v';

  Map<String, Object?> toMap() => {
    if (id != null) 'id': id,
    'fullName': fullName,
    'email': email,
    'phone': phone,
    'age': age,
    'groupCode': groupCode,
    'average': average,
    'github': github,
    'notes': notes,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
  };

  factory Student.fromMap(Map<String, Object?> m) => Student(
    id: m['id'] as int,
    fullName: m['fullName'] as String,
    email: m['email'] as String,
    phone: m['phone'] as String?,
    age: m['age'] as int,
    groupCode: m['groupCode'] as String,
    average: (m['average'] as num?)?.toDouble(),
    github: m['github'] as String?,
    notes: (m['notes'] as String?) ?? '',
    createdAt: DateTime.parse(m['createdAt'] as String),
    updatedAt: DateTime.parse((m['updatedAt'] ?? m['createdAt']) as String),
  );
}

/// Схема валідації студента: що чистимо і що перевіряємо в кожному полі.
final studentSchema = Schema(
  {
    'fullName': FieldRule(
      'ПІБ',
      sanitizers: const [
        RemoveControlChars(),
        StripHtml(),
        Trim(),
        CollapseWhitespace(),
        NameCase(),
      ],
      validators: [
        const Required(),
        const MinLength(5),
        const MaxLength(80),
        Pattern(
          RegExp(r"^[А-ЩЬЮЯЄІЇҐа-щьюяєіїґʼ\- ]+$"),
          'Лише українські літери, пробіл, дефіс, апостроф',
        ),
        Custom(
          (v) => v.split(' ').where((w) => w.isNotEmpty).length < 2
              ? 'Вкажіть імʼя та прізвище'
              : null,
        ),
      ],
    ),
    'email': const FieldRule(
      'Email',
      sanitizers: [RemoveControlChars(), Trim(), NormalizeEmail()],
      validators: [Required(), MaxLength(100), Email()],
    ),
    'phone': const FieldRule(
      'Телефон',
      sanitizers: [Trim(), NormalizePhone()],
      validators: [PhoneUa()],
    ),
    'age': const FieldRule(
      'Вік',
      sanitizers: [Trim(), NormalizeNumber()],
      validators: [Required(), IntRange(16, 99)],
    ),
    'groupCode': FieldRule(
      'Група',
      sanitizers: const [Trim(), GroupCode()],
      validators: [
        const Required(),
        Pattern(RegExp(r'^[А-ЩЬЮЯЄІЇҐ]{2,4}-\d{2}$'), 'Формат: ІП-21'),
      ],
    ),
    'average': const FieldRule(
      'Середній бал',
      sanitizers: [Trim(), NormalizeNumber()],
      validators: [NumRange(0, 100)],
    ),
    'github': FieldRule(
      'GitHub',
      sanitizers: const [Trim(), NormalizeUrl()],
      validators: [
        const Url(host: 'github.com'),
        Custom(
          (v) =>
              v.isEmpty ||
                  RegExp(r'^https://github\.com/[A-Za-z0-9-]{1,39}$')
                      .hasMatch(v)
              ? null
              : 'Формат: github.com/username',
        ),
      ],
    ),
    'notes': const FieldRule(
      'Примітки',
      sanitizers: [
        RemoveControlChars(),
        StripHtml(),
        CollapseWhitespace(keepNewLines: true),
        Trim(),
        Truncate(500),
      ],
      validators: [MaxLength(500), NoMarkup()],
    ),
  },
  formRules: [
    // Перевірка між полями
    (d) => int.parse(d['age']!) < 18 && (d['phone'] ?? '').isEmpty
        ? 'Для студентів молодше 18 років потрібен телефон'
        : null,
  ],
);
