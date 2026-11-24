import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/quran_corpus_repository.dart';
import 'package:q_flow/data/repositories/study_repository_impl.dart';
import 'package:q_flow/domain/entities/settings_model.dart';
import 'package:q_flow/presentation/pages/study/quran_study_flow.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'db_test_utils.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Database db;
  late QuranCorpusRepository corpus;

  setUp(() async {
    db = await openTestDatabase();
    corpus = QuranCorpusRepository(db: db);
    await corpus.initialize();
  });

  tearDown(() async {
    await db.close();
  });

  Future<void> wait(WidgetTester tester, int milliseconds) async {
    await tester.runAsync(
      () => Future<void>.delayed(Duration(milliseconds: milliseconds)),
    );
    await tester.pump();
  }

  Future<void> waitFor(WidgetTester tester, Finder finder) async {
    final DateTime deadline = DateTime.now().add(const Duration(seconds: 20));
    while (finder.evaluate().isEmpty && DateTime.now().isBefore(deadline)) {
      await wait(tester, 200);
    }
    expect(finder, findsWidgets);
  }

  testWidgets('summary follows Arabic visibility and jumps to Tajwid', (
    WidgetTester tester,
  ) async {
    String? openedVerse;
    await pumpRealAsync(
      tester,
      MaterialApp(
        theme: QFlowTheme.light,
        home: Scaffold(
          body: QuranStudyFlow(
            db: db,
            settings: const SettingsModel(),
            repository: StudyRepositoryImpl(db),
            corpus: corpus,
            studyDecks: const <StudyDeckEntry>[],
            initialVerseId: '92:6',
            onBack: () {},
            onProgressChanged: () {},
            onOpenTajwid: (String verseId) => openedVerse = verseId,
          ),
        ),
      ),
      dwell: const Duration(milliseconds: 1600),
    );

    final Finder summary = find.byKey(
      const ValueKey<String>('quran-tajwid-summary-92:6'),
    );
    await waitFor(tester, summary);
    expect(
      find.byKey(const ValueKey<String>('quran-tajwid-law-Mad Thabi’i')),
      findsOneWidget,
    );

    final Finder memorization = find.textContaining('Mode Hafalan');
    await tester.ensureVisible(memorization);
    await settleAsync(tester);
    await tester.tap(memorization);
    await settleAsync(tester);
    expect(summary, findsNothing);

    final Finder hidden = find.byKey(
      const ValueKey<String>('quran-hidden-92:6'),
    );
    await tester.ensureVisible(hidden);
    await settleAsync(tester);
    await tester.tap(hidden);
    await settleAsync(tester);
    expect(summary, findsOneWidget);

    final Finder jump = find.byKey(
      const ValueKey<String>('quran-tajwid-jump-92:6'),
    );
    await tester.ensureVisible(jump);
    await settleAsync(tester);
    await tester.tap(jump);
    await settleAsync(tester);
    expect(openedVerse, '92:6');
  });
}
