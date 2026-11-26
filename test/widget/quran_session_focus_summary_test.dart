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

  testWidgets('active session shows and updates the focus verse count', (
    WidgetTester tester,
  ) async {
    await tester.runAsync(() async {
      await store.setFocused('1:2', true);
      await store.setFocused('1:3', true);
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

    final Finder quick = find.byKey(
      const ValueKey<String>('quran-start-focus'),
    );
    await tester.ensureVisible(quick);
    await settleAsync(tester);
    await tester.tap(quick);
    await settleAsync(tester, dwell: const Duration(milliseconds: 1200));

    expect(find.text('Ayat 1 / 2'), findsOneWidget);
    final Finder focusCount = find.byKey(
      const ValueKey<String>('quran-session-focus-count'),
    );
    expect(focusCount, findsOneWidget);
    expect(
      find.descendant(of: focusCount, matching: find.text('2 ayat fokus')),
      findsOneWidget,
    );

    await tester.tap(
      find.byKey(const ValueKey<String>('quran-focus-toggle-1:2')),
    );
    await settleAsync(tester);

    expect(
      find.descendant(of: focusCount, matching: find.text('1 ayat fokus')),
      findsOneWidget,
    );
    expect(
      find.text('Ayat 1 / 2'),
      findsOneWidget,
      reason: 'daftar ayat sesi tidak berubah saat penanda fokus dihapus',
    );
  });
}
