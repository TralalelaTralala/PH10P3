import 'package:flutter_test/flutter_test.dart';
import 'package:validation_layer/models/student.dart';
import 'package:validation_layer/validation/sanitizers.dart';
import 'package:validation_layer/validation/validators.dart';

void main() {
  group('Sanitizers', () {
    test('StripHtml removes scripts, tags, comments, decodes entities', () {
      const s = StripHtml();
      expect(
        s.apply('<script>alert("x")</script>Привіт <b>світ</b><!-- c -->'),
        'Привіт світ',
      );
      expect(s.apply('a &amp; b &lt;i&gt;'), 'a & b ');
      expect(s.apply('<a href="javascript:evil()">link</a>'), 'link');
      expect(s.apply('рядок<br>новий'), 'рядок\nновий');
    });

    test('NameCase and apostrophes', () {
      expect(
        const NameCase().apply("андрій мельник-д'ярко"),
        'Андрій Мельник-Дʼярко',
      );
      expect(const NameCase().apply('ОЛЕНА коваленко'), 'Олена Коваленко');
    });

    test('NormalizePhone', () {
      const p = NormalizePhone();
      expect(p.apply('(067) 123-45-67'), '+380671234567');
      expect(p.apply('380671234567'), '+380671234567');
      expect(p.apply('+38 067 123 45 67'), '+380671234567');
      expect(p.apply('671234567'), '+380671234567');
      expect(p.apply(''), '');
    });

    test('email, number, url, group, control chars, truncate', () {
      expect(
        const NormalizeEmail().apply(' mailto:Ivan.P@KPI.UA '),
        'ivan.p@kpi.ua',
      );
      expect(const NormalizeNumber().apply(' 4,5 '), '4.5');
      expect(
        const NormalizeUrl().apply('GitHub.com/user/'),
        'https://github.com/user',
      );
      expect(const GroupCode().apply('іп 21'), 'ІП-21');
      expect(const GroupCode().apply('кн__21'), 'КН-21');
      expect(const RemoveControlChars().apply('a\u0000b​c'), 'abc');
      expect(const CollapseWhitespace().apply('a   b\t\nc'), 'a b c');
      expect(const Truncate(3).apply('абвгд'), 'абв');
    });
  });

  group('Validators', () {
    test('Email', () {
      const v = Email();
      expect(v.validate('ivan@kpi.ua'), isNull);
      expect(v.validate('ivan.kpi.ua'), contains('@'));
      expect(v.validate('ivan@@kpi.ua'), isNotNull);
      expect(v.validate('a..b@kpi.ua'), isNotNull);
      expect(v.validate('ivan@kpi'), isNotNull);
      expect(v.validate(''), isNull); // порожнє перевіряє Required
    });

    test('PhoneUa', () {
      const v = PhoneUa();
      expect(v.validate('+380671234567'), isNull);
      expect(v.validate('+380121234567'), contains('оператора'));
      expect(v.validate('+38067123'), isNotNull);
    });

    test('ranges, url, NoMarkup', () {
      expect(const IntRange(16, 99).validate('15'), 'Від 16 до 99');
      expect(const IntRange(16, 99).validate('abc'), contains('цілим'));
      expect(const NumRange(0, 100).validate('100.5'), isNotNull);
      expect(const NumRange(0, 100).validate('92.5'), isNull);
      expect(
        const Url(host: 'github.com').validate('https://gitlab.com/x'),
        contains('github.com'),
      );
      expect(const Url().validate('ftp://x.com'), isNotNull);
      expect(const NoMarkup().validate('<img onerror=1>'), isNotNull);
      expect(const NoMarkup().validate('звичайний текст'), isNull);
    });
  });

  group('Schema (student)', () {
    test('dirty but valid input is cleaned', () {
      final r = studentSchema.validate({
        'fullName': '  олена   КОВАЛЕНКО ',
        'email': ' Olena@KPI.ua ',
        'phone': '(067) 123-45-67',
        'age': ' 19 ',
        'groupCode': 'іп 21',
        'average': '92,5',
        'github': 'github.com/olenak/',
        'notes': '<script>x()</script><b>Староста</b>',
      });
      expect(r.isValid, isTrue, reason: '${r.errors}');
      expect(r.cleanData['fullName'], 'Олена Коваленко');
      expect(r.cleanData['email'], 'olena@kpi.ua');
      expect(r.cleanData['phone'], '+380671234567');
      expect(r.cleanData['groupCode'], 'ІП-21');
      expect(r.cleanData['average'], '92.5');
      expect(r.cleanData['github'], 'https://github.com/olenak');
      expect(r.cleanData['notes'], 'Староста');
      expect(
        r.fields['fullName']!.steps.map((s) => s.sanitizer),
        containsAll(['trim', 'collapseWhitespace', 'nameCase']),
      );
    });

    test('collects errors from every field, unknown fields ignored', () {
      final r = studentSchema.validate({
        'fullName': 'Ivan',
        'email': 'bad',
        'age': '200',
        'groupCode': '21',
        'average': 'abc',
        'github': 'gitlab.com/x',
        'isAdmin': 'true',
      });
      expect(r.isValid, isFalse);
      expect(
        r.errors.keys,
        containsAll([
          'fullName',
          'email',
          'age',
          'groupCode',
          'average',
          'github',
        ]),
      );
      expect(r.cleanData.containsKey('isAdmin'), isFalse);
      expect(
        r.errors['fullName']!.length,
        greaterThan(1),
      ); // кілька помилок одного поля
    });

    test('cross-field rule: under 18 needs phone', () {
      final base = {
        'fullName': 'Іван Петренко',
        'email': 'i@kpi.ua',
        'age': '17',
        'groupCode': 'ІП-21',
      };
      final r = studentSchema.validate(base);
      expect(r.formErrors.single, contains('18'));
      expect(
        studentSchema.validate({...base, 'phone': '0671234567'}).isValid,
        isTrue,
      );
    });
  });
}
