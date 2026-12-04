import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';

import 'data/datasources/local/database_init.dart';
import 'data/repositories/settings_repository_impl.dart';
import 'domain/entities/settings_model.dart';
import 'presentation/l10n/qflow_l10n.dart';
import 'presentation/pages/splash_screen.dart';
import 'presentation/theme/qflow_theme.dart';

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
  String _languageCode = SettingsModel.defaultLanguageCode;

  @override
  void initState() {
    super.initState();
    _loadPersistedTheme();
  }

  Future<void> _loadPersistedTheme() async {
    final Database? db = widget.db;
    // Koneksi yang sudah tertutup (mis. sqflite menutupnya setelah error
    // fatal) tidak boleh dipakai: query akan melempar database_closed dan
    // menjadi unhandled async error saat startup.
    if (db == null || !db.isOpen) {
      return;
    }
    try {
      final SettingsModel settings = await SettingsRepositoryImpl(db)
          .getSettings(SettingsRepositoryImpl.defaultUserId);
      _applyThemeFromSettings(settings, force: true);
    } catch (_) {
      // Tema tetap memakai default; startup tidak boleh gagal karena
      // preferensi yang tidak terbaca.
    }
  }

  void _handleSettingsChanged(SettingsModel settings) {
    _applyThemeFromSettings(settings);
  }

  void _applyThemeFromSettings(SettingsModel settings, {bool force = false}) {
    // Model 6: pilihan kanvas `Sunlit Sand` / `Basalt Night` adalah sumber
    // kebenaran tema terang/gelap. Mode `auto`/`system` tetap mengikuti OS.
    final ThemeMode next;
    if (settings.themeMode == 'auto' || settings.themeMode == 'system') {
      next = ThemeMode.system;
    } else {
      next = settings.model6ThemeMode == 'dark'
          ? ThemeMode.dark
          : ThemeMode.light;
    }
    final String nextLang = settings.languageCode;
    if (mounted && (force || next != _themeMode || nextLang != _languageCode)) {
      setState(() {
        _themeMode = next;
        _languageCode = nextLang;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Q-Flow',
      debugShowCheckedModeBanner: false,
      theme: QFlowTheme.light,
      darkTheme: QFlowTheme.dark,
      themeAnimationDuration: const Duration(milliseconds: 200),
      themeAnimationCurve: Curves.easeOutCubic,
      themeMode: _themeMode,
      builder: (BuildContext context, Widget? child) {
        return QFlowL10nScope(
          languageCode: _languageCode,
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: SplashScreen(
        db: widget.db,
        onSettingsChanged: _handleSettingsChanged,
      ),
    );
  }
}
