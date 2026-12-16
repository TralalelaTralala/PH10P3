import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../data/student_repository.dart';

/// Журнал помилок: валідація, обмеження БД, збої.
class ErrorLogScreen extends StatefulWidget {
  const ErrorLogScreen({super.key});

  @override
  State<ErrorLogScreen> createState() => _ErrorLogScreenState();
}

class _ErrorLogScreenState extends State<ErrorLogScreen> {
  final _repo = StudentRepository();
  List<ErrorLogEntry> _items = [];

  static const _kinds = {
    'validation': ('Валідація', Icons.rule, Colors.orange),
    'constraint': ('Обмеження БД', Icons.storage, Colors.red),
    'storage': ('Збереження', Icons.sd_card_alert, Colors.purple),
    'unexpected': ('Неочікувана', Icons.bug_report, Colors.brown),
  };

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final items = await _repo.errorLog();
    if (mounted) setState(() => _items = items);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Журнал помилок'),
      actions: [
        IconButton(
          tooltip: 'Очистити журнал',
          icon: const Icon(Icons.delete_sweep_outlined),
          onPressed: _items.isEmpty
              ? null
              : () async {
                  await _repo.clearLog();
                  _load();
                },
        ),
      ],
    ),
    body: _items.isEmpty
        ? const Center(child: Text('Помилок немає'))
        : ListView(
            children: [
              for (final e in _items)
                Builder(
                  builder: (context) {
                    final (label, icon, color) =
                        _kinds[e.kind] ?? ('Інше', Icons.error, Colors.grey);
                    return ExpansionTile(
                      leading: Icon(icon, color: color),
                      title: Text(
                        e.message,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        '$label · ${e.operation} · ${DateFormat('dd.MM HH:mm:ss').format(e.at)}',
                      ),
                      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                      expandedCrossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SelectableText(
                          e.details.isEmpty ? '(без деталей)' : e.details,
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 12,
                          ),
                        ),
                      ],
                    );
                  },
                ),
            ],
          ),
  );
}
