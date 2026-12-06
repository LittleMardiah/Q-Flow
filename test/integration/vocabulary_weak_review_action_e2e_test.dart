import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/corpus/qflow_corpus.dart';
import 'package:q_flow/data/repositories/study_repository_impl.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/presentation/pages/study/study_screen.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite/sqflite.dart';

import '../widget/db_test_utils.dart';

/// E2E: aksi kata lemah dari hub Study memulai kuis maksimal 8 soal dengan
/// mode aktif dan menyimpan jawaban sebagai study_sessions vocabulary.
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

  Future<void> revealAndTap(WidgetTester tester, Finder target) async {
    if (target.evaluate().isEmpty) {
      final DateTime scrollableDeadline = DateTime.now().add(
        const Duration(seconds: 15),
      );
      while (find.byType(Scrollable).evaluate().isEmpty &&
          DateTime.now().isBefore(scrollableDeadline)) {
        await wait(tester, 100);
      }
      expect(find.byType(Scrollable), findsWidgets);
      await tester.scrollUntilVisible(
        target,
        240,
        scrollable: find.byType(Scrollable).last,
      );
    }
    await tester.ensureVisible(target);
    await tester.pump();
    await tester.tap(target);
    await wait(tester, 300);
  }

  testWidgets('all-time weak words start a capped quiz and save an answer', (
    WidgetTester tester,
  ) async {
    final Database db = await openTestDbAsync(tester);
    final StudyRepositoryImpl repo = StudyRepositoryImpl(db);
    final List<VocabularyItem> weak = QFlowCorpus.vocabulary
        .take(10)
        .toList(growable: false);
    await realAsync(tester, () async {
      await repo.ensureSchema();
      for (final VocabularyItem item in weak) {
        await repo.recordSession(
          kind: 'vocabulary',
          contentKey: item.id,
          title: item.word,
          score: 1,
        );
      }
    });

    await pumpRealAsync(
      tester,
      MaterialApp(
        theme: QFlowTheme.light,
        home: Scaffold(body: StudyScreen(db: db)),
      ),
      dwell: const Duration(milliseconds: 1000),
    );
    await wait(tester, 500);
    await tester.tap(find.text('Vocabulary'));
    await waitFor(tester, find.text('Murojaah kata lemah'));
    await wait(tester, 700);

    final Finder action = find.byKey(const ValueKey<String>('quiz-start-weak'));
    await revealAndTap(tester, action);
    await waitFor(tester, find.textContaining('Soal 1 / 8'));
    expect(find.text('Latih 8 kata lemah'), findsNothing);

    // Dua pasangan korpus berbagi teks Arab yang sama; baca item aktif dari
    // opsi yang ditandai benar agar id tidak tertukar dengan duplikat.
    final Finder correctOption = find.byWidgetPredicate(
      (Widget widget) =>
          widget.runtimeType.toString() == '_QuizOptionButton' &&
          (widget as dynamic).isTarget == true,
    );
    expect(correctOption, findsWidgets);
    final VocabularyItem target =
        (tester.widget(correctOption.first) as dynamic).item as VocabularyItem;
    await revealAndTap(
      tester,
      find.byKey(ValueKey<String>('quiz-option-${target.id}')),
    );
    await wait(tester, 500);

    final List<Map<String, Object?>> rows = await realAsync(
      tester,
      () => db.query(
        'study_sessions',
        where: 'kind = ?',
        whereArgs: <Object?>['vocabulary'],
      ),
    );
    expect(rows, hasLength(11));
    expect(
      rows.last['content_key'],
      target.id,
      reason: 'jawaban kuis tersimpan dengan kind vocabulary',
    );

    await realAsync(tester, db.close);
  });
}
