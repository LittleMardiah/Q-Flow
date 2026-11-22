import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/quran_corpus_repository.dart';
import 'package:q_flow/data/repositories/quran_memorization_store.dart';
import 'package:q_flow/data/repositories/study_repository_impl.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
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
      dwell: const Duration(milliseconds: 900),
    );
  }

  Future<void> startSession(WidgetTester tester) async {
    await tester.ensureVisible(find.text('Mulai Sesi Hafalan'));
    await settleAsync(tester);
    await tester.tap(find.text('Mulai Sesi Hafalan'));
    await settleAsync(tester);
  }

  testWidgets('memorize mode hides the ayah and reveals on tap', (
    WidgetTester tester,
  ) async {
    await pumpQuran(tester);
    await startSession(tester);

    expect(find.text('Al-Fatihah : 1'), findsOneWidget);
    expect(find.text('Mode Hafalan: OFF'), findsOneWidget);

    await tester.tap(find.text('Mode Hafalan: OFF'));
    await settleAsync(tester);
    expect(find.text('Mode Hafalan: ON'), findsOneWidget);
    expect(
      find.textContaining('Ayat disembunyikan · ketuk untuk mengintip'),
      findsOneWidget,
    );

    await tester.tap(find.textContaining('Ayat disembunyikan'));
    await settleAsync(tester);
    expect(
      find.textContaining('Ayat disembunyikan · ketuk untuk mengintip'),
      findsNothing,
    );
  });

  testWidgets('scoring saves status and review-only filter replays it', (
    WidgetTester tester,
  ) async {
    final List<QuranVerse> verses = (await tester.runAsync(
      () =>
          corpus.versesFor(juz: 1, surah: 'Al-Fatihah', fromAyah: 2, toAyah: 2),
    ))!;
    expect(verses, hasLength(1));
    final String verseId = verses.first.id;
    await tester.runAsync(
      () => store.setStatus(verseId, QuranMemoryStatus.needsReview),
    );

    await pumpQuran(tester);
    expect(
      find.textContaining('1 ayat pada surah ini bertanda perlu diulang'),
      findsOneWidget,
    );

    await tester.ensureVisible(find.text('Hanya ayat perlu diulang'));
    await settleAsync(tester);
    await tester.tap(find.text('Hanya ayat perlu diulang'));
    await settleAsync(tester);
    expect(find.text('Hanya ayat perlu diulang'), findsOneWidget);

    await startSession(tester);
    expect(find.text('Al-Fatihah : 2'), findsOneWidget);
    expect(find.text('Ayat 1 / 1'), findsOneWidget);
    expect(find.text('Status: Perlu diulang'), findsOneWidget);

    await tester.tap(find.text('Sangat Ingat'));
    await settleAsync(tester);

    expect(find.text('Sesi selesai'), findsOneWidget);
    expect(
      find.textContaining('Tersimpan di perangkat: 1 bertanda hafal'),
      findsOneWidget,
    );
    final Map<String, QuranMemoryStatus>? saved = await tester.runAsync(
      () => store.statusesFor(<String>[verseId]),
    );
    expect(saved, <String, Object>{verseId: QuranMemoryStatus.memorized});
  });
}
