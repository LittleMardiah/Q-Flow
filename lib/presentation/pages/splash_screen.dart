import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';

import '../../data/datasources/local/database_init.dart';
import '../../data/repositories/settings_repository_impl.dart';
import '../../domain/entities/settings_model.dart';
import '../widgets/main_scaffold.dart';
import 'welcome_screen.dart';

/// F015: Splash screen startup.
///
/// Menampilkan logo, nama app, dan tagline selama minimal [_minDisplay].
/// Di dalamnya database diinisialisasi (idempotent via [DatabaseInit]) dan
/// device tier terdeteksi. Setelah itu:
///   - first run  -> [WelcomeScreen] (onboarding)
///   - sudah      -> [MainScaffold]
class SplashScreen extends StatefulWidget {
  final Database? db;
  final ValueChanged<SettingsModel>? onSettingsChanged;

  const SplashScreen({super.key, this.db, this.onSettingsChanged});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  static const Duration _minDisplay = Duration(milliseconds: 2500);

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final DateTime started = DateTime.now();

    Database? db = widget.db;
    try {
      db ??= await DatabaseInit.initDatabase();
    } catch (_) {
      db = null;
    }

    // Pastikan splash tampil 2-3 detik walaupun inisialisasi sangat cepat.
    final Duration elapsed = DateTime.now().difference(started);
    final Duration remaining = _minDisplay - elapsed;
    if (remaining > Duration.zero) {
      await Future<void>.delayed(remaining);
    }

    if (!mounted) {
      return;
    }

    // Tanpa database tidak bisa cek first_run -> degradasi lembut ke
    // MainScaffold (konsisten dengan perilaku app sebelumnya).
    if (db == null) {
      _navigate(db, false);
      return;
    }

    bool firstRun = true;
    try {
      final SettingsRepositoryImpl repo = SettingsRepositoryImpl(db);
      firstRun = await repo.getFirstRun(SettingsRepositoryImpl.defaultUserId);
    } catch (_) {
      firstRun = false;
    }

    _navigate(db, firstRun);
  }

  void _navigate(Database? db, bool firstRun) {
    if (!mounted) {
      return;
    }
    final Widget next = firstRun
        ? WelcomeScreen(db: db, onSettingsChanged: widget.onSettingsChanged)
        : MainScaffold(db: db, onSettingsChanged: widget.onSettingsChanged);

    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(builder: (_) => next),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: scheme.surface,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Container(
              width: 104,
              height: 104,
              decoration: BoxDecoration(
                color: scheme.primaryContainer,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.auto_stories,
                size: 56,
                color: scheme.primary,
              ),
            ),
            const SizedBox(height: 24),
            const Text(
              'Q-Flow',
              style: TextStyle(fontSize: 34, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              'Smart Quran Memorization',
              style: TextStyle(fontSize: 15, color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 48),
            Text(
              'Powered by FSRS · Offline-first',
              style: TextStyle(fontSize: 12, color: scheme.outline),
            ),
          ],
        ),
      ),
    );
  }
}