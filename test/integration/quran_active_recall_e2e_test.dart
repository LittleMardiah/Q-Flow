import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/quran_corpus_repository.dart';
import 'package:q_flow/data/repositories/quran_memorization_store.dart';
import 'package:q_flow/data/repositories/study_repository_impl.dart';
import 'package:q_flow/domain/entities/settings_model.dart';
import 'package:q_flow/presentation/pages/study/quran_study_flow.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite/sqflite.dart';

import '../widget/db_test_utils.dart';

/// E2E: latihan hafalan aktif dijalankan dari flow Deck Quran dengan database
/// nyata, lalu evaluasinya tersimpan sebagai sesi Quran + status hafalan.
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

  testWidgets('active recall from Deck Quran persists Quran progress', (
    WidgetTester tester,
  ) async {
    final Database db = await openTestDbAsync(tester);
    final QuranCorpusRepository corpus = QuranCorpusRepository(db: db);
    final QuranMemorizationStore store = QuranMemorizationStore(db);
    await realAsync(tester, corpus.initialize);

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
            onBack: () {},
            onProgressChanged: () {},
          ),
        ),
      ),
      dwell: const Duration(milliseconds: 900),
    );
    await waitFor(tester, find.text('Latihan Hafalan Aktif'));

    final Finder partial = find.byKey(
      const ValueKey<String>('quran-recall-mode-partial'),
    );
    await tester.ensureVisible(partial);
    await wait(tester, 200);
    await tester.tap(partial);
    await wait(tester, 200);

    final Finder start = find.text('Mulai Sesi Hafalan');
    await tester.ensureVisible(start);
    await wait(tester, 200);
    await tester.tap(start);
    await waitFor(tester, find.text('Ayat 1 / 7'));

    final Finder hiddenWord = find.byKey(
      const ValueKey<String>('quran-recall-word-1'),
    );
    expect(hiddenWord, findsOneWidget);
    await tester.tap(hiddenWord);
    await wait(tester, 200);
    expect(hiddenWord, findsNothing);

    final Finder strongScore = find.text('Sangat Ingat');
    await tester.scrollUntilVisible(
      strongScore,
      260,
      scrollable: find.byType(Scrollable).first,
    );
    // Lencana konteks menambah tinggi kartu; pastikan tombol tidak tertinggal
    // di tepi bawah viewport sebelum diketuk.
    await tester.ensureVisible(strongScore);
    await wait(tester, 150);
    await tester.tap(strongScore);
    await waitFor(tester, find.text('Al-Fatihah : 2'));

    final List<Map<String, Object?>> rows = await realAsync(
      tester,
      () => db.query(
        'study_sessions',
        where: 'kind = ?',
        whereArgs: <Object?>['quran'],
      ),
    );
    expect(rows, hasLength(1));
    expect(rows.single['content_key'], '1:1');
    expect(rows.single['score'], 3);

    final Map<String, QuranMemoryStatus> marks = await realAsync(
      tester,
      () => store.statusesFor(<String>['1:1']),
    );
    expect(marks['1:1'], QuranMemoryStatus.memorized);

    await realAsync(tester, db.close);
  });
}
