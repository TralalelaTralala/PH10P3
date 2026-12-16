import 'package:flutter/material.dart';

import '../data/student_repository.dart';
import '../models/student.dart';
import 'error_log_screen.dart';
import 'sandbox_screen.dart';
import 'student_form.dart';

/// Список студентів (усі записи пройшли валідаційний шар).
class StudentsScreen extends StatefulWidget {
  const StudentsScreen({super.key});

  @override
  State<StudentsScreen> createState() => _StudentsScreenState();
}

class _StudentsScreenState extends State<StudentsScreen> {
  final _repo = StudentRepository();
  final _search = TextEditingController();
  List<Student> _items = [];
  int _errors = 0;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final r = await _repo.getAll(search: _search.text);
    final errors = await _repo.errorCount();
    if (!mounted) return;
    r.when(
      success: (items) => setState(() {
        _items = items;
        _errors = errors;
        _loading = false;
      }),
      failure: (e) {
        setState(() => _loading = false);
        _snack(e.message, error: true);
      },
    );
  }

  void _snack(String text, {bool error = false}) =>
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(text),
            backgroundColor: error ? Colors.red.shade700 : null,
          ),
        );

  Future<void> _open(Widget screen) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
    _load();
  }

  Future<void> _delete(Student s) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Видалити студента?'),
        content: Text(s.fullName),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Скасувати'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Видалити'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final r = await _repo.delete(s.id!);
    if (!mounted) return;
    r.when(
      success: (_) => _snack('Видалено'),
      failure: (e) => _snack(e.message, error: true),
    );
    _load();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Студенти'),
      actions: [
        IconButton(
          tooltip: 'Пісочниця валідації',
          icon: const Icon(Icons.science_outlined),
          onPressed: () => _open(const SandboxScreen()),
        ),
        IconButton(
          tooltip: 'Журнал помилок',
          onPressed: () => _open(const ErrorLogScreen()),
          icon: Badge(
            isLabelVisible: _errors > 0,
            label: Text('$_errors'),
            child: const Icon(Icons.report_gmailerrorred),
          ),
        ),
      ],
    ),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: () => _open(const StudentForm()),
      icon: const Icon(Icons.person_add_alt_1),
      label: const Text('Студент'),
    ),
    body: _loading
        ? const Center(child: CircularProgressIndicator())
        : Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                child: TextField(
                  controller: _search,
                  onChanged: (_) => _load(),
                  decoration: const InputDecoration(
                    hintText: 'Пошук: ПІБ, email, група',
                    prefixIcon: Icon(Icons.search),
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ),
              Expanded(
                child: _items.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.verified_user_outlined,
                              size: 72,
                              color: Colors.blueGrey,
                            ),
                            const SizedBox(height: 12),
                            const Text('Записів немає'),
                            const SizedBox(height: 12),
                            if (_search.text.isEmpty)
                              OutlinedButton.icon(
                                onPressed: () async {
                                  await _repo.seedDemo();
                                  _load();
                                },
                                icon: const Icon(Icons.auto_awesome),
                                label: const Text('Завантажити демо-дані'),
                              ),
                          ],
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.only(bottom: 88),
                        itemCount: _items.length,
                        itemBuilder: (_, i) => _tile(_items[i]),
                      ),
              ),
            ],
          ),
  );

  Widget _tile(Student s) => Card(
    margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
    child: ListTile(
      leading: CircleAvatar(
        child: Text(s.fullName.split(' ').take(2).map((w) => w[0]).join()),
      ),
      title: Text(
        s.fullName,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        [
          '${s.groupCode} · ${s.age} р.${s.average != null ? ' · бал ${s.average}' : ''}',
          s.email,
          if (s.phone != null) s.phone!,
        ].join('\n'),
      ),
      isThreeLine: true,
      onTap: () => _open(StudentForm(student: s)),
      trailing: IconButton(
        tooltip: 'Видалити студента',
        icon: const Icon(Icons.delete_outline),
        onPressed: () => _delete(s),
      ),
    ),
  );
}
