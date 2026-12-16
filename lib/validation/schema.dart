import 'sanitizers.dart';
import 'validators.dart';

/// Правило одного поля: спершу санітайзери, потім валідатори.
class FieldRule {
  final String label;
  final List<Sanitizer> sanitizers;
  final List<Validator> validators;
  const FieldRule(
    this.label, {
    this.sanitizers = const [],
    this.validators = const [],
  });
}

/// Крок санітизації (для показу користувачу, що змінилося).
class SanitizeStep {
  final String sanitizer;
  final String before;
  final String after;
  const SanitizeStep(this.sanitizer, this.before, this.after);
}

/// Результат обробки одного поля.
class FieldResult {
  final String raw;
  final String clean;
  final List<SanitizeStep> steps;
  final List<String> errors;
  const FieldResult(this.raw, this.clean, this.steps, this.errors);

  bool get isValid => errors.isEmpty;
  bool get changed => raw != clean;
}

/// Результат обробки всієї форми.
class ValidationResult {
  final Map<String, FieldResult> fields;
  final List<String> formErrors;
  const ValidationResult(this.fields, [this.formErrors = const []]);

  bool get isValid =>
      formErrors.isEmpty && fields.values.every((f) => f.isValid);
  Map<String, String> get cleanData =>
      fields.map((k, v) => MapEntry(k, v.clean));
  Map<String, List<String>> get errors => {
    for (final e in fields.entries)
      if (e.value.errors.isNotEmpty) e.key: e.value.errors,
    if (formErrors.isNotEmpty) '_form': formErrors,
  };
  int get errorCount =>
      fields.values.fold(0, (s, f) => s + f.errors.length) + formErrors.length;
}

/// Перевірка між полями (cross-field). Повертає текст помилки або null.
typedef FormRule = String? Function(Map<String, String> clean);

/// Схема сутності: правила для полів + правила форми.
class Schema {
  final Map<String, FieldRule> rules;
  final List<FormRule> formRules;
  const Schema(this.rules, {this.formRules = const []});

  /// Санітизація одного значення з журналом кроків.
  (String, List<SanitizeStep>) sanitize(String field, String raw) {
    final rule = rules[field];
    if (rule == null) return (raw, const []);
    var value = raw;
    final steps = <SanitizeStep>[];
    for (final s in rule.sanitizers) {
      final next = s.apply(value);
      if (next != value) steps.add(SanitizeStep(s.name, value, next));
      value = next;
    }
    return (value, steps);
  }

  /// Повна обробка поля: санітизація + усі валідатори (збираємо всі помилки).
  FieldResult field(String field, String raw) {
    final (clean, steps) = sanitize(field, raw);
    final errors = <String>[];
    for (final v in rules[field]?.validators ?? const <Validator>[]) {
      final e = v.validate(clean);
      if (e != null) {
        errors.add(e);
        if (v is Required) break; // далі немає сенсу перевіряти порожнє поле
      }
    }
    return FieldResult(raw, clean, steps, errors);
  }

  /// Обробка всієї форми. Невідомі поля відкидаються (whitelist).
  ValidationResult validate(Map<String, String?> raw) {
    final fields = {for (final f in rules.keys) f: field(f, raw[f] ?? '')};
    final clean = fields.map((k, v) => MapEntry(k, v.clean));
    final formErrors = [
      for (final r in formRules)
        if (fields.values.every((f) => f.isValid)) ?r(clean),
    ];
    return ValidationResult(fields, formErrors);
  }
}
