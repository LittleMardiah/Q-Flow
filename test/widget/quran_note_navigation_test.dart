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

  testWidgets('jumps to the next noted verse and resets reveal state', (
    WidgetTester tester,
  ) async {
    await tester.runAsync(() async {
      await store.setNote('1:1', 'catatan 1');
      await store.setNote('1:3', 'catatan 3');
      await store.setNote('1:5', 'catatan 5');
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

    final Finder startNotes = find.byKey(
      const ValueKey<String>('quran-start-notes'),
    );
    await tester.ensureVisible(startNotes);
    await tester.tap(startNotes);
    await settleAsync(tester);
    expect(find.text('Ayat 1 / 3'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('quran-recall-toggle')));
    await tester.pumpAndSettle();
    expect(find.text('Latihan Aktif: Sebagian'), findsOneWidget);
    await tester.tap(
      find.byKey(const ValueKey<String>('quran-recall-reveal-reset')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Sembunyikan lagi'), findsOneWidget);

    final Finder nextNote = find.byKey(
      const ValueKey<String>('quran-jump-next-note'),
    );
    expect(nextNote, findsOneWidget);
    await tester.ensureVisible(nextNote);
    await tester.tap(nextNote);
    await settleAsync(tester);

    expect(find.text('Ayat 2 / 3'), findsOneWidget);
    expect(find.text('Al-Fatihah : 3'), findsOneWidget);
    expect(find.text('catatan 3'), findsOneWidget);
    expect(find.text('Sembunyikan lagi'), findsNothing);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey<String>('quran-recall-reveal-reset')),
        matching: find.textContaining('Intip '),
      ),
      findsOneWidget,
    );
    expect(audio.stops, greaterThan(0));
  });
}
