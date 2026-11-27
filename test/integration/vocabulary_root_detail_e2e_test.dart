import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/presentation/pages/study/study_screen.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite/sqflite.dart';

import '../widget/db_test_utils.dart';

/// E2E: rekap akar dari sesi nyata menampilkan soal, salah, dan akurasi.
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

  Finder wrongOption() {
    return find.byWidgetPredicate((Widget widget) {
      if (widget.runtimeType.toString() != '_QuizOptionButton') {
        return false;
      }
      return (widget as dynamic).isTarget == false;
    }).first;
  }

  testWidgets('root recap shows accuracy and wrong count from real answers', (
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

    final Map<String, int> totalByRoot = <String, int>{};
    for (int i = 1; i <= 8; i++) {
      await revealAndTap(tester, wrongOption());
      final String feedback = tester
          .widget<Text>(find.textContaining('Belum tepat — akar: '))
          .data!;
      const String prefix = 'Belum tepat — akar: ';
      final String root = VocabularyItem.normalizeRoot(
        feedback.substring(prefix.length),
      );
      totalByRoot.update(root, (int value) => value + 1, ifAbsent: () => 1);
      await wait(tester, 450);
      await revealAndTap(
        tester,
        find.byKey(const ValueKey<String>('quiz-next')),
      );
      await wait(tester, 300);
    }

    final Finder recap = find.byKey(
      const ValueKey<String>('vocab-root-recap-card'),
    );
    await tester.scrollUntilVisible(
      recap,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(recap, findsOneWidget);
    expect(
      find.text('${totalByRoot.length} akar · 8 soal · 8 salah'),
      findsOneWidget,
    );
    for (final MapEntry<String, int> entry in totalByRoot.entries) {
      final Finder detail = find.byKey(
        ValueKey<String>('vocab-root-recap-detail-${entry.key}'),
      );
      expect(
        detail,
        findsOneWidget,
        reason: 'detail akar ${entry.key} harus tampil',
      );
      expect(
        tester.widget<Text>(detail).data,
        '${entry.value} soal · ${entry.value} salah · 0% akurasi',
        reason: 'rekap ${entry.key} harus memuat soal, salah, dan akurasi',
      );
    }
    expect(
      find.text(
        'Urutan mengikuti kemunculan soal · akar terlemah: salah terbanyak, '
        'lalu rasio terendah.',
      ),
      findsOneWidget,
    );

    await realAsync(tester, db.close);
  });
}
