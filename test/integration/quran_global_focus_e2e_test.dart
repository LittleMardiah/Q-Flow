import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/quran_memorization_store.dart';
import 'package:q_flow/presentation/pages/study/study_screen.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite/sqflite.dart';

import '../widget/db_test_utils.dart';

/// E2E: murojaah fokus memuat ayat bertanda penting dari surah berbeda dan
/// memutarnya dalam urutan kanonik.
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

  testWidgets('global focus review loads marked verses across surahs', (
    WidgetTester tester,
  ) async {
    final Database db = await openTestDbAsync(tester);
    final QuranMemorizationStore store = QuranMemorizationStore(db);
    await realAsync(tester, () async {
      await store.setFocused('2:255', true);
      await store.setFocused('1:2', true);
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

    final Finder overview = find.byKey(
      const ValueKey<String>('quran-memory-overview-text'),
    );
    // Ringkasan perangkat dimuat paralel dengan pilihan surah; tunggu teks
    // finalnya agar tidak membaca keadaan kosong di frame pertama.
    await waitFor(tester, find.textContaining('2 ayat penting'));
    expect(overview, findsOneWidget);
    expect(find.textContaining('2 ayat penting'), findsWidgets);
    final Finder globalFocus = find.byKey(
      const ValueKey<String>('quran-start-global-focus'),
    );
    await waitFor(tester, globalFocus);
    expect(find.text('Murojaah 2 ayat penting lintas surah'), findsOneWidget);
    await tester.ensureVisible(globalFocus);
    await tester.tap(globalFocus);
    await waitFor(tester, find.text('Ayat 1 / 2'));
    expect(find.text('Al-Fatihah : 2'), findsOneWidget);

    final Finder strongScore = find.text('Sangat Ingat');
    await tester.scrollUntilVisible(
      strongScore,
      240,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(strongScore);
    await waitFor(tester, find.text('Al-Baqarah : 255'));

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await realAsync(tester, db.close);
  });
}
