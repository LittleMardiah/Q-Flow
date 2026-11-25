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

  Future<void> pumpFlow(WidgetTester tester) async {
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
  }

  Future<void> startMemorized(WidgetTester tester) async {
    final Finder start = find.byKey(
      const ValueKey<String>('quran-start-memorized'),
    );
    await tester.ensureVisible(start);
    await tester.tap(start);
    await settleAsync(tester);
  }

  testWidgets('jumps back to the first memorized verse and resets reveal', (
    WidgetTester tester,
  ) async {
    await tester.runAsync(() async {
      await store.setStatus('1:1', QuranMemoryStatus.memorized);
      await store.setStatus('1:2', QuranMemoryStatus.memorized);
      await store.setStatus('1:3', QuranMemoryStatus.memorized);
    });
    await pumpFlow(tester);
    await startMemorized(tester);
    expect(find.text('Ayat 1 / 3'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('quran-recall-toggle')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey<String>('quran-recall-reveal-reset')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Sembunyikan lagi'), findsOneWidget);

    final Finder nextMemorized = find.byKey(
      const ValueKey<String>('quran-jump-next-memorized'),
    );
    await tester.ensureVisible(nextMemorized);
    await tester.tap(nextMemorized);
    await settleAsync(tester);
    expect(find.text('Ayat 2 / 3'), findsOneWidget);

    final int stopsBefore = audio.stops;
    final Finder firstMemorized = find.byKey(
      const ValueKey<String>('quran-jump-first-memorized'),
    );
    expect(firstMemorized, findsOneWidget);
    expect(
      find.byTooltip('Lompat ke ayat 1: Terhafal pertama'),
      findsOneWidget,
    );
    await tester.ensureVisible(firstMemorized);
    await tester.tap(firstMemorized);
    await settleAsync(tester);

    expect(find.text('Ayat 1 / 3'), findsOneWidget);
    expect(find.text('Al-Fatihah : 1'), findsOneWidget);
    expect(find.text('Sembunyikan lagi'), findsNothing);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey<String>('quran-recall-reveal-reset')),
        matching: find.textContaining('Intip '),
      ),
      findsOneWidget,
    );
    expect(audio.stops, greaterThan(stopsBefore));
  });

  testWidgets('first-memorized jump is hidden when first-priority matches', (
    WidgetTester tester,
  ) async {
    await tester.runAsync(() async {
      await store.setStatus('1:1', QuranMemoryStatus.memorized);
      await store.setFocused('1:1', true);
      await store.setStatus('1:2', QuranMemoryStatus.memorized);
    });
    await pumpFlow(tester);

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
    await settleAsync(tester);
    expect(find.text('Ayat 1 / 7'), findsOneWidget);

    final Finder nextMemorized = find.byKey(
      const ValueKey<String>('quran-jump-next-memorized'),
    );
    await tester.ensureVisible(nextMemorized);
    await tester.tap(nextMemorized);
    await settleAsync(tester);
    expect(find.text('Ayat 2 / 7'), findsOneWidget);

    expect(
      find.byKey(const ValueKey<String>('quran-jump-first-priority')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('quran-jump-first-memorized')),
      findsNothing,
      reason: 'target yang sama tidak boleh mendapat kontrol ganda',
    );
  });
}
