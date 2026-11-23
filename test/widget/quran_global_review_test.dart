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

  testWidgets('setup shows and starts global needs-review across surahs', (
    WidgetTester tester,
  ) async {
    await realAsync(tester, () async {
      await store.setStatus('1:1', QuranMemoryStatus.needsReview);
      await store.setStatus('2:255', QuranMemoryStatus.needsReview);
      await store.setStatus('1:2', QuranMemoryStatus.memorized);
    });

    await pumpAsync(
      tester,
      MaterialApp(
        theme: QFlowTheme.light,
        home: Scaffold(
          body: QuranStudyFlow(
            db: db,
            settings: const SettingsModel(),
            repository: StudyRepositoryImpl(db),
            corpus: corpus,
            studyDecks: const <StudyDeckEntry>[],
            onBack: () {},
            onProgressChanged: () {},
          ),
        ),
      ),
      dwell: const Duration(milliseconds: 1200),
    );

    final Finder globalButton = find.byKey(
      const ValueKey<String>('quran-start-global-review'),
    );
    expect(globalButton, findsOneWidget);
    expect(find.text('Murojaah 2 ayat lintas surah'), findsOneWidget);

    await tester.ensureVisible(globalButton);
    await settleAsync(tester);
    await tester.tap(globalButton);
    await settleAsync(tester, dwell: const Duration(milliseconds: 900));

    expect(find.text('Ayat 1 / 2'), findsOneWidget);
    expect(find.text('Al-Fatihah : 1'), findsOneWidget);

    final Finder strongScore = find.text('Sangat Ingat');
    await tester.scrollUntilVisible(
      strongScore,
      240,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(strongScore);
    await settleAsync(tester, dwell: const Duration(milliseconds: 700));

    expect(find.text('Al-Baqarah : 255'), findsOneWidget);
  });
}
