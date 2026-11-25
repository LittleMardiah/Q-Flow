import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/corpus/tajwid_catalog.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/domain/usecases/tajwid_quiz_builder.dart';
import 'package:q_flow/presentation/pages/study/study_screen.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite/sqflite.dart';

import '../widget/db_test_utils.dart';

/// E2E: ringkasan kuis Tajwid menampilkan akurasi sesi dan jumlah soal salah,
/// sementara setiap jawaban tetap tersimpan sebagai study_sessions tajwid.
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

  Future<void> next(WidgetTester tester) async {
    final Finder button = find.byKey(
      const ValueKey<String>('tajwid-quiz-next'),
    );
    await tester.scrollUntilVisible(
      button,
      240,
      scrollable: find.byType(Scrollable).first,
    );
    final DateTime deadline = DateTime.now().add(const Duration(seconds: 25));
    while (tester.widget<FilledButton>(button).onPressed == null &&
        DateTime.now().isBefore(deadline)) {
      await wait(tester, 100);
    }
    expect(tester.widget<FilledButton>(button).onPressed, isNotNull);
    await tester.pump();
    await tester.tap(button);
    await wait(tester, 300);
  }

  testWidgets('perfect quiz shows 100% accuracy and zero wrong answers', (
    WidgetTester tester,
  ) async {
    final Database db = await openTestDbAsync(tester);
    final List<TajwidQuizQuestion> expected = TajwidQuizBuilder.build(
      items: TajwidCatalog.items,
      availableVerseIds: TajwidCatalog.items
          .map((TajwidItem item) => item.verseId)
          .toSet(),
    );

    await pumpRealAsync(
      tester,
      MaterialApp(
        theme: QFlowTheme.light,
        home: Scaffold(body: StudyScreen(db: db)),
      ),
      dwell: const Duration(milliseconds: 900),
    );
    await waitFor(tester, find.text('Tajwid'));
    await tester.tap(find.text('Tajwid'));
    await waitFor(tester, find.text('Pilih Juz'));

    final Finder start = find.byKey(
      const ValueKey<String>('tajwid-quiz-start'),
    );
    await tester.scrollUntilVisible(
      start,
      320,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(start);
    await waitFor(tester, find.textContaining('Soal 1 / 8'));

    for (int i = 0; i < expected.length; i++) {
      final TajwidQuizQuestion question = expected[i];
      final Finder option = find.byKey(
        ValueKey<String>('tajwid-quiz-option-${question.law}'),
      );
      await tester.ensureVisible(option);
      await tester.tap(option);
      await waitFor(
        tester,
        find.byKey(const ValueKey<String>('tajwid-quiz-feedback')),
      );
      await next(tester);
      if (i + 1 < expected.length) {
        await waitFor(tester, find.textContaining('Soal ${i + 2} /'));
      }
    }

    await waitFor(tester, find.text('8 dari 8 benar · 0 perlu diulang.'));
    expect(
      find.byKey(const ValueKey<String>('tajwid-quiz-summary-metrics')),
      findsOneWidget,
    );
    expect(find.text('100%'), findsOneWidget);
    expect(find.text('8 / 8 benar'), findsOneWidget);
    expect(find.text('0 soal salah'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('tajwid-quiz-retry-wrong')),
      findsNothing,
    );

    final List<Map<String, Object?>> rows = await realAsync(
      tester,
      () => db.query(
        'study_sessions',
        where: 'kind = ?',
        whereArgs: <Object?>['tajwid'],
      ),
    );
    expect(rows, hasLength(8));
    expect(
      rows.every((Map<String, Object?> row) => row['kind'] == 'tajwid'),
      isTrue,
    );

    await realAsync(tester, db.close);
  });
}
