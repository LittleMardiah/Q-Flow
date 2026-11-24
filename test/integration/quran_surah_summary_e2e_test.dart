import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/quran_memorization_store.dart';
import 'package:q_flow/presentation/pages/study/study_screen.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite/sqflite.dart';

import '../widget/db_test_utils.dart';

/// E2E: ringkasan hafalan surah aktif dibaca dari SQLite yang sama dengan
/// penanda sesi, lalu tampil di setup Deck Quran tanpa query tambahan.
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

  testWidgets('setup summary reflects saved Quran memory for the surah', (
    WidgetTester tester,
  ) async {
    final Database db = await openTestDbAsync(tester);
    final QuranMemorizationStore store = QuranMemorizationStore(db);
    await realAsync(tester, () async {
      await store.setStatus('1:1', QuranMemoryStatus.memorized);
      await store.setStatus('1:2', QuranMemoryStatus.memorized);
      await store.setStatus('1:3', QuranMemoryStatus.needsReview);
      await store.setFocused('1:4', true);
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

    final Finder summary = find.byKey(
      const ValueKey<String>('quran-surah-summary'),
    );
    await waitFor(tester, summary);
    await wait(tester, 500);
    await tester.ensureVisible(summary);
    await tester.pump();

    expect(find.text('Ringkasan surah aktif'), findsOneWidget);
    expect(find.text('Al-Fatihah · 7 ayat'), findsOneWidget);
    expect(find.text('2 terhafal · 1 perlu diulang · 1 fokus'), findsOneWidget);
    expect(
      find.text('Mulai dari 1 ayat perlu diulang, lalu 1 ayat fokus.'),
      findsOneWidget,
    );
    final Finder review = find.byKey(
      const ValueKey<String>('quran-surah-summary-review'),
    );
    expect(
      find.descendant(of: review, matching: find.text('1')),
      findsOneWidget,
    );

    // Setup lanjutan tetap dapat dimulai dari ringkasan yang sama.
    final Finder start = find.text('Mulai Sesi Hafalan');
    await tester.scrollUntilVisible(
      start,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await wait(tester, 200);
    expect(start, findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await realAsync(tester, db.close);
  });
}
