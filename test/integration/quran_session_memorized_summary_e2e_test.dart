import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/quran_memorization_store.dart';
import 'package:q_flow/presentation/pages/study/study_screen.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite/sqflite.dart';

import '../widget/db_test_utils.dart';

/// E2E: status Terhafal yang sudah tersimpan diringkas pada sesi Quran
/// berjalan, sementara status di luar surah aktif tidak ikut dihitung.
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

  testWidgets(
    'session memorized count follows persisted status in active surah',
    (WidgetTester tester) async {
      final Database db = await openTestDbAsync(tester);
      final QuranMemorizationStore store = QuranMemorizationStore(db);
      await realAsync(tester, () async {
        await store.setStatus('1:2', QuranMemoryStatus.memorized);
        await store.setStatus('1:3', QuranMemoryStatus.memorized);
        await store.setStatus('2:255', QuranMemoryStatus.memorized);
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

      final Finder start = find.text('Mulai Sesi Hafalan');
      await waitFor(tester, start);
      await tester.scrollUntilVisible(
        start,
        280,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(start);
      await tester.pump();
      await tester.tap(start);
      await waitFor(tester, find.text('Ayat 1 / 7'));

      final Finder memorizedCount = find.byKey(
        const ValueKey<String>('quran-session-memorized-count'),
      );
      expect(memorizedCount, findsOneWidget);
      expect(
        find.descendant(of: memorizedCount, matching: find.text('2')),
        findsOneWidget,
      );
      expect(
        await realAsync(
          tester,
          () => store.statusesFor(<String>['1:2', '1:3', '2:255']),
        ),
        <String, QuranMemoryStatus>{
          '1:2': QuranMemoryStatus.memorized,
          '1:3': QuranMemoryStatus.memorized,
          '2:255': QuranMemoryStatus.memorized,
        },
      );

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      await realAsync(tester, db.close);
    },
  );
}
