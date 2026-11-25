import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/quran_memorization_store.dart';
import 'package:q_flow/presentation/pages/study/study_screen.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite/sqflite.dart';

import '../widget/db_test_utils.dart';

/// E2E: sesi catatan lintas surah dapat kembali ke ayat bercatatan pertama
/// tanpa menyimpan evaluasi untuk ayat yang dilewati.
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

  testWidgets('first-note jump moves back without recording a score', (
    WidgetTester tester,
  ) async {
    final Database db = await openTestDbAsync(tester);
    final QuranMemorizationStore store = QuranMemorizationStore(db);
    await realAsync(tester, () async {
      await store.setNote('1:1', 'mad di akhir');
      await store.setNote('2:255', 'ayat kursi');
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
    await tester.tap(find.text('Deck Quran'));

    final Finder start = find.byKey(
      const ValueKey<String>('quran-start-global-notes'),
    );
    await waitFor(tester, start);
    await tester.ensureVisible(start);
    await tester.tap(start);
    await waitFor(tester, find.text('Ayat 1 / 2'));

    final Finder next = find.byKey(
      const ValueKey<String>('quran-jump-next-note'),
    );
    await waitFor(tester, next);
    await tester.tap(next);
    await waitFor(tester, find.text('Ayat 2 / 2'));
    expect(find.text('Al-Baqarah : 255'), findsOneWidget);

    final Finder first = find.byKey(
      const ValueKey<String>('quran-jump-first-note'),
    );
    await waitFor(tester, first);
    await tester.tap(first);
    await waitFor(tester, find.text('Ayat 1 / 2'));
    expect(find.text('Al-Fatihah : 1'), findsOneWidget);
    expect(find.text('mad di akhir'), findsOneWidget);

    final List<Map<String, Object?>> rows = await realAsync(
      tester,
      () => db.query(
        'study_sessions',
        where: 'kind = ?',
        whereArgs: <Object?>['quran'],
      ),
    );
    expect(rows, isEmpty, reason: 'lompat cepat tidak mengevaluasi ayat');

    await realAsync(tester, db.close);
  });
}
