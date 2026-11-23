import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/quran_memorization_store.dart';
import 'package:q_flow/data/repositories/study_repository_impl.dart';
import 'package:q_flow/presentation/pages/study/study_screen.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite/sqflite.dart';

import '../widget/db_test_utils.dart';

/// E2E: kartu item lemah membuka ayat yang tepat di Deck Quran, bukan hanya
/// kembali ke layar setup.
void main() {
  Future<void> wait(WidgetTester tester, int milliseconds) async {
    await tester.runAsync(
      () => Future<void>.delayed(Duration(milliseconds: milliseconds)),
    );
    await tester.pump();
  }

  testWidgets('weak Quran item deep-links to its verse session', (
    WidgetTester tester,
  ) async {
    final Database db = await openTestDbAsync(tester);
    await realAsync(tester, () async {
      final StudyRepositoryImpl repo = StudyRepositoryImpl(db);
      await repo.ensureSchema();
      await repo.recordSession(
        kind: 'quran',
        contentKey: '1:1',
        title: 'Al-Fatihah : 1',
        score: 1,
        surah: 'Al-Fatihah',
        ayah: 1,
        juz: 1,
      );
      await QuranMemorizationStore(db)
          .setStatus('1:1', QuranMemoryStatus.needsReview);
    });

    await pumpRealAsync(
      tester,
      MaterialApp(
        theme: QFlowTheme.light,
        home: Scaffold(body: StudyScreen(db: db)),
      ),
      dwell: const Duration(milliseconds: 1000),
    );
    await wait(tester, 500);

    final Finder weakMarker = find.text('PERLU DIULANG');
    final DateTime hubDeadline = DateTime.now().add(
      const Duration(seconds: 10),
    );
    while (weakMarker.evaluate().isEmpty &&
        DateTime.now().isBefore(hubDeadline)) {
      await wait(tester, 250);
    }
    await tester.scrollUntilVisible(
      weakMarker,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    final Finder weakCard = find.byKey(
      const ValueKey<String>('study-weak-1:1'),
    );
    await tester.scrollUntilVisible(
      weakCard,
      100,
      scrollable: find.byType(Scrollable).first,
    );
    expect(weakCard, findsOneWidget);
    await tester.ensureVisible(weakCard);
    await wait(tester, 100);
    await tester.tap(weakCard);
    await wait(tester, 300);

    // Full-suite berjalan paralel; beri ruang untuk inisialisasi korpus 6.236
    // ayat pada mesin uji yang sedang sibuk tanpa mengendurkan asersi.
    final DateTime deadline = DateTime.now().add(const Duration(seconds: 30));
    while (find.text('Ayat 1 / 1').evaluate().isEmpty &&
        DateTime.now().isBefore(deadline)) {
      await wait(tester, 300);
    }

    expect(find.text('Ayat 1 / 1'), findsOneWidget);
    expect(find.text('Status: Perlu diulang'), findsOneWidget);
    expect(find.text('Al-Fatihah : 1'), findsWidgets);

    await realAsync(tester, db.close);
  });
}
