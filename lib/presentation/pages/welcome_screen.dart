import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';

import '../../data/repositories/settings_repository_impl.dart';
import '../../domain/entities/settings_model.dart';
import '../navigation/qflow_route.dart';
import '../widgets/main_scaffold.dart';
import 'language_selection_screen.dart';

/// F015: Welcome screen (first run).
///
/// Menjelaskan tujuan Q-Flow. "Get Started" membuka Language Selection;
/// "Skip" langsung masuk ke [MainScaffold] dan menandai first-run selesai.
class WelcomeScreen extends StatefulWidget {
  final Database? db;
  final ValueChanged<SettingsModel>? onSettingsChanged;

  const WelcomeScreen({super.key, this.db, this.onSettingsChanged});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  Future<void> _openLanguageSelection() async {
    await Navigator.of(context).pushReplacement(
      QFlowPageRoute<void>(
        builder: (_) => LanguageSelectionScreen(
          db: widget.db,
          onSettingsChanged: widget.onSettingsChanged,
        ),
      ),
    );
  }

  Future<void> _skip() async {
    final Database? db = widget.db;
    if (db != null) {
      try {
        await SettingsRepositoryImpl(db)
            .setFirstRun(SettingsRepositoryImpl.defaultUserId, true);
      } catch (_) {
        // Tidak fatal: tetap lanjut ke main scaffold.
      }
    }

    if (!mounted) {
      return;
    }
    await Navigator.of(context).pushReplacement(
      QFlowPageRoute<void>(
        builder: (_) =>
            MainScaffold(db: db, onSettingsChanged: widget.onSettingsChanged),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(28, 32, 28, 28),
          children: <Widget>[
            Center(
              child: Container(
                width: 86,
                height: 86,
                decoration: BoxDecoration(
                  color: scheme.primaryContainer,
                  borderRadius: BorderRadius.circular(26),
                ),
                child: Icon(
                  Icons.auto_stories,
                  size: 44,
                  color: scheme.primary,
                ),
              ),
            ),
            const SizedBox(height: 22),
            Center(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '✓ Lightweight · Offline-first',
                  style: TextStyle(
                    color: scheme.primary,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'Welcome to Q-Flow',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.4,
                height: 1.2,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Smart spaced repetition for Quran memorization. '
              'Build decks, review with lightweight heuristic scheduling, '
              'and practice murojaah with audio.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14.5,
                height: 1.5,
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 22),
            Container(
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                color: scheme.surfaceContainer,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Quick start',
                    style: Theme.of(context).textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    'Choose a language, view 3 tutorial slides, then start '
                    'from Home.',
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 1.45,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 28),
            FilledButton(
              onPressed: _openLanguageSelection,
              child: const Text('Get Started'),
            ),
            const SizedBox(height: 8),
            TextButton(onPressed: _skip, child: const Text('Skip')),
          ],
        ),
      ),
    );
  }
}
