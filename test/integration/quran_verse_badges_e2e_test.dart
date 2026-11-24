import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/quran_memorization_store.dart';
import 'package:q_flow/presentation/pages/study/study_screen.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite/sqflite.dart';

import '../widget/db_test_utils.dart';

/// E2E: status hafalan dan catatan yang tersimpan di SQLite tampil sebagai
/// lencana pada kartu ayat aktif setelah masuk dari hub Study.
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
    'saved memory and note badges survive the Study-to-session flow',
    (WidgetTester tester) async {
      final Database db = await openTestDbAsync(tester);
      final QuranMemorizationStore store = QuranMemorizationStore(db);
      await realAsync(tester, () async {
        await store.setStatus('1:1', QuranMemoryStatus.memorized);
        await store.setNote('1:1', 'perhatikan mad pada akhir ayat');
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

      final Finder continueButton = find.byKey(
        const ValueKey<String>('quran-continue'),
      );
      await waitFor(tester, continueButton);
      await tester.ensureVisible(continueButton);
      await tester.tap(continueButton);
      await waitFor(tester, find.text('Al-Fatihah : 1'));

      expect(
        find.byKey(const ValueKey<String>('quran-memory-badge')),
        findsOneWidget,
      );
      expect(find.text('Status: Terhafal'), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('quran-note-badge')),
        findsOneWidget,
      );
      expect(find.text('Catatan tersimpan'), findsOneWidget);

      await tester.tap(find.text('Mode Hafalan: OFF'));
      await wait(tester, 250);
      expect(find.text('Mode Hafalan: ON'), findsOneWidget);
      expect(find.text('Status: Terhafal'), findsOneWidget);
      expect(find.text('Catatan tersimpan'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      await realAsync(tester, db.close);
    },
  );
}
