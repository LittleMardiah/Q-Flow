import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/presentation/pages/study/study_screen.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite/sqflite.dart';

import '../widget/db_test_utils.dart';

/// E2E: tombol ulang per baris rekap kategori memulai kuis fokus baru dengan
/// korpus nyata dan tetap menyimpan setiap jawaban sebagai sesi vocabulary.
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
    await revealAndTap(tester, find.byKey(const ValueKey<String>('quiz-next')));
    await wait(tester, 300);
  }

  testWidgets('category recap retry stores a focused vocabulary quiz', (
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

    final List<String> categories = <String>[];
    for (int i = 1; i <= 8; i++) {
      final VocabularyItem item = promptItem(tester);
      if (!categories.contains(item.category)) {
        categories.add(item.category);
      }
      await answer(tester, item);
      await next(tester);
    }

    final String category = categories.first;
    final Finder retry = find.byKey(
      ValueKey<String>('vocab-category-retry-$category'),
    );
    await tester.scrollUntilVisible(
      retry,
      220,
      scrollable: find.byType(Scrollable).first,
    );
    expect(retry, findsOneWidget);
    expect(find.text('Ulangi kategori $category'), findsOneWidget);
    await revealAndTap(tester, retry);
    await wait(tester, 300);

    final Text progress = tester.widget<Text>(find.textContaining('Soal 1 / '));
    final int total = int.parse(
      RegExp(r'Soal 1 / (\d+)').firstMatch(progress.data!)!.group(1)!,
    );
    expect(total, greaterThan(0));
    expect(total, lessThanOrEqualTo(8));

    for (int i = 0; i < total; i++) {
      final VocabularyItem item = promptItem(tester);
      expect(
        item.category,
        category,
        reason: 'semua soal ulang harus berasal dari kategori baris tersebut',
      );
      await answer(tester, item);
      await next(tester);
    }

    expect(find.text('Hasil latihan'), findsOneWidget);
    expect(
      find.byKey(ValueKey<String>('vocab-recap-$category')),
      findsOneWidget,
    );
    final List<Map<String, Object?>> rows = await realAsync(
      tester,
      () => db.query(
        'study_sessions',
        where: 'kind = ?',
        whereArgs: <Object?>['vocabulary'],
      ),
    );
    expect(rows, hasLength(8 + total));
    expect(
      rows.every((Map<String, Object?> row) => row['kind'] == 'vocabulary'),
      isTrue,
    );

    await realAsync(tester, db.close);
  });
}
