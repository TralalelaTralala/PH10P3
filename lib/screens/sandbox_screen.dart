import 'package:flutter/material.dart';

import '../models/student.dart';
import '../validation/schema.dart';

/// Пісочниця: показує покроково, як санітайзери змінюють ввід
/// і що кажуть валідатори.
class SandboxScreen extends StatefulWidget {
  const SandboxScreen({super.key});

  @override
  State<SandboxScreen> createState() => _SandboxScreenState();
}

class _SandboxScreenState extends State<SandboxScreen> {
  final Schema _schema = studentSchema;
  String _field = 'notes';
  final _input = TextEditingController();

  static const _examples = <String, List<String>>{
    'fullName': [
      '  іВАН   пЕТРЕНКО ',
      "<b>андрій</b> мельник-д'ярко",
      'Ivan Petrenko',
    ],
    'email': ['  Ivan.P@KPI.UA ', 'mailto:test@ukr.net', 'ivan..p@kpi'],
    'phone': ['(067) 123-45-67', '380501112233', '+380121234567'],
    'age': [' 19 ', '15', 'двадцять'],
    'groupCode': ['іп 21', 'кн__22', 'ip-21'],
    'average': ['92,5', '1 000', 'abc'],
    'github': [
      'GitHub.com/olenak/',
      'gitlab.com/user',
      'https://github.com/a/b/c',
    ],
    'notes': [
      '<script>alert("XSS")</script>Привіт,   <b>світ</b>!',
      'Рядок\u0000з​нулями',
      '<img src=x onerror=alert(1)>',
    ],
  };

  @override
  void initState() {
    super.initState();
    _input.text = _examples[_field]!.first;
    _input.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  String _visible(String s) => s
      .replaceAll('\u0000', '␀')
      .replaceAll('​', '⟨ZWSP⟩')
      .replaceAll('\n', '↵')
      .replaceAllMapped(RegExp(r'^ +| +$'), (m) => '·' * m[0]!.length);

  @override
  Widget build(BuildContext context) {
    final rule = _schema.rules[_field]!;
    final r = _schema.field(_field, _input.text);
    final mono = const TextStyle(fontFamily: 'monospace', fontSize: 13);

    return Scaffold(
      appBar: AppBar(title: const Text('Пісочниця валідації')),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          DropdownButtonFormField<String>(
            initialValue: _field,
            decoration: const InputDecoration(
              labelText: 'Поле',
              border: OutlineInputBorder(),
            ),
            items: [
              for (final e in _schema.rules.entries)
                DropdownMenuItem(value: e.key, child: Text(e.value.label)),
            ],
            onChanged: (v) => setState(() {
              _field = v!;
              _input.text = _examples[v]!.first;
            }),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _input,
            maxLines: 3,
            minLines: 1,
            style: mono,
            decoration: const InputDecoration(
              labelText: 'Сирий ввід',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            children: [
              for (final ex in _examples[_field]!)
                ActionChip(
                  label: Text(_visible(ex), overflow: TextOverflow.ellipsis),
                  onPressed: () => _input.text = ex,
                ),
            ],
          ),
          const SizedBox(height: 12),
          _card(
            'Санітизація (${rule.sanitizers.length} кроків)',
            Icons.cleaning_services_outlined,
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final s in rule.sanitizers)
                  Builder(
                    builder: (_) {
                      final step = r.steps
                          .where((x) => x.sanitizer == s.name)
                          .firstOrNull;
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              step == null ? Icons.remove : Icons.auto_fix_high,
                              size: 18,
                              color: step == null ? Colors.grey : Colors.blue,
                            ),
                            const SizedBox(width: 6),
                            SizedBox(
                              width: 130,
                              child: Text(
                                s.name,
                                style: mono.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            Expanded(
                              child: Text(
                                step == null
                                    ? 'без змін'
                                    : _visible(step.after),
                                style: mono.copyWith(
                                  color: step == null ? Colors.grey : null,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                const Divider(),
                Text(
                  'Результат:',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                SelectableText(
                  r.clean.isEmpty ? '(порожньо)' : _visible(r.clean),
                  style: mono.copyWith(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          _card(
            'Валідація',
            r.isValid ? Icons.verified : Icons.gpp_bad,
            Column(
              children: [
                for (final v in rule.validators)
                  Builder(
                    builder: (_) {
                      final e = v.validate(r.clean);
                      return ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          e == null ? Icons.check_circle : Icons.cancel,
                          color: e == null ? Colors.green : Colors.red,
                        ),
                        title: Text(v.name, style: mono),
                        subtitle: e == null
                            ? null
                            : Text(
                                e,
                                style: TextStyle(color: Colors.red.shade700),
                              ),
                      );
                    },
                  ),
              ],
            ),
            color: r.isValid ? Colors.green.shade50 : Colors.red.shade50,
          ),
        ],
      ),
    );
  }

  Widget _card(String title, IconData icon, Widget child, {Color? color}) =>
      Card(
        color: color,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, size: 20),
                  const SizedBox(width: 6),
                  Text(
                    title,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              child,
            ],
          ),
        ),
      );
}
