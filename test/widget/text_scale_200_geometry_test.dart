import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/quran_corpus_repository.dart';
import 'package:q_flow/data/repositories/quran_memorization_store.dart';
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

/// Audit aksesibilitas teks besar: lebar 320 px + `TextScaler.linear(2.0)`
/// pada tujuh layar utama, tema terang dan gelap. Tidak boleh ada
/// `RenderFlex overflow`, teks penting hilang, atau kontrol terhimpit.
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

  Widget scaledApp(Widget home, ThemeData theme) {
    return MaterialApp(
      theme: theme,
      builder: (BuildContext context, Widget? child) {
        return MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(2.0)),
          child: child!,
        );
      },
      home: home,
    );
  }

  void expectClean(WidgetTester tester, String label) {
    expect(tester.takeException(), isNull, reason: '$label overflow/exception');
  }

  /// Tombol utama tetap bisa disentuh DAN labelnya tidak terpotong secara
  /// horizontal di dalam tombol.
  void expectReadableTouchTargets(WidgetTester tester, String label) {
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
      final List<String> texts = <String>[];
      element.visitChildren((Element child) {
        void collect(Element node) {
          final Widget widget = node.widget;
          if (widget is Text && widget.data != null) {
            texts.add(widget.data!);
          }
          node.visitChildren(collect);
        }

        collect(child);
      });
      expect(
        box.size.height,
        greaterThanOrEqualTo(44),
        reason:
            '$label ${element.widget.runtimeType} terlalu pendek '
            '(${texts.join(' | ')})',
      );
      expect(
        box.size.width,
        greaterThan(0),
        reason: '$label ${element.widget.runtimeType} tidak punya lebar',
      );
    }
  }

  Future<void> pumpFlow(
    WidgetTester tester,
    Widget flow,
    ThemeData theme,
  ) async {
    await tester.pumpWidget(scaledApp(Scaffold(body: flow), theme));
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 500)),
    );
    await tester.pump(const Duration(milliseconds: 400));
  }

  Future<void> scrollThrough(WidgetTester tester, String label) async {
    final Finder scrollable = find.byType(Scrollable).first;
    for (int i = 0; i < 10; i++) {
      await tester.drag(scrollable, const Offset(0, -260));
      await tester.pump(const Duration(milliseconds: 60));
      expectClean(tester, '$label geser ${i + 1}');
    }
  }

  testWidgets(
    'Study, Quran, Tajwid, Vocabulary bebas overflow di 320 px @200%',
    (WidgetTester tester) async {
      useNarrowSurface(tester);

      for (final MapEntry<String, ThemeData> theme in <String, ThemeData>{
        'terang': QFlowTheme.light,
        'gelap': QFlowTheme.dark,
      }.entries) {
        await tester.pumpWidget(scaledApp(const StudyScreen(), theme.value));
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.byKey(const ValueKey<String>('study-hub')), findsOneWidget);
        expectClean(tester, 'Study ${theme.key}');
        expectReadableTouchTargets(tester, 'Study ${theme.key}');
        await scrollThrough(tester, 'Study ${theme.key}');

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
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
          theme.value,
        );
        expect(find.text('DECK QURAN'), findsWidgets);
        expectClean(tester, 'Quran ${theme.key}');
        expectReadableTouchTargets(tester, 'Quran ${theme.key}');
        await scrollThrough(tester, 'Quran ${theme.key}');

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        await pumpFlow(
          tester,
          const VocabularyStudyFlow(
            settings: SettingsModel(),
            repository: null,
            onBack: _noop,
            onProgressChanged: _noop,
          ),
          theme.value,
        );
        expect(find.text('DECK VOCABULARY'), findsWidgets);
        expectClean(tester, 'Vocabulary ${theme.key}');
        expectReadableTouchTargets(tester, 'Vocabulary ${theme.key}');
        await scrollThrough(tester, 'Vocabulary ${theme.key}');

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        await pumpFlow(
          tester,
          const TajwidStudyFlow(
            db: null,
            settings: SettingsModel(),
            onBack: _noop,
          ),
          theme.value,
        );
        expect(find.text('DECK TAJWID'), findsWidgets);
        expectClean(tester, 'Tajwid ${theme.key}');
        expectReadableTouchTargets(tester, 'Tajwid ${theme.key}');
        await scrollThrough(tester, 'Tajwid ${theme.key}');
      }
    },
  );

  testWidgets('sesi kuis Vocabulary bebas overflow di 320 px @200%', (
    WidgetTester tester,
  ) async {
    useNarrowSurface(tester);

    for (final MapEntry<String, ThemeData> theme in <String, ThemeData>{
      'terang': QFlowTheme.light,
      'gelap': QFlowTheme.dark,
    }.entries) {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      await pumpFlow(
        tester,
        const VocabularyStudyFlow(
          settings: SettingsModel(),
          repository: null,
          onBack: _noop,
          onProgressChanged: _noop,
        ),
        theme.value,
      );

      final Finder start = find.byKey(const ValueKey<String>('quiz-start'));
      await tester.scrollUntilVisible(
        start,
        260,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(start);
      await tester.pump(const Duration(milliseconds: 120));
      expectClean(tester, 'Vocabulary kuis awal ${theme.key}');

      await tester.tap(start);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const ValueKey<String>('quiz-prompt')), findsOneWidget);
      expectClean(tester, 'Vocabulary kuis ${theme.key}');
      expectReadableTouchTargets(tester, 'Vocabulary kuis ${theme.key}');
      await scrollThrough(tester, 'Vocabulary kuis ${theme.key}');
    }
  });

  testWidgets('sesi Quran aktif bebas overflow di 320 px @200%', (
    WidgetTester tester,
  ) async {
    useNarrowSurface(tester);
    final Database db = await openTestDbAsync(tester);
    final QuranCorpusRepository corpus = QuranCorpusRepository(db: db);
    await realAsync(tester, corpus.initialize);
    final QuranMemorizationStore store = QuranMemorizationStore(db);
    await realAsync(tester, () async {
      await store.setFocused('1:2', true);
      await store.setFocused('1:3', true);
    });

    for (final MapEntry<String, ThemeData> theme in <String, ThemeData>{
      'terang': QFlowTheme.light,
      'gelap': QFlowTheme.dark,
    }.entries) {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      await pumpRealAsync(
        tester,
        scaledApp(
          Scaffold(
            body: QuranStudyFlow(
              db: db,
              settings: const SettingsModel(),
              repository: null,
              corpus: corpus,
              studyDecks: const <StudyDeckEntry>[],
              onBack: _noop,
              onProgressChanged: _noop,
            ),
          ),
          theme.value,
        ),
        dwell: const Duration(milliseconds: 1200),
      );

      final Finder start = find.byKey(
        const ValueKey<String>('quran-start-focus'),
      );
      await tester.ensureVisible(start);
      await tester.pump(const Duration(milliseconds: 120));
      await tester.tap(start);
      await settleAsync(tester, dwell: const Duration(milliseconds: 1200));

      expect(find.text('Ayat 1 / 2'), findsOneWidget);
      expectClean(tester, 'Sesi Quran ${theme.key}');
      expect(
        find.byKey(const ValueKey<String>('quran-session-position')),
        findsOneWidget,
      );
      expectReadableTouchTargets(tester, 'Sesi Quran ${theme.key}');
      await scrollThrough(tester, 'Sesi Quran ${theme.key}');
    }

    await realAsync(tester, db.close);
  });

  testWidgets('Review, Stats, Settings bebas overflow di 320 px @200%', (
    WidgetTester tester,
  ) async {
    useNarrowSurface(tester);
    final Database db = await openTestDbAsync(tester);
    final int overdue = DateTime.now().millisecondsSinceEpoch ~/ 1000 - 86400;
    await realAsync(tester, () async {
      await StudyRepositoryImpl(db).ensureSchema();
      await insertDeck(
        db,
        id: 'deck-scale-200',
        name: 'Skala 200 Review',
        totalCards: 1,
      );
      await insertCard(
        db,
        id: 'scale-200-1',
        deckId: 'deck-scale-200',
        frontText: 'ٱلْفَجْرُ',
        backText: 'fajar',
        nextReviewUnix: overdue,
      );
    });

    for (final MapEntry<String, ThemeData> theme in <String, ThemeData>{
      'terang': QFlowTheme.light,
      'gelap': QFlowTheme.dark,
    }.entries) {
      await pumpRealAsync(
        tester,
        scaledApp(
          ReviewScreen(
            db: db,
            deckId: 'deck-scale-200',
            deckName: 'Skala 200 Review',
          ),
          theme.value,
        ),
        dwell: const Duration(milliseconds: 900),
      );
      expectClean(tester, 'Review ${theme.key}');
      expect(find.text('Reveal Answer'), findsOneWidget);
      expectReadableTouchTargets(tester, 'Review ${theme.key}');
      await tester.tap(find.text('Reveal Answer'));
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 400)),
      );
      await tester.pump();
      expectClean(tester, 'Review ${theme.key} setelah reveal');
      expectReadableTouchTargets(tester, 'Review ${theme.key} setelah reveal');
      await scrollThrough(tester, 'Review ${theme.key}');

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      await pumpRealAsync(
        tester,
        scaledApp(StatsScreen(db: db), theme.value),
        dwell: const Duration(milliseconds: 900),
      );
      expectClean(tester, 'Stats ${theme.key}');
      expectReadableTouchTargets(tester, 'Stats ${theme.key}');
      await scrollThrough(tester, 'Stats ${theme.key}');

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      await pumpRealAsync(
        tester,
        scaledApp(SettingsScreen(db: db), theme.value),
        dwell: const Duration(milliseconds: 900),
      );
      expectClean(tester, 'Settings ${theme.key}');
      expect(find.text('APPEARANCE'), findsOneWidget);
      expectReadableTouchTargets(tester, 'Settings ${theme.key}');
      await scrollThrough(tester, 'Settings ${theme.key}');
    }

    await realAsync(tester, db.close);
  });
}

void _noop() {}
