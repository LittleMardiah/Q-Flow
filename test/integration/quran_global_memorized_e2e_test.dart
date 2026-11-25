import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/quran_memorization_store.dart';
import 'package:q_flow/presentation/pages/study/study_screen.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite/sqflite.dart';

import '../widget/db_test_utils.dart';

/// E2E: murojaah terhafal global memuat ayat dari surah berbeda, melewati id
/// lama yang tidak ada di korpus, dan tetap menyimpan progres Quran.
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

  testWidgets('global memorized murojaah crosses surahs and records progress', (
    WidgetTester tester,
  ) async {
    final Database db = await openTestDbAsync(tester);
    final QuranMemorizationStore store = QuranMemorizationStore(db);
    await realAsync(tester, () async {
      await store.setStatus('2:255', QuranMemoryStatus.memorized);
      await store.setStatus('1:1', QuranMemoryStatus.memorized);
      await store.setStatus('1:2', QuranMemoryStatus.needsReview);
      await store.setStatus('999:1', QuranMemoryStatus.memorized);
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
    final Finder globalButton = find.byKey(
      const ValueKey<String>('quran-start-global-memorized'),
    );
    await waitFor(tester, globalButton);
    expect(find.text('Murojaah 3 ayat terhafal lintas surah'), findsOneWidget);

    await tester.ensureVisible(globalButton);
    await tester.tap(globalButton);
    await waitFor(tester, find.text('Ayat 1 / 2'));
    expect(find.text('Al-Fatihah : 1'), findsOneWidget);
    expect(
      find.text('1 ayat terhafal tidak ditemukan di korpus dan dilewati.'),
      findsOneWidget,
    );

    final Finder strongScore = find.text('Sangat Ingat');
    await tester.scrollUntilVisible(
      strongScore,
      240,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(strongScore);
    await waitFor(tester, find.text('Al-Baqarah : 255'));

    final List<Map<String, Object?>> rows = await realAsync(
      tester,
      () => db.query(
        'study_sessions',
        where: 'kind = ?',
        whereArgs: <Object?>['quran'],
        orderBy: 'created_at_unix ASC, rowid ASC',
      ),
    );
    expect(rows, hasLength(1));
    expect(rows.single['content_key'], '1:1');
    expect(rows.single['score'], 3);

    await realAsync(tester, db.close);
  });
}
