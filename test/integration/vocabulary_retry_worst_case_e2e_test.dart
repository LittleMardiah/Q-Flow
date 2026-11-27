import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/presentation/pages/study/study_screen.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite/sqflite.dart';

import '../widget/db_test_utils.dart';

/// E2E: retry kuis Vocabulary yang diketuk berulang kali tidak menulis sesi
/// tambahan, tidak menyisakan state nyangkut, dan tetap dapat dijawab normal.
void main() {
  Future<void> wait(WidgetTester tester, int milliseconds) async {
    await tester.runAsync(
      () => Future<void>.delayed(Duration(milliseconds: milliseconds)),
    );
    await tester.pump();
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
        scrollable: find.byType(Scrollable).first,
      );
    }
    await tester.ensureVisible(target);
    await tester.pump();
    await tester.tap(target);
    await tester.pump();
  }

  Finder option({required bool correct}) {
    return find
        .byWidgetPredicate(
          (Widget widget) =>
              widget.runtimeType.toString() == '_QuizOptionButton' &&
              (widget as dynamic).isTarget == correct,
        )
        .first;
  }

  VocabularyItem currentTarget(WidgetTester tester) {
    final dynamic correct = tester.widget(option(correct: true));
    return correct.item as VocabularyItem;
  }

  Future<int> vocabularyRows(WidgetTester tester, Database db) async {
    final List<Map<String, Object?>> rows = await realAsync(
      tester,
      () => db.query(
        'study_sessions',
        where: 'kind = ?',
        whereArgs: <Object?>['vocabulary'],
      ),
    );
    return rows.length;
  }

  testWidgets('double-tap retry keeps one session and writes no extra rows', (
    WidgetTester tester,
  ) async {
    final Database db = await openTestDbAsync(tester);
    await pumpRealAsync(
      tester,
      MaterialApp(
        theme: QFlowTheme.light,
        home: Scaffold(body: StudyScreen(db: db)),
      ),
      dwell: const Duration(milliseconds: 900),
    );
    await wait(tester, 500);
    await tester.tap(find.text('Vocabulary'));
    await wait(tester, 500);

    await revealAndTap(
      tester,
      find.byKey(const ValueKey<String>('quiz-mode-root')),
    );
    await revealAndTap(
      tester,
      find.byKey(const ValueKey<String>('quiz-start')),
    );
    await wait(tester, 300);

    for (int i = 1; i <= 8; i++) {
      await revealAndTap(tester, option(correct: false));
      await wait(tester, 400);
      await revealAndTap(
        tester,
        find.byKey(const ValueKey<String>('quiz-next')),
      );
      await wait(tester, 300);
    }

    expect(find.text('Hasil latihan'), findsOneWidget);
    expect(await vocabularyRows(tester, db), 8);

    final Finder retry = find.byKey(
      const ValueKey<String>('quiz-retry-missed'),
    );
    await tester.scrollUntilVisible(
      retry,
      240,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(retry);
    await tester.pump();

    // Dua ketukan sebelum frame berikutnya. Ketukan kedua harus no-op karena
    // sesi retry yang baru dibentuk belum memiliki jawaban salah.
    await tester.tap(retry);
    await tester.tap(retry);
    await tester.pumpAndSettle();

    expect(find.text('Hasil latihan'), findsNothing);
    expect(find.textContaining('Soal 1 / 8'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('quiz-prompt')), findsOneWidget);
    expect(
      await vocabularyRows(tester, db),
      8,
      reason: 'retry tidak boleh menulis sesi sebelum soal dijawab',
    );

    final VocabularyItem retryTarget = currentTarget(tester);
    await revealAndTap(tester, option(correct: true));
    await wait(tester, 450);
    expect(
      await vocabularyRows(tester, db),
      9,
      reason: 'satu jawaban retry harus menulis tepat satu baris',
    );

    final List<Map<String, Object?>> rows = await realAsync(
      tester,
      () => db.query(
        'study_sessions',
        where: 'kind = ? AND content_key = ?',
        whereArgs: <Object?>['vocabulary', retryTarget.id],
      ),
    );
    expect(
      rows,
      hasLength(2),
      reason:
          'jawaban asal dan satu jawaban retry tersimpan sekali masing-masing',
    );

    await realAsync(tester, db.close);
  });
}
