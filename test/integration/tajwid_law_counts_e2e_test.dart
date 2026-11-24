import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/presentation/pages/study/study_screen.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite/sqflite.dart';

import '../widget/db_test_utils.dart';

/// E2E: kartu ayat Tajwid dari hub Study merangkum seluruh hukum terdeteksi
/// beserta jumlah segmen, lalu menyembunyikannya saat Mode Tes aktif.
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

  testWidgets('detected law segments show on the verse and hide in test mode', (
    WidgetTester tester,
  ) async {
    final Database db = await openTestDbAsync(tester);
    await pumpRealAsync(
      tester,
      MaterialApp(
        theme: QFlowTheme.light,
        home: Scaffold(body: StudyScreen(db: db)),
      ),
      dwell: const Duration(milliseconds: 900),
    );
    await wait(tester, 500);

    await tester.tap(find.text('Tajwid'));
    final Finder filter = find.byKey(
      const ValueKey<String>('tajwid-law-filter'),
    );
    await waitFor(tester, filter);
    await wait(tester, 600);

    await tester.tap(find.byType(DropdownButton<String>).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Al-Baqarah').last);
    await wait(tester, 700);

    await tester.ensureVisible(filter);
    await tester.tap(filter);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ikhfa').last);
    await wait(tester, 400);

    final Finder title = find.byKey(
      const ValueKey<String>('tajwid-law-counts-title'),
    );
    await tester.scrollUntilVisible(
      title,
      220,
      scrollable: find.byType(Scrollable).first,
    );
    expect(title, findsOneWidget);
    expect(find.text('Ikhfa · 1 segmen'), findsOneWidget);
    expect(find.text('Ghunnah · 1 segmen'), findsOneWidget);
    expect(find.text('Qalqalah · 1 segmen'), findsOneWidget);

    final Finder testSwitch = find.byType(Switch);
    await tester.scrollUntilVisible(
      testSwitch,
      -220,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(testSwitch);
    await tester.pumpAndSettle();
    expect(find.text('MODE TES'), findsOneWidget);
    expect(title, findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await realAsync(tester, db.close);
  });
}
