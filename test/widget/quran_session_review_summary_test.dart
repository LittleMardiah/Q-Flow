import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/quran_corpus_repository.dart';
import 'package:q_flow/data/repositories/quran_memorization_store.dart';
import 'package:q_flow/data/repositories/study_repository_impl.dart';
import 'package:q_flow/domain/entities/settings_model.dart';
import 'package:q_flow/presentation/pages/study/quran_study_flow.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'db_test_utils.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Database db;
  late QuranCorpusRepository corpus;
  late QuranMemorizationStore store;

  setUp(() async {
    db = await openTestDatabase();
    corpus = QuranCorpusRepository(db: db);
    await corpus.initialize();
    store = QuranMemorizationStore(db);
  });

  tearDown(() async {
    await db.close();
  });

  testWidgets('active session shows and updates the needs-review count', (
    WidgetTester tester,
  ) async {
    await tester.runAsync(() async {
      await store.setStatus('1:2', QuranMemoryStatus.needsReview);
      await store.setStatus('1:3', QuranMemoryStatus.needsReview);
      await store.setStatus('2:255', QuranMemoryStatus.needsReview);
    });

    await pumpAsync(
      tester,
      MaterialApp(
        theme: QFlowTheme.light,
        home: Scaffold(
          body: QuranStudyFlow(
            db: db,
            settings: const SettingsModel(),
            repository: null,
            corpus: corpus,
            studyDecks: const <StudyDeckEntry>[],
            onBack: () {},
            onProgressChanged: () {},
          ),
        ),
      ),
      dwell: const Duration(milliseconds: 1200),
    );

    final Finder start = find.text('Mulai Sesi Hafalan');
    await tester.scrollUntilVisible(
      start,
      280,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(start);
    await settleAsync(tester);
    await tester.tap(start);
    await settleAsync(tester, dwell: const Duration(milliseconds: 1200));

    expect(find.text('Ayat 1 / 7'), findsOneWidget);
    final Finder reviewCount = find.byKey(
      const ValueKey<String>('quran-session-review-count'),
    );
    expect(reviewCount, findsOneWidget);
    expect(
      find.descendant(of: reviewCount, matching: find.text('2')),
      findsOneWidget,
    );
    final semantics = tester.ensureSemantics();
    expect(
      find.bySemanticsLabel(
        RegExp(r'2 dari 7 ayat pada sesi ini perlu diulang'),
      ),
      findsOneWidget,
    );
    semantics.dispose();

    await tester.scrollUntilVisible(
      find.text('Masih Tidak Ingat'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await settleAsync(tester);
    await tester.tap(find.text('Masih Tidak Ingat'));
    await settleAsync(tester);

    await tester.scrollUntilVisible(
      reviewCount,
      -300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump();
    expect(
      find.descendant(of: reviewCount, matching: find.text('3')),
      findsOneWidget,
      reason: 'status ayat yang baru dinilai ikut memperbarui ringkasan',
    );
  });
}
