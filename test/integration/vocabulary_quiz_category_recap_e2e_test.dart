import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/presentation/pages/study/study_screen.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite/sqflite.dart';

import '../widget/db_test_utils.dart';

/// E2E: setelah sesi Vocabulary selesai, layar hasil menampilkan rekap
/// benar/total per kategori yang diturunkan dari jawaban sesi nyata.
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

  Future<void> answer(WidgetTester tester, VocabularyItem item) async {
    await revealAndTap(
      tester,
      find.byKey(ValueKey<String>('quiz-option-${item.id}')),
    );
    await wait(tester, 450);
  }

  Future<void> next(WidgetTester tester) async {
    final Finder prompt = find.byKey(const ValueKey<String>('quiz-prompt'));
    final Finder recap = find.byKey(const ValueKey<String>('vocab-recap-card'));
    final String? before = prompt.evaluate().isEmpty
        ? null
        : tester.widget<Text>(prompt).data;
    await revealAndTap(tester, find.byKey(const ValueKey<String>('quiz-next')));
    // Tombol `Berikutnya` sesaat masih nonaktif sampai jawaban tercatat pada
    // mesin lambat: pastikan soal benar-benar berganti (atau rekap muncul)
    // sebelum lanjut, tanpa mengubah asersi hasil kuis.
    final DateTime deadline = DateTime.now().add(const Duration(seconds: 10));
    while (DateTime.now().isBefore(deadline)) {
      await wait(tester, 150);
      if (recap.evaluate().isNotEmpty) {
        return;
      }
      if (prompt.evaluate().isNotEmpty &&
          tester.widget<Text>(prompt).data != before) {
        return;
      }
      await revealAndTap(
        tester,
        find.byKey(const ValueKey<String>('quiz-next')),
      );
    }
  }

  testWidgets('quiz result shows per-category recap from the real session', (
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

    final Set<String> categories = <String>{missed.category};
    for (int i = 2; i <= 8; i++) {
      final VocabularyItem item = promptItem(tester);
      categories.add(item.category);
      await answer(tester, item);
      await next(tester);
    }

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey<String>('vocab-recap-card')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
      find.byKey(const ValueKey<String>('vocab-recap-card')),
      findsOneWidget,
    );
    expect(find.text('Rekap per kategori'), findsOneWidget);
    for (final String category in categories) {
      expect(
        find.byKey(ValueKey<String>('vocab-recap-$category')),
        findsOneWidget,
        reason: 'kategori $category harus tampil di rekap E2E',
      );
    }
    expect(find.textContaining('Perlu diperkuat:'), findsOneWidget);
    expect(
      find.byKey(ValueKey<String>('vocab-recap-${missed.category}')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('vocab-recap-total')),
      findsOneWidget,
    );
    for (final String category in categories) {
      final Text detail = tester.widget<Text>(
        find.byKey(ValueKey<String>('vocab-recap-detail-$category')),
      );
      expect(
        detail.data,
        matches(RegExp(r'^\d+ soal · \d+ salah · \d+% akurasi$')),
        reason: 'detail akurasi kategori $category harus tampil',
      );
    }
    final Text missedDetail = tester.widget<Text>(
      find.byKey(ValueKey<String>('vocab-recap-detail-${missed.category}')),
    );
    expect(missedDetail.data, contains('1 salah'));

    await realAsync(tester, db.close);
  });
}
