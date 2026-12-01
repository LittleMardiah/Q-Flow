import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/quran_memorization_store.dart';
import 'package:q_flow/presentation/pages/study/study_screen.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite/sqflite.dart';

import '../widget/db_test_utils.dart';

/// E2E Putaran 66: mutasi status/catatan/fokus bertubi-tubi harus menyisakan
/// satu kondisi akhir yang sama dengan yang ditampilkan setup Quran, dan
/// penghapusan fokus dari sesi harus langsung terlihat saat kembali.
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

  testWidgets('burst mutations stay consistent in setup and focus session', (
    WidgetTester tester,
  ) async {
    final Database db = await openTestDbAsync(tester);
    final QuranMemorizationStore store = QuranMemorizationStore(db);
    await realAsync(tester, () async {
      for (int i = 0; i < 9; i++) {
        await store.setStatus(
          '1:1',
          i.isEven
              ? QuranMemoryStatus.memorized
              : QuranMemoryStatus.needsReview,
        );
      }
      await store.setStatus('1:1', QuranMemoryStatus.needsReview);
      await store.setStatus('1:2', QuranMemoryStatus.memorized);
      await store.setNote('1:2', '  catatan akhir  ');
      for (int i = 0; i < 5; i++) {
        await store.setFocused('1:3', i.isOdd);
      }
      await store.setFocused('1:3', true);
      await store.setFocused('1:4', false);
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
    await waitFor(tester, overview);
    expect(
      tester.widget<Text>(overview).data,
      '1 hafal · 1 perlu diulang · 1 catatan · 1 ayat penting.',
    );

    final Finder quick = find.byKey(
      const ValueKey<String>('quran-start-focus'),
    );
    await waitFor(tester, quick);
    await tester.scrollUntilVisible(
      quick,
      -240,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(quick);
    await tester.tap(quick);
    await waitFor(tester, find.text('Ayat 1 / 1'));
    expect(find.text('Al-Fatihah : 3'), findsOneWidget);

    final Finder toggle = find.byKey(
      const ValueKey<String>('quran-focus-toggle-1:3'),
    );
    await tester.ensureVisible(toggle);
    await tester.tap(toggle);
    // Ketukan beruntun saat simpan berjalan harus diabaikan, bukan menghasilkan
    // status terbalik.
    await tester.tap(toggle);
    await wait(tester, 350);
    expect(
      await realAsync(
        tester,
        () => store.focusVerseIds(<String>['1:3', '1:4']),
      ),
      isEmpty,
    );

    // Kembali ke hub: flow ditutup dan data akhir tetap satu kondisi.
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 2000));
    await tester.pump();
    await tester.tap(find.byTooltip('Kembali').first);
    await waitFor(tester, find.text('Deck Quran'));
    expect(
      await realAsync(
        tester,
        () => store.focusVerseIds(<String>['1:3', '1:4']),
      ),
      isEmpty,
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await realAsync(tester, db.close);
  });
}
