import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/presentation/pages/study/study_screen.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite/sqflite.dart';

import '../widget/db_test_utils.dart';

/// E2E: tombol mode terlemah memulai kuis mode yang sama dan jawabannya tetap
/// tersimpan sebagai study_sessions vocabulary.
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

  VocabularyItem promptItem(WidgetTester tester) {
    // Dua pasangan korpus berbagi teks Arab yang sama; baca item aktif dari
    // opsi yang ditandai benar agar id tidak tertukar dengan duplikat.
    final Finder correct = find.byWidgetPredicate(
      (Widget widget) =>
          widget.runtimeType.toString() == '_QuizOptionButton' &&
          (widget as dynamic).isTarget == true,
    );
    expect(correct, findsWidgets);
    return (tester.widget(correct.first) as dynamic).item as VocabularyItem;
  }

  Future<void> next(WidgetTester tester) async {
    await revealAndTap(tester, find.byKey(const ValueKey<String>('quiz-next')));
    await wait(tester, 300);
  }

  testWidgets('weakest mode retry starts a new mode quiz and stores answers', (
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
      find.byKey(const ValueKey<String>('quiz-direction-meaning')),
    );
    await revealAndTap(
      tester,
      find.byKey(const ValueKey<String>('quiz-start')),
    );
    await wait(tester, 300);

    final VocabularyItem missed = promptItem(tester);
    final Finder optionFinder = find.byWidgetPredicate(
      (Widget widget) =>
          widget is OutlinedButton &&
          widget.key is ValueKey<String> &&
          (widget.key! as ValueKey<String>).value.startsWith('quiz-option-'),
    );
    final Key correctKey = ValueKey<String>('quiz-option-${missed.id}');
    final Key wrongKey = tester
        .widgetList<OutlinedButton>(optionFinder)
        .map((OutlinedButton button) => button.key!)
        .firstWhere((Key key) => key != correctKey);
    await revealAndTap(tester, find.byKey(wrongKey));
    await wait(tester, 450);
    await next(tester);

    for (int i = 2; i <= 8; i++) {
      final VocabularyItem item = promptItem(tester);
      await revealAndTap(
        tester,
        find.byKey(ValueKey<String>('quiz-option-${item.id}')),
      );
      await wait(tester, 450);
      await next(tester);
    }

    final Finder retry = find.byKey(
      const ValueKey<String>('vocab-retry-weak-mode'),
    );
    expect(retry, findsOneWidget);
    expect(find.text('Latih ulang mode Arti → Arab'), findsOneWidget);
    await revealAndTap(tester, retry);
    await wait(tester, 400);

    expect(find.textContaining('Soal 1 / 8'), findsOneWidget);
    expect(find.text('Uji ingatan kata'), findsOneWidget);

    final VocabularyItem retryItem = promptItem(tester);
    await revealAndTap(
      tester,
      find.byKey(ValueKey<String>('quiz-option-${retryItem.id}')),
    );
    await wait(tester, 450);

    final List<Map<String, Object?>> rows = await realAsync(
      tester,
      () => db.query(
        'study_sessions',
        columns: const <String>['kind', 'score', 'content_key'],
        where: 'kind = ?',
        whereArgs: <Object?>['vocabulary'],
      ),
    );
    expect(rows, hasLength(9));
    expect(
      rows.every((Map<String, Object?> row) => row['score'] != null),
      isTrue,
    );

    await realAsync(tester, db.close);
  });
}
