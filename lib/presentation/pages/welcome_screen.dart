import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';

import '../../data/repositories/settings_repository_impl.dart';
import '../../domain/entities/settings_model.dart';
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
      MaterialPageRoute<void>(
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
      MaterialPageRoute<void>(
        builder: (_) => MainScaffold(
          db: db,
          onSettingsChanged: widget.onSettingsChanged,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              CircleAvatar(
                radius: 40,
                backgroundColor: scheme.primaryContainer,
                child: Icon(
                  Icons.auto_stories,
                  size: 44,
                  color: scheme.primary,
                ),
              ),
              const SizedBox(height: 28),
              const Text(
                'Welcome to Q-Flow',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              Text(
                'Smart spaced repetition for Quran memorization. '
                'Build decks, review with FSRS scheduling, and practice '
                'murojaah with audio.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15,
                  height: 1.5,
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 36),
              FilledButton(
                onPressed: _openLanguageSelection,
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                child: const Text('Get Started'),
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: _skip,
                child: const Text('Skip'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}