import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/quran_memorization_store.dart';
import 'package:q_flow/presentation/pages/study/study_screen.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite/sqflite.dart';

import '../widget/db_test_utils.dart';

/// E2E: setup menampilkan jumlah fokus global dan sesi dapat melompat khusus
/// ke ayat fokus berikutnya, melewati ayat yang hanya berstatus perlu diulang.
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

  testWidgets('global focus count and in-session focus jump are available', (
    WidgetTester tester,
  ) async {
    final Database db = await openTestDbAsync(tester);
    final QuranMemorizationStore store = QuranMemorizationStore(db);
    await realAsync(tester, () async {
      await store.setStatus('1:2', QuranMemoryStatus.needsReview);
      await store.setFocused('1:3', true);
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

    final Finder focusCount = find.byKey(
      const ValueKey<String>('quran-global-focus-count'),
    );
    await waitFor(tester, focusCount);
    expect(
      find.descendant(of: focusCount, matching: find.text('1 ayat penting')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('quran-start-global-focus')),
      findsOneWidget,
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

    final Finder focusJump = find.byKey(
      const ValueKey<String>('quran-jump-next-focus'),
    );
    await waitFor(tester, focusJump);
    expect(find.byTooltip('Lompat ke ayat 3: ayat fokus'), findsOneWidget);
    await tester.tap(focusJump);
    await waitFor(tester, find.text('Al-Fatihah : 3'));
    expect(find.text('Ayat 3 / 7'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await realAsync(tester, db.close);
  });
}
