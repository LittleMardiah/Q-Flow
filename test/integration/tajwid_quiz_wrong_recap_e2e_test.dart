import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/corpus/tajwid_catalog.dart';
import 'package:q_flow/data/repositories/quran_corpus_repository.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/domain/usecases/tajwid_quiz_builder.dart';
import 'package:q_flow/presentation/pages/study/study_screen.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite/sqflite.dart';

import '../widget/db_test_utils.dart';

/// E2E: rekap jawaban salah kuis Tajwid tampil dari hub Study, ulang cepat
/// memakai soal yang sama, dan hasil retry tetap masuk study_sessions tajwid.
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

  Future<void> next(WidgetTester tester) async {
    final Finder button = find.byKey(
      const ValueKey<String>('tajwid-quiz-next'),
    );
    await tester.scrollUntilVisible(
      button,
      240,
      scrollable: find.byType(Scrollable).first,
    );
    final DateTime deadline = DateTime.now().add(const Duration(seconds: 25));
    while (tester.widget<FilledButton>(button).onPressed == null &&
        DateTime.now().isBefore(deadline)) {
      await wait(tester, 100);
    }
    expect(tester.widget<FilledButton>(button).onPressed, isNotNull);
    await tester.pump();
    await tester.tap(button);
    await wait(tester, 300);
  }

  testWidgets('wrong-answer recap retries the exact questions from Study', (
    WidgetTester tester,
  ) async {
    final Database db = await openTestDbAsync(tester);
    final List<TajwidQuizQuestion> expected = TajwidQuizBuilder.build(
      items: TajwidCatalog.items,
      availableVerseIds: TajwidCatalog.items
          .map((TajwidItem item) => item.verseId)
          .toSet(),
    );
    final TajwidQuizQuestion first = expected.first;
    final String wrongLaw = first.options.firstWhere(
      (String law) => law != first.law,
    );
    final QuranVerse? firstVerse = await realAsync(tester, () async {
      final QuranCorpusRepository corpus = QuranCorpusRepository(db: db);
      await corpus.initialize();
      return corpus.verseById(first.verseId);
    });
    expect(firstVerse, isNotNull);

    await pumpRealAsync(
      tester,
      MaterialApp(
        theme: QFlowTheme.light,
        home: Scaffold(body: StudyScreen(db: db)),
      ),
      dwell: const Duration(milliseconds: 900),
    );
    await waitFor(tester, find.text('Tajwid'));
    await tester.tap(find.text('Tajwid'));
    await waitFor(tester, find.text('Pilih Juz'));

    final Finder start = find.byKey(
      const ValueKey<String>('tajwid-quiz-start'),
    );
    await tester.scrollUntilVisible(
      start,
      320,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(start);
    await waitFor(tester, find.textContaining('Soal 1 / 8'));

    for (int i = 0; i < expected.length; i++) {
      final TajwidQuizQuestion question = expected[i];
      final String choice = i == 0 ? wrongLaw : question.law;
      final Finder option = find.byKey(
        ValueKey<String>('tajwid-quiz-option-$choice'),
      );
      await tester.ensureVisible(option);
      await tester.pump();
      await tester.tap(option);
      await waitFor(
        tester,
        find.byKey(const ValueKey<String>('tajwid-quiz-feedback')),
      );
      await next(tester);
      if (i + 1 < expected.length) {
        await waitFor(tester, find.textContaining('Soal ${i + 2} /'));
      }
    }

    await waitFor(tester, find.text('7 dari 8 benar · 1 perlu diulang.'));
    expect(find.text('7 dari 8 benar · 1 perlu diulang.'), findsOneWidget);
    final Finder wrongTitle = find.byKey(
      const ValueKey<String>('tajwid-quiz-wrong-title'),
    );
    await tester.scrollUntilVisible(
      wrongTitle,
      220,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Soal yang perlu diulang (1)'), findsOneWidget);
    expect(find.text('Soal 1 · ${firstVerse!.reference}'), findsOneWidget);
    expect(
      find.text('Target: ${first.law} · Jawabanmu: $wrongLaw'),
      findsOneWidget,
    );
    expect(find.text('Cara baca: ${first.readingTip}'), findsOneWidget);

    final Finder retry = find.byKey(
      const ValueKey<String>('tajwid-quiz-retry-wrong'),
    );
    await tester.scrollUntilVisible(
      retry,
      220,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(retry);
    await waitFor(tester, find.textContaining('Soal 1 / 1'));
    expect(find.text(firstVerse.reference), findsOneWidget);

    final Finder correct = find.byKey(
      ValueKey<String>('tajwid-quiz-option-${first.law}'),
    );
    await tester.ensureVisible(correct);
    await tester.tap(correct);
    await wait(tester, 500);

    final List<Map<String, Object?>> rows = await realAsync(
      tester,
      () => db.query(
        'study_sessions',
        where: 'kind = ?',
        whereArgs: <Object?>['tajwid'],
      ),
    );
    expect(rows, hasLength(9));
    expect(
      rows.every((Map<String, Object?> row) => row['kind'] == 'tajwid'),
      isTrue,
    );

    await realAsync(tester, db.close);
  });
}
