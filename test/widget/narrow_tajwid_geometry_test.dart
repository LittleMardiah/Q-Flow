import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/study_repository_impl.dart';
import 'package:q_flow/domain/entities/settings_model.dart';
import 'package:q_flow/presentation/pages/review_screen.dart';
import 'package:q_flow/presentation/pages/settings_screen.dart';
import 'package:q_flow/presentation/pages/stats_screen.dart';
import 'package:q_flow/presentation/pages/study/quran_study_flow.dart';
import 'package:q_flow/presentation/pages/study/study_screen.dart';
import 'package:q_flow/presentation/pages/study/tajwid_study_flow.dart';
import 'package:q_flow/presentation/pages/study/vocabulary_study_flow.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'db_test_utils.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  void useNarrowSurface(WidgetTester tester) {
    tester.view.physicalSize = const Size(320, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  }

  void expectClean(WidgetTester tester, String label) {
    expect(tester.takeException(), isNull, reason: '$label overflow/exception');
  }

  void expectPrimaryTouchTargets(WidgetTester tester, String label) {
    final Finder buttons = find.byWidgetPredicate(
      (Widget widget) =>
          widget is FilledButton ||
          widget is OutlinedButton ||
          widget is IconButton,
    );
    for (final Element element in buttons.evaluate()) {
      final RenderBox? box = element.renderObject as RenderBox?;
      if (box == null || !box.hasSize) {
        continue;
      }
      expect(
        box.size.height,
        greaterThanOrEqualTo(44),
        reason: '$label ${element.widget.runtimeType} terlalu pendek',
      );
    }
  }

  Future<void> pumpFlow(
    WidgetTester tester,
    Widget flow, {
    ThemeData? theme,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: theme ?? QFlowTheme.light,
        home: Scaffold(body: flow),
      ),
    );
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 500)),
    );
    await tester.pump(const Duration(milliseconds: 400));
  }

  Future<void> scrollToBottom(WidgetTester tester) async {
    final Finder scrollable = find.byType(Scrollable).first;
    for (int i = 0; i < 8; i++) {
      await tester.drag(scrollable, const Offset(0, -400));
      await tester.pump(const Duration(milliseconds: 80));
    }
  }

  testWidgets('Study, Quran, Tajwid, Vocabulary bebas overflow di 320 px', (
    WidgetTester tester,
  ) async {
    useNarrowSurface(tester);

    await tester.pumpWidget(
      MaterialApp(theme: QFlowTheme.light, home: const StudyScreen()),
    );
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const ValueKey<String>('study-hub')), findsOneWidget);
    expectClean(tester, 'Study');
    expectPrimaryTouchTargets(tester, 'Study');

    await pumpFlow(
      tester,
      const QuranStudyFlow(
        db: null,
        settings: SettingsModel(),
        repository: null,
        studyDecks: <StudyDeckEntry>[],
        onBack: _noop,
        onProgressChanged: _noop,
      ),
    );
    expect(find.text('DECK QURAN'), findsWidgets);
    expectClean(tester, 'Quran');
    expectPrimaryTouchTargets(tester, 'Quran');
    await scrollToBottom(tester);
    expectClean(tester, 'Quran bawah');

    await pumpFlow(
      tester,
      const VocabularyStudyFlow(
        settings: SettingsModel(),
        repository: null,
        onBack: _noop,
        onProgressChanged: _noop,
      ),
    );
    expect(find.text('DECK VOCABULARY'), findsWidgets);
    expectClean(tester, 'Vocabulary');
    expectPrimaryTouchTargets(tester, 'Vocabulary');
    await scrollToBottom(tester);
    expectClean(tester, 'Vocabulary bawah');

    await pumpFlow(
      tester,
      const TajwidStudyFlow(db: null, settings: SettingsModel(), onBack: _noop),
    );
    expect(find.text('DECK TAJWID'), findsWidgets);
    expectClean(tester, 'Tajwid');
    expectPrimaryTouchTargets(tester, 'Tajwid');
    await scrollToBottom(tester);
    expectClean(tester, 'Tajwid bawah');

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await pumpFlow(
      tester,
      const TajwidStudyFlow(db: null, settings: SettingsModel(), onBack: _noop),
      theme: QFlowTheme.dark,
    );
    expect(find.byType(TajwidStudyFlow), findsOneWidget);
    expectClean(tester, 'Tajwid tema gelap');
    expectPrimaryTouchTargets(tester, 'Tajwid tema gelap');
  });

  testWidgets('Review, Stats, Settings bebas overflow di 320 px', (
    WidgetTester tester,
  ) async {
    useNarrowSurface(tester);
    final Database db = await openTestDbAsync(tester);
    final int overdue = DateTime.now().millisecondsSinceEpoch ~/ 1000 - 86400;
    await realAsync(tester, () async {
      await StudyRepositoryImpl(db).ensureSchema();
      await insertDeck(
        db,
        id: 'deck-narrow-geometry',
        name: 'Narrow Review',
        totalCards: 1,
      );
      await insertCard(
        db,
        id: 'narrow-geometry-1',
        deckId: 'deck-narrow-geometry',
        frontText: 'ٱلْفَجْرُ',
        backText: 'fajar',
        nextReviewUnix: overdue,
      );
    });

    await pumpRealAsync(
      tester,
      MaterialApp(
        theme: QFlowTheme.light,
        home: ReviewScreen(
          db: db,
          deckId: 'deck-narrow-geometry',
          deckName: 'Narrow Review',
        ),
      ),
      dwell: const Duration(milliseconds: 900),
    );
    expectClean(tester, 'Review');
    expect(find.text('Reveal Answer'), findsOneWidget);
    expectPrimaryTouchTargets(tester, 'Review');
    await tester.tap(find.text('Reveal Answer'));
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 400)),
    );
    await tester.pump();
    expectClean(tester, 'Review setelah reveal');
    expectPrimaryTouchTargets(tester, 'Review setelah reveal');

    await pumpRealAsync(
      tester,
      MaterialApp(
        theme: QFlowTheme.light,
        home: StatsScreen(db: db),
      ),
      dwell: const Duration(milliseconds: 900),
    );
    expectClean(tester, 'Stats');
    expectPrimaryTouchTargets(tester, 'Stats');
    await scrollToBottom(tester);
    expectClean(tester, 'Stats bawah');

    await tester.pumpWidget(const MaterialApp(home: SettingsScreen(db: null)));
    await tester.pump(const Duration(milliseconds: 400));
    expectClean(tester, 'Settings');
    expectPrimaryTouchTargets(tester, 'Settings');
    await scrollToBottom(tester);
    expectClean(tester, 'Settings bawah');

    await realAsync(tester, db.close);
  });
}

void _noop() {}
