import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';

import 'data/datasources/local/database_init.dart';
import 'data/repositories/settings_repository_impl.dart';
import 'domain/entities/settings_model.dart';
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

class QFlowApp extends StatefulWidget {
  final Database? db;

  const QFlowApp({super.key, this.db});

  @override
  State<QFlowApp> createState() => _QFlowAppState();
}

class _QFlowAppState extends State<QFlowApp> {
  ThemeMode _themeMode = ThemeMode.light;

  @override
  void initState() {
    super.initState();
    _loadPersistedTheme();
  }

  Future<void> _loadPersistedTheme() async {
    final Database? db = widget.db;
    if (db == null) {
      return;
    }
    final SettingsModel settings = await SettingsRepositoryImpl(db)
        .getSettings(SettingsRepositoryImpl.defaultUserId);
    _applyThemeFromSettings(settings, force: true);
  }

  void _handleSettingsChanged(SettingsModel settings) {
    _applyThemeFromSettings(settings);
  }

  void _applyThemeFromSettings(SettingsModel settings, {bool force = false}) {
    final ThemeMode next = switch (settings.themeMode) {
      'dark' => ThemeMode.dark,
      'auto' || 'system' => ThemeMode.system,
      _ => ThemeMode.light,
    };
    if (mounted && (force || next != _themeMode)) {
      setState(() => _themeMode = next);
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Q-Flow',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
        useMaterial3: true,
      ),
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.deepPurple,
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
      ),
      themeMode: _themeMode,
      home: MainScaffold(
        db: widget.db,
        onSettingsChanged: _handleSettingsChanged,
      ),
    );
  }
}
