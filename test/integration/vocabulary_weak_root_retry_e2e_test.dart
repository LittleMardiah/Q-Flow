import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/presentation/pages/study/study_screen.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite/sqflite.dart';

import '../widget/db_test_utils.dart';

/// E2E: akar terlemah pada hasil kuis dapat memulai kuis fokus baru dan setiap
/// jawabannya tetap tersimpan sebagai study_sessions vocabulary.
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

  Future<void> next(WidgetTester tester) async {
    await revealAndTap(tester, find.byKey(const ValueKey<String>('quiz-next')));
    await wait(tester, 300);
  }

  Finder wrongOption() {
    return find.byWidgetPredicate((Widget widget) {
      if (widget.runtimeType.toString() != '_QuizOptionButton') {
        return false;
      }
      return (widget as dynamic).isTarget == false;
    }).first;
  }

  testWidgets('weakest root retry starts a focused quiz and stores answers', (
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
      await revealAndTap(tester, wrongOption());
      await wait(tester, 450);
      expect(find.textContaining('Belum tepat — akar: '), findsOneWidget);
      await next(tester);
    }

    expect(find.text('Hasil latihan'), findsOneWidget);
    final Finder retry = find.byKey(
      const ValueKey<String>('vocab-retry-weak-root'),
    );
    await tester.scrollUntilVisible(
      retry,
      220,
      scrollable: find.byType(Scrollable).first,
    );
    expect(retry, findsOneWidget);
    final String label = tester
        .widget<Text>(
          find.descendant(
            of: retry,
            matching: find.textContaining('Latih ulang akar '),
          ),
        )
        .data!;
    const String prefix = 'Latih ulang akar ';
    final String root = label.substring(prefix.length);
    expect(root, isNotEmpty);

    await revealAndTap(tester, retry);
    await wait(tester, 300);
    final Text progress = tester.widget<Text>(find.textContaining('Soal 1 / '));
    final int total = int.parse(
      RegExp(r'Soal 1 / (\d+)').firstMatch(progress.data!)!.group(1)!,
    );
    expect(total, greaterThan(0));
    expect(total, lessThanOrEqualTo(8));

    await revealAndTap(tester, wrongOption());
    await wait(tester, 450);
    final String feedback = tester
        .widget<Text>(find.textContaining('Belum tepat — akar: '))
        .data!;
    const String feedbackPrefix = 'Belum tepat — akar: ';
    expect(
      VocabularyItem.normalizeRoot(feedback.substring(feedbackPrefix.length)),
      root,
      reason: 'kuis ulang harus fokus pada akar terlemah yang sama',
    );

    final List<Map<String, Object?>> rows = await realAsync(
      tester,
      () => db.query(
        'study_sessions',
        where: 'kind = ?',
        whereArgs: <Object?>['vocabulary'],
      ),
    );
    expect(rows, hasLength(9));
    expect(
      rows.every((Map<String, Object?> row) => row['kind'] == 'vocabulary'),
      isTrue,
    );

    await realAsync(tester, db.close);
  });
}
