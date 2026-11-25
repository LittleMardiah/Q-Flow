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

  Future<void> pumpQuran(WidgetTester tester) async {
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
  }

  Future<void> startSession(WidgetTester tester) async {
    await tester.scrollUntilVisible(
      find.text('Mulai Sesi Hafalan'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await settleAsync(tester);
    await tester.tap(find.text('Mulai Sesi Hafalan'));
    await settleAsync(tester, dwell: const Duration(milliseconds: 1200));
  }

  testWidgets('active verse card shows saved memory status and note badge', (
    WidgetTester tester,
  ) async {
    await tester.runAsync(() async {
      await store.setStatus('1:1', QuranMemoryStatus.memorized);
      await store.setNote('1:1', 'perhatikan mad di akhir');
    });

    await pumpQuran(tester);
    await startSession(tester);

    expect(find.text('Al-Fatihah : 1'), findsOneWidget);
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
    await settleAsync(tester);
    expect(find.text('Mode Hafalan: ON'), findsOneWidget);
    expect(find.text('Status: Terhafal'), findsOneWidget);
    expect(find.text('Catatan tersimpan'), findsOneWidget);
  });

  testWidgets('unrated verse is labelled and has no note badge', (
    WidgetTester tester,
  ) async {
    await pumpQuran(tester);
    await startSession(tester);

    expect(find.text('Status: Belum dinilai'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('quran-note-badge')),
      findsNothing,
    );
    expect(find.text('Mode Hafalan: OFF'), findsOneWidget);
  });
}
