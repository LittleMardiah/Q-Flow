import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/audio/qari_audio_service.dart';
import 'package:q_flow/data/corpus/tajwid_catalog.dart';
import 'package:q_flow/data/repositories/quran_corpus_repository.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/domain/entities/settings_model.dart';
import 'package:q_flow/presentation/pages/study/tajwid_study_flow.dart';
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
  late _CountingAudio audio;

  setUp(() async {
    db = await openTestDatabase();
    corpus = QuranCorpusRepository(db: db);
    await corpus.initialize();
    audio = _CountingAudio();
  });

  tearDown(() async {
    audio.dispose();
    await db.close();
  });

  testWidgets(
    'law filter navigates sequential matching verses and stops audio',
    (WidgetTester tester) async {
      final List<QuranVerse> surahVerses = (await tester.runAsync(
        () => corpus.versesFor(juz: 1, surah: 'Al-Baqarah'),
      ))!;
      final Set<String> annotatedIds = TajwidCatalog.items
          .map((TajwidItem item) => item.verseId)
          .toSet();
      final List<QuranVerse> annotatedVerses = surahVerses
          .where((QuranVerse verse) => annotatedIds.contains(verse.id))
          .toList();
      final List<QuranVerse> matching = annotatedVerses
          .where(
            (QuranVerse verse) =>
                TajwidCatalog.lawsForVerse(verse.id).contains('Ikhfa'),
          )
          .toList();
      expect(matching.length, greaterThan(1));

      await pumpAsync(
        tester,
        MaterialApp(
          theme: QFlowTheme.light,
          home: Scaffold(
            body: TajwidStudyFlow(
              db: db,
              settings: const SettingsModel(),
              corpus: corpus,
              audioService: audio,
              onBack: () {},
            ),
          ),
        ),
        dwell: const Duration(milliseconds: 1800),
      );

      await tester.tap(find.byType(DropdownButton<String>).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Al-Baqarah').last);
      await tester.pumpAndSettle();

      final Finder filter = find.byKey(
        const ValueKey<String>('tajwid-law-filter'),
      );
      await tester.ensureVisible(filter);
      await tester.tap(filter);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ikhfa').last);
      await tester.pumpAndSettle();

      expect(
        find.text('${matching.length} ayat cocok · Ikhfa'),
        findsOneWidget,
      );
      final Finder previous = find.byKey(
        const ValueKey<String>('tajwid-law-previous'),
      );
      final Finder next = find.byKey(const ValueKey<String>('tajwid-law-next'));
      await tester.ensureVisible(next);
      expect(previous, findsOneWidget);
      expect(next, findsOneWidget);
      expect(find.text('Ayat 1 / ${matching.length} · Ikhfa'), findsOneWidget);
      expect(
        tester.widget<OutlinedButton>(previous).onPressed,
        isNull,
        reason: 'ayat pertama tidak punya ayat sebelumnya di dalam filter',
      );
      expect(find.textContaining(matching[0].reference), findsWidgets);

      final int stopsBefore = audio.stops;
      await tester.tap(next);
      await tester.pumpAndSettle();

      expect(audio.stops, greaterThan(stopsBefore));
      expect(find.text('Ayat 2 / ${matching.length} · Ikhfa'), findsOneWidget);
      expect(find.textContaining(matching[1].reference), findsWidgets);
      expect(tester.widget<OutlinedButton>(previous).onPressed, isNotNull);

      await tester.tap(previous);
      await tester.pumpAndSettle();
      expect(find.text('Ayat 1 / ${matching.length} · Ikhfa'), findsOneWidget);
      expect(find.textContaining(matching[0].reference), findsWidgets);
    },
  );
}
