import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/quran_memorization_store.dart';
import 'package:q_flow/presentation/pages/study/study_screen.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite/sqflite.dart';

import '../widget/db_test_utils.dart';

/// E2E: penanda ayat penting tersimpan lokal, muncul sebagai akses cepat di
/// setup Deck Quran, lalu sesi hanya memuat ayat bertanda pada surah aktif.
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

  testWidgets('focus quick session keeps only marked verses on active surah', (
    WidgetTester tester,
  ) async {
    final Database db = await openTestDbAsync(tester);
    final QuranMemorizationStore store = QuranMemorizationStore(db);
    await realAsync(tester, () async {
      await store.setFocused('1:2', true);
      await store.setFocused('2:255', true);
      await store.setStatus('1:1', QuranMemoryStatus.needsReview);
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

    final Finder quick = find.byKey(
      const ValueKey<String>('quran-start-focus'),
    );
    await waitFor(tester, quick);
    // Ringkasan surah menambah tinggi setup, jadi subjudul switch di bawah
    // perlu digulir dulu sebelum diperiksa/dipakai.
    final Finder focusSubtitle = find.textContaining(
      '1 ayat pada surah ini ditandai penting',
    );
    await tester.scrollUntilVisible(
      focusSubtitle,
      240,
      scrollable: find.byType(Scrollable).first,
    );
    expect(focusSubtitle, findsOneWidget);
    expect(find.text('Murojaah 1 ayat penting pada surah ini'), findsOneWidget);

    await tester.scrollUntilVisible(
      quick,
      -240,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(quick);
    await tester.tap(quick);
    await waitFor(tester, find.text('Ayat 1 / 1'));
    expect(find.text('Al-Fatihah : 2'), findsOneWidget);
    expect(find.text('Al-Fatihah : 1'), findsNothing);
    expect(find.text('Status: Perlu diulang'), findsNothing);

    final Finder toggle = find.byKey(
      const ValueKey<String>('quran-focus-toggle-1:2'),
    );
    expect(toggle, findsOneWidget);
    await tester.tap(toggle);
    await wait(tester, 300);
    expect(find.text('Penanda ayat penting dihapus.'), findsOneWidget);
    final Set<String>? remaining = await realAsync(
      tester,
      () => store.focusVerseIds(<String>['1:2', '2:255']),
    );
    expect(remaining, <String>{'2:255'});

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await realAsync(tester, db.close);
  });
}
