import 'package:flutter/material.dart';

import '../data/student_repository.dart';
import '../models/student.dart';
import '../validation/errors.dart';
import '../validation/schema.dart';
import '../validation/validators.dart';

/// Форма студента з валідацією «на льоту»:
/// під полем видно помилки та значення після санітизації.
class StudentForm extends StatefulWidget {
  final Student? student;
  const StudentForm({super.key, this.student});

  @override
  State<StudentForm> createState() => _StudentFormState();
}

class _StudentFormState extends State<StudentForm> {
  final _repo = StudentRepository();
  final Schema _schema = studentSchema;
  late final Map<String, TextEditingController> _ctrl;
  final Set<String> _touched = {};
  final Map<String, String> _serverErrors = {}; // помилки від БД (UNIQUE)
  List<String> _formErrors = [];
  bool _submitted = false;
  bool _saving = false;

  static const _fields = <(String, IconData, TextInputType, int)>[
    ('fullName', Icons.badge_outlined, TextInputType.name, 1),
    ('email', Icons.alternate_email, TextInputType.emailAddress, 1),
    ('phone', Icons.phone_outlined, TextInputType.phone, 1),
    ('age', Icons.cake_outlined, TextInputType.number, 1),
    ('groupCode', Icons.groups_outlined, TextInputType.text, 1),
    ('average', Icons.grade_outlined, TextInputType.number, 1),
    ('github', Icons.code, TextInputType.url, 1),
    ('notes', Icons.notes, TextInputType.multiline, 3),
  ];

  @override
  void initState() {
    super.initState();
    final init = widget.student?.toForm() ?? {};
    _ctrl = {
      for (final f in _schema.rules.keys)
        f: TextEditingController(text: init[f] ?? ''),
    };
  }

  @override
  void dispose() {
    for (final c in _ctrl.values) {
      c.dispose();
    }
    super.dispose();
  }

  Map<String, String> get _raw => _ctrl.map((k, c) => MapEntry(k, c.text));

  Future<void> _save({bool unsafe = false}) async {
    setState(() {
      _submitted = true;
      _saving = true;
      _serverErrors.clear();
    });
    final AppException? error;
    if (unsafe) {
      // ДЕМО: сирі дані прямо в БД, без санітизації і валідації.
      final r = await _repo.insertRawUnsafe({
        for (final e in _raw.entries)
          if (e.value.isNotEmpty)
            e.key: e.key == 'age' ? int.tryParse(e.value) ?? e.value : e.value,
      });
      error = r.when(success: (_) => null, failure: (e) => e);
    } else {
      final r = await _repo.save(_raw, existing: widget.student);
      error = r.when(success: (_) => null, failure: (e) => e);
    }
    if (!mounted) return;
    setState(() => _saving = false);

    switch (error) {
      case null:
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Збережено (дані очищено та перевірено)'),
          ),
        );
      case ValidationException(:final fieldErrors, :final message):
        setState(() => _formErrors = fieldErrors['_form'] ?? []);
        _snack(message);
      case ConstraintException(:final field, :final message):
        if (field != null) setState(() => _serverErrors[field] = message);
        _snack(message);
      case StorageException(:final message):
        _snack(message);
    }
  }

  void _snack(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(content: Text(text), backgroundColor: Colors.red.shade700),
    );

  @override
  Widget build(BuildContext context) {
    final results = {
      for (final f in _schema.rules.keys) f: _schema.field(f, _ctrl[f]!.text),
    };
    final errorCount = results.values.fold<int>(
      0,
      (s, r) => s + r.errors.length,
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.student == null ? 'Новий студент' : 'Редагування'),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Більше',
            onSelected: (_) => _save(unsafe: true),
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'unsafe',
                child: Text('Зберегти БЕЗ валідації (демо CHECK)'),
              ),
            ],
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: errorCount == 0
                  ? Colors.green.shade50
                  : Colors.orange.shade50,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                Icon(
                  errorCount == 0 ? Icons.check_circle : Icons.info_outline,
                  color: errorCount == 0
                      ? Colors.green.shade700
                      : Colors.orange.shade800,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    errorCount == 0
                        ? 'Усі поля коректні'
                        : 'Помилок: $errorCount. Дані очищуються автоматично перед перевіркою.',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          for (final (f, icon, kb, lines) in _fields) ...[
            _field(f, icon, kb, lines, results[f]!),
            const SizedBox(height: 10),
          ],
          for (final e in _formErrors)
            Card(
              color: Colors.red.shade50,
              child: ListTile(
                leading: Icon(Icons.rule, color: Colors.red.shade700),
                title: Text(e),
              ),
            ),
          const SizedBox(height: 8),
          SizedBox(
            height: 48,
            child: FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: const Icon(Icons.save),
              label: const Text('Зберегти'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _field(
    String f,
    IconData icon,
    TextInputType kb,
    int lines,
    FieldResult r,
  ) {
    final rule = _schema.rules[f]!;
    final show = _submitted || _touched.contains(f);
    final errors = [...r.errors, ?_serverErrors[f]];
    final required = rule.validators.any((v) => v is Required);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: _ctrl[f],
          keyboardType: kb,
          minLines: lines,
          maxLines: lines == 1 ? 1 : 6,
          onChanged: (_) => setState(() {
            _touched.add(f);
            _serverErrors.remove(f);
          }),
          decoration: InputDecoration(
            labelText: '${rule.label}${required ? ' *' : ''}',
            prefixIcon: Icon(icon),
            border: const OutlineInputBorder(),
            errorText: show && errors.isNotEmpty ? errors.join('\n') : null,
            errorMaxLines: 4,
            suffixIcon: show && _ctrl[f]!.text.isNotEmpty
                ? Icon(
                    errors.isEmpty ? Icons.check_circle : Icons.error,
                    color: errors.isEmpty ? Colors.green : Colors.red,
                  )
                : null,
          ),
        ),
        if (r.changed && r.clean.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
            child: Text.rich(
              TextSpan(
                children: [
                  const TextSpan(
                    text: '→ буде збережено: ',
                    style: TextStyle(color: Colors.blueGrey),
                  ),
                  TextSpan(
                    text: r.clean,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ],
              ),
              style: const TextStyle(fontSize: 12),
            ),
          ),
      ],
    );
  }
}
