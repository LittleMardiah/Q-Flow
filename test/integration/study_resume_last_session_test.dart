import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/study_repository_impl.dart';
import 'package:q_flow/presentation/pages/study/study_screen.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite/sqflite.dart';

import '../widget/db_test_utils.dart';

void main() {
  Future<void> wait(WidgetTester tester, int milliseconds) async {
    await tester.runAsync(
      () => Future<void>.delayed(Duration(milliseconds: milliseconds)),
    );
    await tester.pump();
  }

  Future<void> waitFor(WidgetTester tester, Finder finder) async {
    final DateTime deadline = DateTime.now().add(const Duration(seconds: 20));
    while (finder.evaluate().isEmpty && DateTime.now().isBefore(deadline)) {
      await wait(tester, 200);
    }
    expect(finder, findsWidgets);
  }

  Future<void> pumpStudy(WidgetTester tester, Database db) async {
    await pumpRealAsync(
      tester,
      MaterialApp(
        theme: QFlowTheme.light,
        home: Scaffold(body: StudyScreen(db: db)),
      ),
      dwell: const Duration(milliseconds: 700),
    );
    await waitFor(tester, find.text('Mau latihan apa sekarang?'));
  }

  testWidgets('resume card opens the exact last Quran verse', (
    WidgetTester tester,
  ) async {
    final Database db = await openTestDbAsync(tester);
    await realAsync(tester, () async {
      await StudyRepositoryImpl(db).recordSession(
        kind: 'quran',
        contentKey: '1:2',
        title: 'Al-Fatihah : 2',
        score: 3,
        surah: 'Al-Fatihah',
        ayah: 2,
        juz: 1,
      );
    });
    await pumpStudy(tester, db);

    final Finder resume = find.byKey(
      const ValueKey<String>('study-resume-1:2'),
    );
    await waitFor(tester, resume);
    expect(find.text('Lanjutkan Al-Fatihah : 2'), findsOneWidget);
    expect(find.text('Quran · Sangat Ingat'), findsOneWidget);

    await tester.ensureVisible(resume);
    await tester.tap(resume);
    await waitFor(tester, find.text('Ayat 1 / 1'));
    expect(find.text('Al-Fatihah : 2'), findsWidgets);

    await realAsync(tester, db.close);
  });

  testWidgets('resume card follows the newest session and opens Vocabulary', (
    WidgetTester tester,
  ) async {
    final Database db = await openTestDbAsync(tester);
    await realAsync(tester, () async {
      final StudyRepositoryImpl repo = StudyRepositoryImpl(db);
      await repo.recordSession(
        kind: 'quran',
        contentKey: '1:1',
        title: 'Al-Fatihah : 1',
        score: 2,
        surah: 'Al-Fatihah',
        ayah: 1,
        juz: 1,
      );
      await repo.recordSession(
        kind: 'vocabulary',
        contentKey: 'vocab-1',
        title: 'Belajar',
        score: 3,
      );
    });
    await pumpStudy(tester, db);

    final Finder resume = find.byKey(
      const ValueKey<String>('study-resume-vocab-1'),
    );
    await waitFor(tester, resume);
    expect(find.text('Lanjutkan Belajar'), findsOneWidget);
    expect(find.text('Vocabulary · Sangat Ingat'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('study-resume-1:1')),
      findsNothing,
    );

    await tester.ensureVisible(resume);
    await tester.tap(resume);
    await waitFor(tester, find.text('Kosakata Bahasa Arab'));
    expect(find.text('Belajar'), findsWidgets);

    await realAsync(tester, db.close);
  });
}
