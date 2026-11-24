import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/quran_memorization_store.dart';
import 'package:q_flow/presentation/pages/study/study_screen.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite/sqflite.dart';

import '../widget/db_test_utils.dart';

/// E2E: sesi Quran menunjukkan posisi ayat, lalu aksi kembali ke awal
/// mengembalikan posisi dan membersihkan intipan terjemahan.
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

  testWidgets('session progress returns to the first verse cleanly', (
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

    final Finder review = find.byKey(
      const ValueKey<String>('quran-start-global-review'),
    );
    await waitFor(tester, review);
    await tester.ensureVisible(review);
    await tester.tap(review);
    await waitFor(tester, find.text('Ayat 1 / 2'));

    final Finder progress = find.byKey(
      const ValueKey<String>('quran-session-progress'),
    );
    expect(
      tester.widget<LinearProgressIndicator>(progress).value,
      closeTo(0.5, 0.001),
    );
    expect(
      find.byKey(const ValueKey<String>('quran-session-start')),
      findsNothing,
    );

    await tester.tap(find.byKey(const ValueKey<String>('quran-jump-priority')));
    await waitFor(tester, find.text('Ayat 2 / 2'));
    expect(find.text('Al-Baqarah : 255'), findsOneWidget);
    expect(
      tester.widget<LinearProgressIndicator>(progress).value,
      closeTo(1, 0.001),
    );

    final Finder translationToggle = find.byKey(
      const ValueKey<String>('quran-translation-toggle'),
    );
    await tester.ensureVisible(translationToggle);
    await tester.tap(translationToggle);
    await wait(tester, 200);
    final Finder peek = find.text('Intip terjemahan');
    await waitFor(tester, peek);
    await tester.ensureVisible(peek);
    await tester.tap(peek);
    await wait(tester, 200);
    expect(find.text('Sembunyikan terjemahan'), findsOneWidget);

    await tester.drag(find.byType(ListView), const Offset(0, 1000));
    await wait(tester, 100);
    final Finder start = find.byKey(
      const ValueKey<String>('quran-session-start'),
    );
    expect(start, findsOneWidget);
    await tester.ensureVisible(start);
    await tester.tap(start);
    await waitFor(tester, find.text('Ayat 1 / 2'));

    expect(find.text('Al-Fatihah : 1'), findsOneWidget);
    expect(
      tester.widget<LinearProgressIndicator>(progress).value,
      closeTo(0.5, 0.001),
    );
    expect(start, findsNothing);
    expect(find.text('Intip terjemahan'), findsOneWidget);
    expect(find.text('Sembunyikan terjemahan'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await realAsync(tester, db.close);
  });
}
