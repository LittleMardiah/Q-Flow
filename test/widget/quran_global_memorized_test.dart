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

  testWidgets('global memorized action starts a cross-surah session safely', (
    WidgetTester tester,
  ) async {
    await tester.runAsync(() async {
      await store.setStatus('2:255', QuranMemoryStatus.memorized);
      await store.setStatus('1:1', QuranMemoryStatus.memorized);
      await store.setStatus('1:2', QuranMemoryStatus.needsReview);
      await store.setStatus('999:1', QuranMemoryStatus.memorized);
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
            audioService: audio,
            studyDecks: const <StudyDeckEntry>[],
            onBack: () {},
            onProgressChanged: () {},
          ),
        ),
      ),
      dwell: const Duration(milliseconds: 1400),
    );

    final Finder action = find.byKey(
      const ValueKey<String>('quran-start-global-memorized'),
    );
    expect(action, findsOneWidget);
    expect(find.text('Murojaah 3 ayat terhafal lintas surah'), findsOneWidget);

    await tester.ensureVisible(action);
    await tester.tap(action);
    await settleAsync(tester);

    expect(audio.stops, greaterThan(0));
    expect(find.text('Ayat 1 / 2'), findsOneWidget);
    expect(find.text('Al-Fatihah : 1'), findsOneWidget);
    expect(
      find.text('1 ayat terhafal tidak ditemukan di korpus dan dilewati.'),
      findsOneWidget,
    );
    expect(find.text('Latihan Aktif: OFF'), findsOneWidget);
  });
}
