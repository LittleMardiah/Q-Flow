import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/quran_memorization_store.dart';
import 'package:q_flow/presentation/pages/study/study_screen.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite/sqflite.dart';

import '../widget/db_test_utils.dart';

/// E2E: aksi murojaah ayat bercatatan membaca catatan SQLite surah aktif,
/// melewati ayat tanpa catatan, dan menyimpan evaluasi sebagai progres Quran.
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

  testWidgets('note-only murojaah skips un-noted verses and records progress', (
    WidgetTester tester,
  ) async {
    final Database db = await openTestDbAsync(tester);
    final QuranMemorizationStore store = QuranMemorizationStore(db);
    await realAsync(tester, () async {
      await store.setNote('1:1', 'perhatikan mad di akhir');
      await store.setNote('1:3', 'waqaf di akhir ayat');
      await store.setNote('2:255', 'ayat kursi');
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

    final Finder action = find.byKey(
      const ValueKey<String>('quran-start-notes'),
    );
    await waitFor(tester, action);
    expect(find.text('Murojaah 2 ayat bercatatan'), findsOneWidget);
    await tester.ensureVisible(action);
    await tester.tap(action);
    await waitFor(tester, find.text('Ayat 1 / 2'));
    expect(find.text('Al-Fatihah : 1'), findsOneWidget);

    final Finder strongScore = find.widgetWithText(
      OutlinedButton,
      'Sangat Ingat',
    );
    await tester.scrollUntilVisible(
      strongScore,
      240,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(strongScore);
    await tester.pump();
    expect(tester.widget<OutlinedButton>(strongScore).onPressed, isNotNull);
    await tester.tap(strongScore);
    await wait(tester, 800);
    // Penilaian tidak mereset scroll; kembali ke atas agar label posisi baru
    // dibangun kembali oleh ListView sebelum diperiksa.
    await tester.drag(find.byType(ListView), const Offset(0, 2000));
    await wait(tester, 300);
    await waitFor(tester, find.text('Ayat 2 / 2'));
    expect(find.text('Al-Fatihah : 3'), findsOneWidget);

    final List<Map<String, Object?>> rows = await realAsync(
      tester,
      () => db.query(
        'study_sessions',
        where: 'kind = ?',
        whereArgs: <Object?>['quran'],
        orderBy: 'created_at_unix ASC, rowid ASC',
      ),
    );
    expect(rows, hasLength(1));
    expect(rows.single['content_key'], '1:1');

    await realAsync(tester, db.close);
  });
}
