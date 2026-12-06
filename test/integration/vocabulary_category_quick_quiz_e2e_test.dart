import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/presentation/pages/study/study_screen.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite/sqflite.dart';

import '../widget/db_test_utils.dart';

/// E2E: kategori Vocabulary aktif memulai kuis cepat maksimal 8 soal dan
/// menyimpan jawaban sebagai study_sessions vocabulary.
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

  testWidgets('active category starts a quick quiz and saves an answer', (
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
    await waitFor(tester, find.text('Vocabulary'));
    await tester.tap(find.text('Vocabulary'));
    await waitFor(tester, find.text('Kosakata Bahasa Arab'));
    await wait(tester, 500);

    final Finder category = find.byKey(
      const ValueKey<String>('vocab-category-Ibadah'),
    );
    await tester.ensureVisible(category);
    await tester.tap(category);
    await wait(tester, 300);

    final Finder action = find.byKey(
      const ValueKey<String>('vocab-category-quick-start'),
    );
    await waitFor(tester, action);
    expect(find.text('Kuis cepat kategori Ibadah'), findsOneWidget);
    await revealAndTap(tester, action);
    await waitFor(tester, find.textContaining('Soal 1 / 8'));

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
    expect(target.category, 'Ibadah');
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
        orderBy: 'created_at_unix ASC, rowid ASC',
      ),
    );
    expect(rows, hasLength(1));
    expect(rows.single['content_key'], target.id);
    expect(rows.single['score'], 3);

    await realAsync(tester, db.close);
  });
}
