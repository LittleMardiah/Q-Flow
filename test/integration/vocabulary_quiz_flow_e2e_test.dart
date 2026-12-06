import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/presentation/pages/study/study_screen.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite/sqflite.dart';

import '../widget/db_test_utils.dart';

/// E2E latihan kosakata dengan SQLite ffi nyata: jawaban harus tersimpan,
/// ringkasan/retry harus bekerja, dan hub Study harus memakai progres terbaru.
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
    await wait(tester, 500);
  }

  Future<void> next(WidgetTester tester) async {
    await revealAndTap(tester, find.byKey(const ValueKey<String>('quiz-next')));
    await wait(tester, 350);
  }

  testWidgets('vocabulary quiz persists answers and retry into Study stats', (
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
    expect(find.text('Kosakata Bahasa Arab'), findsOneWidget);

    await revealAndTap(
      tester,
      find.byKey(const ValueKey<String>('quiz-start')),
    );
    await wait(tester, 300);
    expect(find.textContaining('Soal 1 / 8'), findsOneWidget);

    final VocabularyItem missed = promptItem(tester);
    final Finder optionFinder = find.byWidgetPredicate(
      (Widget widget) =>
          widget is OutlinedButton &&
          widget.key is ValueKey<String> &&
          (widget.key! as ValueKey<String>).value.startsWith('quiz-option-'),
    );
    final List<Key> optionKeys = tester
        .widgetList<OutlinedButton>(optionFinder)
        .map((OutlinedButton button) => button.key!)
        .toList();
    final Key correctKey = ValueKey<String>('quiz-option-${missed.id}');
    final Key wrongKey = optionKeys.firstWhere((Key key) => key != correctKey);
    await revealAndTap(tester, find.byKey(wrongKey));
    await wait(tester, 500);
    expect(find.text('Belum tepat — arti: ${missed.word}'), findsOneWidget);
    await next(tester);

    for (int i = 2; i <= 8; i++) {
      final VocabularyItem item = promptItem(tester);
      await answer(tester, item);
      expect(find.text('Benar — ${item.word}'), findsOneWidget);
      await next(tester);
    }

    expect(find.text('7 dari 8 benar'), findsOneWidget);
    expect(find.textContaining('1 kata perlu diulang'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Kata yang salah (1)'),
      120,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Kata yang salah (1)'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byKey(ValueKey<String>('vocab-missed-${missed.id}')),
      80,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
      find.byKey(ValueKey<String>('vocab-missed-${missed.id}')),
      findsOneWidget,
    );
    expect(find.textContaining('Arti: ${missed.word}'), findsOneWidget);
    if (missed.hasRoot) {
      expect(find.textContaining('Akar: ${missed.root}'), findsOneWidget);
    }

    final List<Map<String, Object?>> firstBatch = await realAsync(
      tester,
      () => db.query(
        'study_sessions',
        columns: const <String>['kind', 'score', 'content_key'],
      ),
    );
    expect(firstBatch, hasLength(8));
    expect(
      firstBatch.every(
        (Map<String, Object?> row) => row['kind'] == 'vocabulary',
      ),
      isTrue,
    );
    expect(
      firstBatch.where((Map<String, Object?> row) => row['score'] == 1),
      hasLength(1),
    );

    final Finder retry = find.byKey(
      const ValueKey<String>('quiz-retry-missed'),
    );
    await tester.scrollUntilVisible(
      retry,
      60,
      scrollable: find.byType(Scrollable).first,
    );
    await revealAndTap(tester, retry);
    await wait(tester, 300);
    expect(find.textContaining('Soal 1 / 1'), findsOneWidget);
    expect(promptItem(tester).id, missed.id);
    await answer(tester, promptItem(tester));
    await next(tester);
    expect(find.text('1 dari 1 benar'), findsOneWidget);

    final int totalRows = await realAsync(tester, () async {
      return Sqflite.firstIntValue(
        await db.rawQuery('SELECT COUNT(*) FROM study_sessions'),
      )!;
    });
    expect(totalRows, 9);

    await revealAndTap(tester, find.byKey(const ValueKey<String>('quiz-exit')));
    await wait(tester, 400);
    await revealAndTap(tester, find.byTooltip('Kembali'));
    await wait(tester, 800);

    expect(find.text('Mau latihan apa sekarang?'), findsOneWidget);
    expect(find.textContaining('9 sesi'), findsOneWidget);

    await realAsync(tester, db.close);
  });
}
