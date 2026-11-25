import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/quran_memorization_store.dart';
import 'package:q_flow/presentation/pages/study/study_screen.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite/sqflite.dart';

import '../widget/db_test_utils.dart';

/// E2E: sesi Quran dapat melompat khusus ke ayat perlu diulang berikutnya,
/// melewati ayat fokus yang lebih dekat tanpa memberi skor pada ayat dilewati.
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

  testWidgets('review-only jump skips a nearer focus verse', (
    WidgetTester tester,
  ) async {
    final Database db = await openTestDbAsync(tester);
    final QuranMemorizationStore store = QuranMemorizationStore(db);
    await realAsync(tester, () async {
      await store.setFocused('1:2', true);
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
      await tester.scrollUntilVisible(
        start,
        280,
        scrollable: find.byType(Scrollable).first,
      );
    }
    await tester.ensureVisible(start);
    await wait(tester, 350);
    await tester.tap(start);
    await waitFor(tester, find.text('Ayat 1 / 7'));
    expect(find.text('Al-Fatihah : 1'), findsOneWidget);

    final Finder reviewJump = find.byKey(
      const ValueKey<String>('quran-jump-next-review'),
    );
    await waitFor(tester, reviewJump);
    expect(find.byTooltip('Lompat ke ayat 3: perlu diulang'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('quran-jump-next-focus')),
      findsNothing,
      reason: 'fokus terdekat sudah ditangani lompat prioritas',
    );

    await tester.tap(reviewJump);
    await waitFor(tester, find.text('Al-Fatihah : 3'));
    expect(find.text('Ayat 3 / 7'), findsOneWidget);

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
