import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/quran_memorization_store.dart';
import 'package:q_flow/presentation/pages/study/study_screen.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite/sqflite.dart';

import '../widget/db_test_utils.dart';

/// E2E: sesi murojaah panjang dapat melompat langsung ke ayat prioritas
/// berikutnya (perlu diulang/fokus) tanpa mengevaluasi ayat sebelumnya.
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

  testWidgets('session jumps to the next needs-review and focus verse', (
    WidgetTester tester,
  ) async {
    final Database db = await openTestDbAsync(tester);
    final QuranMemorizationStore store = QuranMemorizationStore(db);
    await realAsync(tester, () async {
      await store.setStatus('1:1', QuranMemoryStatus.needsReview);
      await store.setStatus('2:255', QuranMemoryStatus.needsReview);
      await store.setFocused('2:255', true);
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

    final Finder globalReview = find.byKey(
      const ValueKey<String>('quran-start-global-review'),
    );
    await waitFor(tester, globalReview);
    await tester.ensureVisible(globalReview);
    await tester.tap(globalReview);
    await waitFor(tester, find.text('Ayat 1 / 2'));
    expect(find.text('Al-Fatihah : 1'), findsOneWidget);

    final Finder jump = find.byKey(
      const ValueKey<String>('quran-jump-priority'),
    );
    expect(jump, findsOneWidget);
    expect(
      find.byTooltip('Lompat ke ayat 2: Perlu diulang + fokus'),
      findsOneWidget,
    );
    await tester.tap(jump);
    await wait(tester, 250);

    expect(find.text('Ayat 2 / 2'), findsOneWidget);
    expect(find.text('Al-Baqarah : 255'), findsOneWidget);
    expect(find.text('Status: Perlu diulang'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await realAsync(tester, db.close);
  });
}
