import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/quran_corpus_repository.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/presentation/pages/study/study_screen.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite/sqflite.dart';

import '../widget/db_test_utils.dart';

class _CountingCorpusRepository extends QuranCorpusRepository {
  _CountingCorpusRepository({required super.db});

  int verseBatchCalls = 0;

  @override
  Future<List<QuranVerse>> versesByIds(Iterable<String> ids) {
    verseBatchCalls++;
    return super.versesByIds(ids);
  }
}

void main() {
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

  testWidgets('Tajwid data is not reloaded when the deck is reopened', (
    WidgetTester tester,
  ) async {
    final Database db = await openTestDbAsync(tester);
    final _CountingCorpusRepository corpus = _CountingCorpusRepository(db: db);
    await realAsync(tester, corpus.initialize);

    await pumpRealAsync(
      tester,
      MaterialApp(
        theme: QFlowTheme.light,
        home: Scaffold(
          body: StudyScreen(db: db, corpus: corpus),
        ),
      ),
      dwell: const Duration(milliseconds: 700),
    );
    await waitFor(tester, find.text('Tajwid'));

    await tester.tap(find.text('Tajwid'));
    await waitFor(tester, find.text('Pilih Juz'));
    expect(corpus.verseBatchCalls, 1);

    await tester.tap(find.byTooltip('Kembali'));
    await waitFor(tester, find.text('Mau latihan apa sekarang?'));

    await tester.tap(find.text('Tajwid'));
    await waitFor(tester, find.text('Pilih Juz'));
    expect(corpus.verseBatchCalls, 1);

    await realAsync(tester, db.close);
  });
}
