import 'dart:async';

import 'package:flutter/material.dart';

import 'data/app_database.dart';
import 'data/student_repository.dart';
import 'screens/students_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final repo = StudentRepository();

  // Глобальна обробка неочікуваних помилок -> журнал.
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    unawaited(repo.logUnexpected(details.exception, details.stack));
  };
  WidgetsBinding.instance.platformDispatcher.onError = (error, stack) {
    unawaited(repo.logUnexpected(error, stack));
    return true;
  };

  Object? initError;
  try {
    await AppDatabase.instance.database;
  } catch (e) {
    initError = e;
  }
  runApp(ValidationApp(initError: initError));
}

class ValidationApp extends StatelessWidget {
  final Object? initError;
  const ValidationApp({super.key, this.initError});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Валідація даних',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: Colors.blueGrey),
      useMaterial3: true,
    ),
    home: initError == null
        ? const StudentsScreen()
        : Scaffold(
            body: Center(
              child: Text(
                'Не вдалося відкрити БД:\n$initError',
                textAlign: TextAlign.center,
              ),
            ),
          ),
  );
}
