import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/quran_memorization_store.dart';
import 'package:q_flow/presentation/pages/study/study_screen.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite/sqflite.dart';

import '../widget/db_test_utils.dart';

/// E2E: penanda fokus yang sudah tersimpan diringkas di sesi Quran berjalan,
/// lalu angka tersebut ikut berubah saat penanda ayat aktif dihapus.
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
    'session focus count follows persisted markers without new data',
    (WidgetTester tester) async {
      final Database db = await openTestDbAsync(tester);
      final QuranMemorizationStore store = QuranMemorizationStore(db);
      await realAsync(tester, () async {
        await store.setFocused('1:2', true);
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

      final Finder quick = find.byKey(
        const ValueKey<String>('quran-start-focus'),
      );
      await waitFor(tester, quick);
      await tester.ensureVisible(quick);
      await tester.tap(quick);
      await waitFor(tester, find.text('Ayat 1 / 2'));

      final Finder focusCount = find.byKey(
        const ValueKey<String>('quran-session-focus-count'),
      );
      expect(focusCount, findsOneWidget);
      expect(
        find.descendant(of: focusCount, matching: find.text('2 ayat fokus')),
        findsOneWidget,
      );

      final Finder toggle = find.byKey(
        const ValueKey<String>('quran-focus-toggle-1:2'),
      );
      await tester.ensureVisible(toggle);
      await tester.pump();
      await tester.tap(toggle);
      await wait(tester, 600);
      await tester.scrollUntilVisible(
        focusCount,
        -300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump();
      expect(
        find.descendant(of: focusCount, matching: find.text('1 ayat fokus')),
        findsOneWidget,
      );
      expect(
        await realAsync(
          tester,
          () => store.focusVerseIds(<String>['1:2', '1:3']),
        ),
        <String>{'1:3'},
      );

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      await realAsync(tester, db.close);
    },
  );
}
