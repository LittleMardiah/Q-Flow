import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/quran_memorization_store.dart';
import 'package:q_flow/presentation/pages/study/study_screen.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite/sqflite.dart';

import '../widget/db_test_utils.dart';

/// E2E: setelah melewati beberapa ayat prioritas, pengguna dapat kembali ke
/// ayat prioritas pertama tanpa memberi skor pada ayat yang dilewati.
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

  testWidgets('first priority jump returns to the earliest priority verse', (
    WidgetTester tester,
  ) async {
    final Database db = await openTestDbAsync(tester);
    final QuranMemorizationStore store = QuranMemorizationStore(db);
    await realAsync(tester, () async {
      await store.setStatus('1:2', QuranMemoryStatus.needsReview);
      await store.setStatus('1:3', QuranMemoryStatus.needsReview);
    });

    await pumpRealAsync(
      tester,
      MaterialApp(
        theme: QFlowTheme.light,
        home: Scaffold(body: StudyScreen(db: db)),
      ),
      dwell: const Duration(milliseconds: 900),
    );
    await waitFor(tester, find.text('Deck Quran'));
    await tester.ensureVisible(find.text('Deck Quran'));
    await tester.tap(find.text('Deck Quran'));
    await waitFor(
      tester,
      find.byKey(const ValueKey<String>('quran-memory-overview')),
    );

    final Finder start = find.text('Mulai Sesi Hafalan');
    if (start.evaluate().isEmpty) {
      final Finder setupScroll = find
          .ancestor(
            of: find.byKey(const ValueKey<String>('quran-memory-overview')),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(start, 280, scrollable: setupScroll);
    }
    await tester.ensureVisible(start);
    await wait(tester, 350);
    await tester.tap(start);
    await waitFor(tester, find.text('Ayat 1 / 7'));

    final Finder nextPriority = find.byKey(
      const ValueKey<String>('quran-jump-priority'),
    );
    await tester.tap(nextPriority);
    await waitFor(tester, find.text('Al-Fatihah : 2'));
    expect(find.text('Ayat 2 / 7'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('quran-jump-first-priority')),
      findsNothing,
    );

    await tester.tap(nextPriority);
    await waitFor(tester, find.text('Al-Fatihah : 3'));
    expect(find.text('Ayat 3 / 7'), findsOneWidget);

    final Finder firstPriority = find.byKey(
      const ValueKey<String>('quran-jump-first-priority'),
    );
    await waitFor(tester, firstPriority);
    expect(
      find.byTooltip('Lompat ke ayat 2: Perlu diulang (prioritas pertama)'),
      findsOneWidget,
    );

    await tester.tap(firstPriority);
    await waitFor(tester, find.text('Al-Fatihah : 2'));
    expect(find.text('Ayat 2 / 7'), findsOneWidget);
    expect(firstPriority, findsNothing);

    final List<Map<String, Object?>> rows = await realAsync(
      tester,
      () => db.query(
        'study_sessions',
        where: 'kind = ?',
        whereArgs: <Object?>['quran'],
      ),
    );
    expect(rows, isEmpty, reason: 'ayat yang dilewati tidak boleh dinilai');

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await realAsync(tester, db.close);
  });
}
