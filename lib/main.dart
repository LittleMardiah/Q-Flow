import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';

import 'data/datasources/local/database_init.dart';
import 'presentation/widgets/main_scaffold.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  Database? db;
  try {
    db = await DatabaseInit.initDatabase();
  } catch (_) {
    db = null;
  }

  runApp(QFlowApp(db: db));
}

class QFlowApp extends StatelessWidget {
  final Database? db;

  const QFlowApp({super.key, this.db});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Q-Flow',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
        useMaterial3: true,
      ),
      home: MainScaffold(db: db),
    );
  }
}
