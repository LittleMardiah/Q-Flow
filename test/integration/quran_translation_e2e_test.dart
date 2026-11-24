import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/presentation/pages/study/study_screen.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite/sqflite.dart';

import '../widget/db_test_utils.dart';

/// E2E: terjemahan dapat disembunyikan dari setup, lalu diintip per ayat atau
/// ditampilkan lagi lewat toggle sesi tanpa mengubah teks Arab.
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

  testWidgets('translation can be hidden in setup and peeked in session', (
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
    await waitFor(tester, find.text('Deck Quran'));
    await tester.ensureVisible(find.text('Deck Quran'));
    await tester.tap(find.text('Deck Quran'));

    final Finder setupToggle = find.byKey(
      const ValueKey<String>('quran-translation-setup'),
    );
    await waitFor(tester, setupToggle);
    await tester.scrollUntilVisible(
      setupToggle,
      240,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(setupToggle);
    await wait(tester, 250);
    await tester.tap(setupToggle);
    await wait(tester, 250);

    final Finder start = find.text('Mulai Sesi Hafalan');
    await waitFor(tester, start);
    await tester.ensureVisible(start);
    await tester.tap(start);
    await waitFor(tester, find.text('Al-Fatihah : 1'));

    const String translation =
        'Dengan nama Allah Yang Maha Pengasih, Maha Penyayang';
    expect(find.text(translation), findsNothing);
    final Finder peek = find.text('Intip terjemahan');
    await waitFor(tester, peek);
    expect(find.text('Terjemahan: OFF'), findsOneWidget);
    await tester.ensureVisible(peek);
    await tester.tap(peek);
    await wait(tester, 250);
    expect(find.text(translation), findsOneWidget);

    final Finder sessionToggle = find.byKey(
      const ValueKey<String>('quran-translation-toggle'),
    );
    await tester.scrollUntilVisible(
      sessionToggle,
      -300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(sessionToggle);
    await wait(tester, 250);
    expect(find.text('Terjemahan: ON'), findsOneWidget);
    expect(find.text(translation), findsOneWidget);

    await realAsync(tester, db.close);
  });
}
