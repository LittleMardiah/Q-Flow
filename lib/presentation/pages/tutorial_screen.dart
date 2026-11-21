import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';

import '../../data/datasources/local/database_init.dart';
import '../../data/repositories/settings_repository_impl.dart';
import '../../domain/entities/settings_model.dart';
import '../navigation/qflow_route.dart';
import '../widgets/main_scaffold.dart';

/// F015: Tutorial 3 slide (first run).
///
/// PageView berisi: (1) Organize Your Study, (2) Smart Review Scheduling,
/// (3) Audio Murojaah. "Skip" di atas dan tombol bawah selalu tersedia.
/// Setelah slide terakhir tombol menjadi "Get Started" yang menyelesaikan
/// onboarding (sample deck dipastikan ada + first_run_completed = 1).
class TutorialScreen extends StatefulWidget {
  final Database? db;
  final ValueChanged<SettingsModel>? onSettingsChanged;

  const TutorialScreen({super.key, this.db, this.onSettingsChanged});

  @override
  State<TutorialScreen> createState() => _TutorialScreenState();
}

class _TutorialScreenState extends State<TutorialScreen> {
  static const List<_Slide> _slides = <_Slide>[
    _Slide(
      icon: Icons.school_outlined,
      color: Color(0xFF2E7D32),
      title: 'Organize Your Study',
      body:
          'Create decks for anything you want to memorize — Quran, '
          'vocabulary, and more. Each deck groups cards by topic.',
      feature: 'Deck creation',
    ),
    _Slide(
      icon: Icons.psychology_outlined,
      color: Color(0xFF1565C0),
      title: 'Smart Review Scheduling',
      body:
          'Q-Flow schedules reviews adaptively so each session stays '
          'light. Scheduling is currently heuristic (TD-QF-023), not a '
          'full FSRS-4.5 implementation.',
      feature: 'Adaptive scheduling · heuristic',
    ),
    _Slide(
      icon: Icons.graphic_eq,
      color: Color(0xFFE65100),
      title: 'Audio Murojaah',
      body:
          'Listen to Qari recitations and record your own voice. '
          'Q-Flow syncs your audio with the text automatically.',
      feature: 'Playback + recording',
    ),
  ];

  final PageController _pageController = PageController();
  int _currentPage = 0;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _finishOnboarding() async {
    final Database? db = widget.db;
    if (db != null) {
      try {
        await DatabaseInit.createSampleDeck(db);
      } catch (_) {
        // Tidak fatal: deck sample sudah dibuat di initDatabase() juga.
      }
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

  void _goToNextPage() {
    final int next = _currentPage + 1;
    if (next >= _slides.length) {
      _finishOnboarding();
      return;
    }
    _pageController.animateToPage(
      next,
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOutCubic,
    );
  }

  bool get _isLastPage => _currentPage == _slides.length - 1;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: <Widget>[
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: _finishOnboarding,
                child: const Text('Skip'),
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                itemCount: _slides.length,
                onPageChanged: (int index) {
                  if (mounted) {
                    setState(() => _currentPage = index);
                  }
                },
                itemBuilder: (BuildContext context, int index) {
                  return _SlideView(slide: _slides[index]);
                },
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                for (int i = 0; i < _slides.length; i++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    width: i == _currentPage ? 22 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: i == _currentPage
                          ? scheme.primary
                          : scheme.outlineVariant,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _goToNextPage,
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                  child: Text(_isLastPage ? 'Get Started' : 'Next'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Slide {
  final IconData icon;
  final Color color;
  final String title;
  final String body;
  final String feature;

  const _Slide({
    required this.icon,
    required this.color,
    required this.title,
    required this.body,
    required this.feature,
  });
}

class _SlideView extends StatelessWidget {
  final _Slide slide;

  const _SlideView({required this.slide});

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 28),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Container(
            width: 120,
            height: 120,
            decoration: BoxDecoration(
              color: slide.color.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(slide.icon, size: 60, color: slide.color),
          ),
          const SizedBox(height: 28),
          Text(
            slide.title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          Text(
            slide.body,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              height: 1.5,
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(Icons.check_circle, size: 16, color: slide.color),
                const SizedBox(width: 8),
                Text(
                  slide.feature,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
