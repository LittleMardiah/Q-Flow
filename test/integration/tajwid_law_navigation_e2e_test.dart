import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/presentation/pages/study/study_screen.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite/sqflite.dart';

import '../widget/db_test_utils.dart';

/// E2E: filter hukum Tajwid aktif menyediakan navigasi ayat berikutnya/
/// sebelumnya dari hub Study, tanpa menggulir daftar panjang atau memutar
/// ulang ayat pertama.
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

  Future<void> revealAndTap(WidgetTester tester, Finder target) async {
    await tester.ensureVisible(target);
    await tester.pump();
    await tester.tap(target);
    await tester.pump();
  }

  testWidgets(
    'filtered law navigation walks matching verses in the real deck',
    (WidgetTester tester) async {
      final Database db = await openTestDbAsync(tester);

      await pumpRealAsync(
        tester,
        MaterialApp(
          theme: QFlowTheme.light,
          home: Scaffold(body: StudyScreen(db: db)),
        ),
        dwell: const Duration(milliseconds: 900),
      );
      await waitFor(tester, find.text('Tajwid'));
      await tester.ensureVisible(find.text('Tajwid'));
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
      await revealAndTap(tester, filter);
      await wait(tester, 250);
      await tester.tap(find.text('Ikhfa').last);
      await wait(tester, 400);

      final Finder next = find.byKey(const ValueKey<String>('tajwid-law-next'));
      final Finder position = find.byKey(
        const ValueKey<String>('tajwid-law-position'),
      );
      final Finder reference = find.byKey(
        const ValueKey<String>('tajwid-active-reference'),
      );
      await waitFor(tester, next);
      await tester.ensureVisible(next);

      final String firstPosition = tester.widget<Text>(position).data!;
      final String firstReference = tester.widget<Text>(reference).data!;
      expect(firstPosition, startsWith('Ayat 1 / '));
      expect(firstPosition, endsWith(' · Ikhfa'));

      await revealAndTap(tester, next);
      await wait(tester, 300);

      final String secondPosition = tester.widget<Text>(position).data!;
      final String secondReference = tester.widget<Text>(reference).data!;
      expect(secondPosition, startsWith('Ayat 2 / '));
      expect(secondPosition, endsWith(' · Ikhfa'));
      expect(secondReference, isNot(firstReference));

      final Finder previous = find.byKey(
        const ValueKey<String>('tajwid-law-previous'),
      );
      await revealAndTap(tester, previous);
      await wait(tester, 300);
      expect(tester.widget<Text>(reference).data, firstReference);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      await realAsync(tester, db.close);
    },
  );
}
