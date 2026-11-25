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

  testWidgets('active surah summary counts saved notes', (
    WidgetTester tester,
  ) async {
    await tester.runAsync(() async {
      await store.setStatus('1:1', QuranMemoryStatus.memorized);
      await store.setNote('1:1', 'perhatikan mad di akhir');
      await store.setNote('1:2', 'latih panjang dua harakat');
      await store.setNote('1:3', '');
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
      dwell: const Duration(milliseconds: 1400),
    );
    await settleAsync(tester);

    expect(
      find.byKey(const ValueKey<String>('quran-surah-summary')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('quran-surah-summary-notes')),
      findsOneWidget,
    );
    expect(find.text('2 ayat memiliki catatan tersimpan'), findsOneWidget);
    expect(find.text('1 terhafal · 0 perlu diulang · 0 fokus'), findsOneWidget);
    expect(
      find.text('Mulai dari 0 ayat perlu diulang.'),
      findsNothing,
      reason: 'tidak ada status review pada surah ini',
    );
  });
}
