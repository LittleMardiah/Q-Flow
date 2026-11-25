import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/quran_memorization_store.dart';
import 'package:q_flow/presentation/pages/study/study_screen.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite/sqflite.dart';

import '../widget/db_test_utils.dart';

/// E2E: aksi cepat surah aktif memulai sesi hanya ayat Terhafal, unik dan naik.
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

  testWidgets('surah summary starts a memorized-only ascending session', (
    WidgetTester tester,
  ) async {
    final Database db = await openTestDbAsync(tester);
    final QuranMemorizationStore store = QuranMemorizationStore(db);
    await realAsync(tester, () async {
      await store.setStatus('1:1', QuranMemoryStatus.needsReview);
      await store.setStatus('1:3', QuranMemoryStatus.memorized);
      await store.setStatus('1:2', QuranMemoryStatus.memorized);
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
      find.byKey(const ValueKey<String>('quran-start-memorized')),
    );

    final Finder quick = find.byKey(
      const ValueKey<String>('quran-start-memorized'),
    );
    expect(
      find.descendant(
        of: quick,
        matching: find.text('Murojaah 2 ayat terhafal'),
      ),
      findsOneWidget,
    );
    await tester.ensureVisible(quick);
    await wait(tester, 350);
    await tester.tap(quick);
    await waitFor(tester, find.text('Ayat 1 / 2'));

    expect(find.text('Al-Fatihah : 2'), findsOneWidget);
    expect(find.text('Al-Fatihah : 1'), findsNothing);
    expect(find.text('Al-Fatihah : 3'), findsNothing);

    final List<Map<String, Object?>> rows = await realAsync(
      tester,
      () => db.query(
        'study_sessions',
        where: 'kind = ?',
        whereArgs: <Object?>['quran'],
      ),
    );
    expect(rows, isEmpty, reason: 'memulai sesi tidak boleh menilai ayat');

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await realAsync(tester, db.close);
  });
}
