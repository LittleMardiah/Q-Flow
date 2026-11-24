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

/// E2E: jawaban kuis Tajwid benar-benar masuk study_sessions sebagai kind
/// tajwid, muncul sebagai item lemah, dan dapat dibuka kembali dari hub Study.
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

  testWidgets('Tajwid quiz stores a weak answer and reopens from Study', (
    WidgetTester tester,
  ) async {
    final Database db = await openTestDbAsync(tester);
    final List<TajwidQuizQuestion> questions = TajwidQuizBuilder.build(
      items: TajwidCatalog.items,
      availableVerseIds: TajwidCatalog.items
          .map((TajwidItem item) => item.verseId)
          .toSet(),
    );
    final TajwidQuizQuestion first = questions.first;
    final String wrongLaw = first.options.firstWhere(
      (String law) => law != first.law,
    );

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

    final Finder startQuiz = find.byKey(
      const ValueKey<String>('tajwid-quiz-start'),
    );
    await tester.scrollUntilVisible(
      startQuiz,
      320,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(startQuiz);
    await tester.tap(startQuiz);
    await waitFor(tester, find.textContaining('Soal 1 / 8'));

    final Finder wrongOption = find.byKey(
      ValueKey<String>('tajwid-quiz-option-$wrongLaw'),
    );
    await tester.ensureVisible(wrongOption);
    await tester.tap(wrongOption);
    await waitFor(
      tester,
      find.byKey(const ValueKey<String>('tajwid-quiz-feedback')),
    );
    expect(find.text('Belum tepat — ${first.law}'), findsOneWidget);
    // Feedback tampil sebelum penulisan sesi selesai; beri waktu penyimpanan.
    await wait(tester, 400);

    final List<Map<String, Object?>> rows = await realAsync(
      tester,
      () => db.query(
        'study_sessions',
        where: 'kind = ?',
        whereArgs: <Object?>['tajwid'],
      ),
    );
    expect(rows, hasLength(1));
    expect(rows.single['content_key'], 'tajwid:${first.verseId}');
    expect(rows.single['score'], 1);

    // Layar kuis memakai ListView; setelah scroll ke opsi, header bisa keluar
    // dari viewport. Gulir kembali sebelum menekan tombol kembali.
    final Finder back = find.byTooltip('Kembali');
    await tester.scrollUntilVisible(
      back,
      -300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(back);
    await waitFor(tester, find.text('Pilih Juz'));
    await tester.tap(find.byTooltip('Kembali'));
    await waitFor(tester, find.text('Mau latihan apa sekarang?'));

    await wait(tester, 800);
    final Finder weakMarker = find.text('PERLU DIULANG');
    await tester.scrollUntilVisible(
      weakMarker,
      260,
      scrollable: find.byType(Scrollable).first,
    );
    final Finder weakCard = find.byKey(
      ValueKey<String>('study-weak-tajwid:${first.verseId}'),
    );
    await tester.scrollUntilVisible(
      weakCard,
      120,
      scrollable: find.byType(Scrollable).first,
    );
    expect(weakCard, findsOneWidget);

    await tester.tap(weakCard);
    await waitFor(tester, find.text('Pilih Juz'));
    final QuranVerse? verse = await realAsync(tester, () async {
      final QuranCorpusRepository corpus = QuranCorpusRepository(db: db);
      await corpus.initialize();
      return corpus.verseById(first.verseId);
    });
    expect(verse, isNotNull);
    expect(find.textContaining(verse!.reference), findsWidgets);

    await realAsync(tester, db.close);
  });
}
