import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/audio/qari_audio_service.dart';
import 'package:q_flow/data/repositories/quran_corpus_repository.dart';
import 'package:q_flow/data/repositories/quran_memorization_store.dart';
import 'package:q_flow/data/repositories/study_repository_impl.dart';
import 'package:q_flow/domain/entities/settings_model.dart';
import 'package:q_flow/presentation/pages/study/quran_study_flow.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'db_test_utils.dart';

class _CountingAudio extends QariAudioService {
  int stops = 0;

  @override
  Future<void> stop() async {
    stops++;
    await super.stop();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Database db;
  late QuranCorpusRepository corpus;
  late QuranMemorizationStore store;
  late _CountingAudio audio;

  setUp(() async {
    db = await openTestDatabase();
    corpus = QuranCorpusRepository(db: db);
    await corpus.initialize();
    store = QuranMemorizationStore(db);
    audio = _CountingAudio();
  });

  tearDown(() async {
    audio.dispose();
    await db.close();
  });

  Future<void> pumpQuran(
    WidgetTester tester, {
    StudyRepositoryImpl? repository,
  }) async {
    await pumpAsync(
      tester,
      MaterialApp(
        theme: QFlowTheme.light,
        home: Scaffold(
          body: QuranStudyFlow(
            db: db,
            settings: const SettingsModel(),
            repository: repository ?? StudyRepositoryImpl(db),
            corpus: corpus,
            audioService: audio,
            studyDecks: const <StudyDeckEntry>[],
            onBack: () {},
            onProgressChanged: () {},
          ),
        ),
      ),
      dwell: const Duration(milliseconds: 1400),
    );
  }

  Future<void> startSession(WidgetTester tester) async {
    final Finder start = find.text('Mulai Sesi Hafalan');
    if (start.evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        start,
        280,
        scrollable: find.byType(Scrollable).first,
      );
    }
    await tester.ensureVisible(start);
    await settleAsync(tester);
    await tester.tap(start);
    await settleAsync(tester, dwell: const Duration(milliseconds: 1200));
  }

  testWidgets('jumps to the next memorized verse and resets reveal state', (
    WidgetTester tester,
  ) async {
    await tester.runAsync(() async {
      await store.setStatus('1:2', QuranMemoryStatus.memorized);
      await store.setStatus('1:3', QuranMemoryStatus.needsReview);
      await store.setNote('1:2', 'catatan dua');
    });

    final StudyRepositoryImpl repository = StudyRepositoryImpl(db);
    await tester.runAsync(repository.ensureSchema);
    await pumpQuran(tester, repository: repository);
    await startSession(tester);
    expect(find.text('Ayat 1 / 7'), findsOneWidget);

    final Finder memorizedJump = find.byKey(
      const ValueKey<String>('quran-jump-next-memorized'),
    );
    expect(memorizedJump, findsOneWidget);
    expect(find.byTooltip('Lompat ke ayat 2: sudah terhafal'), findsOneWidget);

    await tester.tap(find.text('Mode Hafalan: OFF'));
    await settleAsync(tester);
    await tester.tap(find.textContaining('Ayat disembunyikan'));
    await settleAsync(tester);
    expect(
      find.textContaining('Ayat disembunyikan · ketuk untuk mengintip'),
      findsNothing,
    );

    await tester.tap(
      find.byKey(const ValueKey<String>('quran-translation-toggle')),
    );
    await settleAsync(tester);
    await tester.tap(find.text('Intip terjemahan'));
    await settleAsync(tester);
    expect(find.text('Sembunyikan terjemahan'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('quran-recall-toggle')));
    await settleAsync(tester);
    await tester.tap(
      find.byKey(const ValueKey<String>('quran-recall-reveal-reset')),
    );
    await settleAsync(tester);
    expect(find.text('Sembunyikan lagi'), findsOneWidget);

    final int stopsBefore = audio.stops;
    await tester.tap(memorizedJump);
    await settleAsync(tester);

    expect(find.text('Ayat 2 / 7'), findsOneWidget);
    expect(find.text('Al-Fatihah : 2'), findsOneWidget);
    expect(audio.stops, greaterThan(stopsBefore));
    expect(
      find.textContaining('Ayat disembunyikan · ketuk untuk mengintip'),
      findsOneWidget,
    );
    expect(find.text('Intip terjemahan'), findsOneWidget);
    expect(find.text('Sembunyikan terjemahan'), findsNothing);
    expect(find.text('Sembunyikan lagi'), findsNothing);

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey<String>('quran-note-field-1:2')),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    final TextField note = tester.widget<TextField>(
      find.byKey(const ValueKey<String>('quran-note-field-1:2')),
    );
    expect(note.controller?.text, 'catatan dua');

    final List<Map<String, Object?>> rows =
        await tester.runAsync(
          () => db.query(
            'study_sessions',
            where: 'kind = ?',
            whereArgs: <Object?>['quran'],
          ),
        ) ??
        <Map<String, Object?>>[];
    expect(rows, isEmpty, reason: 'ayat yang dilewati tidak boleh dinilai');
  });

  testWidgets('does not duplicate a priority jump with the same target', (
    WidgetTester tester,
  ) async {
    await tester.runAsync(() async {
      await store.setStatus('1:2', QuranMemoryStatus.memorized);
      await store.setFocused('1:2', true);
    });

    await pumpQuran(tester);
    await startSession(tester);

    expect(
      find.byKey(const ValueKey<String>('quran-jump-priority')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('quran-jump-next-memorized')),
      findsNothing,
      reason: 'target ayat 2 sudah ditangani tombol lompat prioritas',
    );
    expect(find.byTooltip('Lompat ke ayat 2: Fokus'), findsOneWidget);
  });
}
