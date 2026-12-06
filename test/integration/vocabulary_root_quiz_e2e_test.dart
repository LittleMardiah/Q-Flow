import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/presentation/pages/study/study_screen.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite/sqflite.dart';

import '../widget/db_test_utils.dart';

/// E2E: jawaban mode akar kata harus benar-benar masuk study_sessions dengan
/// kind vocabulary dan kata target yang sama, bukan hanya tampil di UI.
void main() {
  Future<void> wait(WidgetTester tester, int milliseconds) async {
    await tester.runAsync(
      () => Future<void>.delayed(Duration(milliseconds: milliseconds)),
    );
    await tester.pump();
  }

  Future<void> revealAndTap(WidgetTester tester, Finder target) async {
    if (target.evaluate().isEmpty) {
      await tester.pumpAndSettle();
    }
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

  testWidgets('root quiz answer persists target vocabulary session', (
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
    await wait(tester, 400);

    expect(find.text('Tebak akar kata'), findsOneWidget);
    expect(find.textContaining('Soal 1 / 8'), findsOneWidget);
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

    await revealAndTap(tester, find.text(target.root));
    await wait(tester, 600);
    expect(find.text('Benar — akar ${target.root}'), findsOneWidget);

    final List<Map<String, Object?>> rows = await realAsync(
      tester,
      () => db.query(
        'study_sessions',
        columns: const <String>['kind', 'score', 'content_key', 'title'],
      ),
    );
    expect(rows, hasLength(1));
    expect(rows.single['kind'], 'vocabulary');
    expect(rows.single['score'], 3);
    expect(rows.single['content_key'], target.id);
    expect(rows.single['title'], target.word);

    await realAsync(tester, db.close);
  });
}
