import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/quran_memorization_store.dart';
import 'package:q_flow/presentation/pages/study/study_screen.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite/sqflite.dart';

import '../widget/db_test_utils.dart';

/// E2E: ketika seluruh id catatan/hafalan/fokus tidak cocok dengan korpus,
/// murojaah tidak dimulai, pesan panduan muncul, dan tidak ada sesi tertulis.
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

  /// ListView setup membangun anak secara lazy; gulir sambil menunggu agar
  /// tombol murojaah global yang berada di bawah ikut dibangun.
  Future<void> revealGlobal(WidgetTester tester, Finder finder) async {
    final DateTime deadline = DateTime.now().add(const Duration(seconds: 20));
    while (finder.evaluate().isEmpty && DateTime.now().isBefore(deadline)) {
      await wait(tester, 250);
      if (finder.evaluate().isEmpty &&
          find.byType(Scrollable).evaluate().isNotEmpty) {
        await tester.drag(find.byType(Scrollable).first, const Offset(0, -260));
        await tester.pump();
      }
    }
    expect(finder, findsOneWidget);
  }

  Future<void> dismissSnackBar(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 5));
    await tester.pump(const Duration(milliseconds: 600));
  }

  Future<void> tapAndExpectMessage(
    WidgetTester tester,
    Finder label,
    Finder button,
    String message,
  ) async {
    // Kembali ke tombol global setelah snackbar sebelumnya ditutup.
    if (find.byType(Scrollable).evaluate().isNotEmpty) {
      await tester.drag(find.byType(Scrollable).first, const Offset(0, 600));
      await tester.pump();
    }
    await revealGlobal(tester, label);
    await revealGlobal(tester, button);
    await tester.ensureVisible(button);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(button);

    final DateTime deadline = DateTime.now().add(const Duration(seconds: 8));
    while (find.text(message).evaluate().isEmpty &&
        DateTime.now().isBefore(deadline)) {
      await tester.pump(const Duration(milliseconds: 200));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 80)),
      );
    }

    expect(find.text(message), findsOneWidget);
    expect(find.textContaining('Ayat 1 /'), findsNothing);
    expect(find.text('Mulai Sesi Hafalan'), findsOneWidget);
    await dismissSnackBar(tester);
  }

  testWidgets('all cross-surah ids missing keep setup intact without writes', (
    WidgetTester tester,
  ) async {
    final Database db = await openTestDbAsync(tester);
    final QuranMemorizationStore store = QuranMemorizationStore(db);
    await realAsync(tester, () async {
      await store.setStatus('999:1', QuranMemoryStatus.memorized);
      await store.setNote('999:2', 'catatan id lama');
      await store.setFocused('999:3', true);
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

    await tapAndExpectMessage(
      tester,
      find.text('Murojaah 1 ayat terhafal lintas surah'),
      find.byKey(const ValueKey<String>('quran-start-global-memorized')),
      'Ayat terhafal tidak ditemukan di korpus.',
    );
    await tapAndExpectMessage(
      tester,
      find.text('Murojaah 1 ayat bercatatan lintas surah'),
      find.byKey(const ValueKey<String>('quran-start-global-notes')),
      'Ayat bercatatan tidak ditemukan di korpus.',
    );
    await tapAndExpectMessage(
      tester,
      find.text('Murojaah 1 ayat penting lintas surah'),
      find.byKey(const ValueKey<String>('quran-start-global-focus')),
      'Ayat penting tidak ditemukan di korpus.',
    );

    final List<Map<String, Object?>> rows = await realAsync(
      tester,
      () => db.query(
        'study_sessions',
        where: 'kind = ?',
        whereArgs: <Object?>['quran'],
      ),
    );
    expect(rows, isEmpty, reason: 'sesi kosong tidak boleh menulis progres');

    await realAsync(tester, db.close);
  });
}
