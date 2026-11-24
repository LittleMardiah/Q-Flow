import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/quran_corpus_repository.dart';
import 'package:q_flow/data/repositories/study_repository_impl.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/domain/entities/settings_model.dart';
import 'package:q_flow/presentation/pages/study/quran_study_flow.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite/sqflite.dart';

import '../widget/db_test_utils.dart';

/// E2E: ayat aktif dari korpus penuh menampilkan hukum yang terverifikasi dan
/// tombol Latih menyerahkan id ayat yang sama ke Deck Tajwid.
void main() {
  Future<void> wait(WidgetTester tester, int milliseconds) async {
    await tester.runAsync(
      () => Future<void>.delayed(Duration(milliseconds: milliseconds)),
    );
    await tester.pump();
  }

  Future<void> waitFor(WidgetTester tester, Finder finder) async {
    final DateTime deadline = DateTime.now().add(const Duration(seconds: 25));
    while (finder.evaluate().isEmpty && DateTime.now().isBefore(deadline)) {
      await wait(tester, 200);
    }
    expect(finder, findsWidgets);
  }

  testWidgets('full-corpus verse summary preserves text and hands off', (
    WidgetTester tester,
  ) async {
    final Database db = await openTestDbAsync(tester);
    final QuranCorpusRepository corpus = QuranCorpusRepository(db: db);
    await realAsync(tester, corpus.initialize);
    final QuranVerse? verse = await realAsync(
      tester,
      () => corpus.verseById('92:6'),
    );
    expect(verse, isNotNull);
    expect(
      verse!.tajwidSegments.map((TajwidSegment segment) => segment.text).join(),
      verse.arabic,
    );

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

    final Finder jump = find.byKey(
      const ValueKey<String>('quran-tajwid-jump-92:6'),
    );
    await tester.ensureVisible(jump);
    await settleAsync(tester);
    await tester.tap(jump);
    await settleAsync(tester);
    expect(openedVerse, '92:6');

    await realAsync(tester, db.close);
  });
}
