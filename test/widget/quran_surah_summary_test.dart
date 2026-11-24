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
      dwell: const Duration(milliseconds: 1400),
    );
  }

  testWidgets('setup summarises memorized, review, and focus for the surah', (
    WidgetTester tester,
  ) async {
    await tester.runAsync(() async {
      await store.setStatus('1:1', QuranMemoryStatus.memorized);
      await store.setStatus('1:2', QuranMemoryStatus.memorized);
      await store.setStatus('1:3', QuranMemoryStatus.needsReview);
      await store.setFocused('1:4', true);
      await store.setFocused('1:1', true);
    });

    await pumpQuran(tester);

    final Finder summary = find.byKey(
      const ValueKey<String>('quran-surah-summary'),
    );
    expect(summary, findsOneWidget);
    expect(find.text('Ringkasan surah aktif'), findsOneWidget);
    expect(find.text('Al-Fatihah · 7 ayat'), findsOneWidget);
    expect(find.text('2 terhafal · 1 perlu diulang · 2 fokus'), findsOneWidget);
    expect(
      find.text('Mulai dari 1 ayat perlu diulang, lalu 2 ayat fokus.'),
      findsOneWidget,
    );

    Finder stat(String name) =>
        find.byKey(ValueKey<String>('quran-surah-summary-$name'));
    expect(
      find.descendant(of: stat('memorized'), matching: find.text('2')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: stat('review'), matching: find.text('1')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: stat('focus'), matching: find.text('2')),
      findsOneWidget,
    );
    expect(find.text('Terhafal'), findsOneWidget);
    expect(find.text('Fokus'), findsOneWidget);

    // Ringkasan tidak menggantikan kontrol setup yang sudah ada.
    await tester.scrollUntilVisible(
      find.text('Mulai Sesi Hafalan'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Mulai Sesi Hafalan'), findsOneWidget);
    expect(find.text('Hanya ayat perlu diulang'), findsOneWidget);
  });

  testWidgets('surah without marks shows a zero summary and a planning hint', (
    WidgetTester tester,
  ) async {
    await pumpQuran(tester);

    expect(
      find.byKey(const ValueKey<String>('quran-surah-summary')),
      findsOneWidget,
    );
    expect(find.text('Al-Fatihah · 7 ayat'), findsOneWidget);
    expect(find.text('0 terhafal · 0 perlu diulang · 0 fokus'), findsOneWidget);
    expect(
      find.text(
        'Belum ada status pada surah ini. Evaluasi sesi akan mengisi '
        'ringkasan.',
      ),
      findsOneWidget,
    );
    final Finder stat = find.byKey(
      const ValueKey<String>('quran-surah-summary-review'),
    );
    expect(find.descendant(of: stat, matching: find.text('0')), findsOneWidget);
  });
}
