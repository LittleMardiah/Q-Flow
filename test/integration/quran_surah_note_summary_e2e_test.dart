import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/quran_memorization_store.dart';
import 'package:q_flow/presentation/pages/study/study_screen.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite/sqflite.dart';

import '../widget/db_test_utils.dart';

/// E2E: jumlah catatan tersimpan pada surah aktif dibaca dari SQLite dan
/// tampil di kartu ringkasan setup Deck Quran.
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

  testWidgets('active surah note count reflects saved notes from Study', (
    WidgetTester tester,
  ) async {
    final Database db = await openTestDbAsync(tester);
    final QuranMemorizationStore store = QuranMemorizationStore(db);
    await realAsync(tester, () async {
      await store.setStatus('1:1', QuranMemoryStatus.memorized);
      await store.setNote('1:1', 'perhatikan mad di akhir');
      await store.setNote('1:2', 'latih panjang dua harakat');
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
    await waitFor(
      tester,
      find.byKey(const ValueKey<String>('quran-surah-summary-notes')),
    );
    await waitFor(tester, find.text('2 ayat memiliki catatan tersimpan'));
    expect(find.text('2 ayat memiliki catatan tersimpan'), findsOneWidget);
    expect(find.text('1 terhafal · 0 perlu diulang · 0 fokus'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await realAsync(tester, db.close);
  });
}
