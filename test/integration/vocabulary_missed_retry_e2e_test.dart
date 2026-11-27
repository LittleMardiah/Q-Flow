import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/presentation/pages/study/study_screen.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite/sqflite.dart';

import '../widget/db_test_utils.dart';

/// E2E: daftar kata salah menampilkan kategori + akar dan retry khusus tetap
/// menyimpan setiap jawaban sebagai study_sessions kind vocabulary.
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

  VocabularyItem currentTarget(WidgetTester tester) {
    final dynamic correct = tester.widget(
      find
          .byWidgetPredicate(
            (Widget widget) =>
                widget.runtimeType.toString() == '_QuizOptionButton' &&
                (widget as dynamic).isTarget == true,
          )
          .first,
    );
    return correct.item as VocabularyItem;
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

  testWidgets('missed recap shows root/category and retry stores answers', (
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

    final VocabularyItem missed = currentTarget(tester);
    expect(missed.hasRoot, isTrue);
    await revealAndTap(tester, option(correct: false));
    await wait(tester, 450);
    expect(find.text('Belum tepat — akar: ${missed.root}'), findsOneWidget);
    await next(tester);
    for (int i = 2; i <= 8; i++) {
      await revealAndTap(tester, option(correct: true));
      await wait(tester, 450);
      await next(tester);
    }

    await tester.scrollUntilVisible(
      find.text('Kata yang salah (1)'),
      80,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Kata yang salah (1)'), findsOneWidget);
    final Finder missedCard = find.byKey(
      ValueKey<String>('vocab-missed-${missed.id}'),
    );
    await tester.scrollUntilVisible(
      missedCard,
      60,
      scrollable: find.byType(Scrollable).first,
    );
    expect(missedCard, findsOneWidget);
    final Text meta = tester.widget<Text>(
      find.byKey(ValueKey<String>('vocab-missed-meta-${missed.id}')),
    );
    expect(
      meta.data,
      'Arti: ${missed.word} · Kategori: ${missed.category} · '
      'Akar: ${missed.root}',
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
    expect(currentTarget(tester).id, missed.id);
    await revealAndTap(tester, option(correct: true));
    await wait(tester, 450);
    await next(tester);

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
      rows.where((Map<String, Object?> row) => row['content_key'] == missed.id),
      hasLength(2),
      reason: 'jawaban asal dan jawaban retry harus sama-sama tersimpan',
    );

    await realAsync(tester, db.close);
  });
}
