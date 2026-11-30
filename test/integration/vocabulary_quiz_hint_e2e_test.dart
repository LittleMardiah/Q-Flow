import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/presentation/pages/study/study_screen.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite/sqflite.dart';

import '../widget/db_test_utils.dart';

/// E2E: petunjuk akar/kategori kuis Vocabulary dibuka per soal dari hub Study
/// dan otomatis tertutup saat pindah soal, tanpa mengganggu penyimpanan skor.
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
    await tester.ensureVisible(target);
    await tester.pump();
    await tester.tap(target);
    await tester.pump();
  }

  testWidgets('optional root hint stays per-question during a real quiz', (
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

    final Finder start = find.byKey(const ValueKey<String>('quiz-start'));
    await tester.scrollUntilVisible(
      start,
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await revealAndTap(tester, start);
    await waitFor(tester, find.byKey(const ValueKey<String>('quiz-prompt')));

    final Text prompt = tester.widget<Text>(
      find.byKey(const ValueKey<String>('quiz-prompt')),
    );
    expect(prompt.data, isNotNull);
    // Dua pasangan korpus berbagi teks Arab yang sama, jadi target dibaca dari
    // opsi yang ditandai benar alih-alih menebak lewat teks prompt.
    final Finder correctOption = find.byWidgetPredicate(
      (Widget widget) =>
          widget.runtimeType.toString() == '_QuizOptionButton' &&
          (widget as dynamic).isTarget == true,
    );
    final VocabularyItem target =
        (tester.widget(correctOption.first) as dynamic).item as VocabularyItem;

    final Finder toggle = find.byKey(
      const ValueKey<String>('quiz-root-hint-toggle'),
    );
    final Finder hint = find.byKey(const ValueKey<String>('quiz-root-hint'));
    expect(toggle, findsOneWidget);
    expect(hint, findsNothing);
    expect(find.text('Kategori: ${target.category}'), findsNothing);

    await revealAndTap(tester, toggle);
    expect(hint, findsOneWidget);
    expect(find.text('Akar kata: ${target.root}'), findsOneWidget);
    expect(find.text('Kategori: ${target.category}'), findsOneWidget);

    await revealAndTap(
      tester,
      find.byKey(ValueKey<String>('quiz-option-${target.id}')),
    );
    await wait(tester, 200);
    expect(find.text('Benar — ${target.word}'), findsOneWidget);

    final Finder next = find.byKey(const ValueKey<String>('quiz-next'));
    await tester.ensureVisible(next);
    await revealAndTap(tester, next);
    await wait(tester, 200);

    expect(hint, findsNothing);
    expect(toggle, findsOneWidget);
    expect(find.text('Petunjuk akar & kategori'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await realAsync(tester, db.close);
  });
}
