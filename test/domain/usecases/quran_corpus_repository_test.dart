import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/corpus/qflow_corpus.dart';
import 'package:q_flow/data/corpus/tajwid_catalog.dart';
import 'package:q_flow/data/corpus/tajwid_study_data.dart';
import 'package:q_flow/data/repositories/quran_corpus_repository.dart';
import 'package:q_flow/data/repositories/study_repository_impl.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../widget/db_test_utils.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Database db;

  setUp(() async {
    db = await openTestDatabase();
  });

  tearDown(() async {
    await db.close();
  });

  test(
    'loads 114 surah, 6236 ayahs, and 30 juz from the bundled asset',
    () async {
      final repo = QuranCorpusRepository(db: db);
      await repo.initialize();

      expect(repo.error, isNull);
      expect(repo.hasFullCorpus, isTrue);
      expect(await repo.totalVerses(), 6236);
      expect(await repo.juzOptions(), List<int>.generate(30, (i) => i + 1));

      final List<Map<String, Object?>> juzRows = await db.rawQuery(
        'SELECT juz, COUNT(*) AS c FROM quran_ayahs GROUP BY juz ORDER BY juz',
      );
      expect(
        juzRows.map((row) => (row['c'] as num).toInt()),
        QuranCorpusRepository.expectedJuzCounts,
      );

      final anNas = await repo.versesFor(juz: 30, surah: 'An-Nas');
      expect(anNas, hasLength(6));
      expect(anNas.last.reference, 'An-Nas : 6');

      final middle = await repo.versesFor(
        juz: 1,
        surah: 'Al-Fatihah',
        fromAyah: 2,
        toAyah: 4,
      );
      expect(middle.map((verse) => verse.ayah), <int>[2, 3, 4]);

      final limited = await repo.versesFor(
        juz: 1,
        surah: 'Al-Fatihah',
        limit: 3,
        offset: 2,
      );
      expect(limited.map((verse) => verse.ayah), <int>[3, 4, 5]);

      final ayah = await repo.verseById('2:255');
      expect(ayah, isNotNull);
      expect(ayah!.surah, 'Al-Baqarah');
      expect(ayah.juz, 3);
      expect(ayah.translation, isNotEmpty);

      final deck = await StudyRepositoryImpl(db).addVerseAsDeck(ayah);
      expect(deck.verseId, '2:255');
      expect(deck.name, 'Murojaah Al-Baqarah : 255');
    },
  );

  test('tajwid catalog overlays only validated annotated verses', () async {
    final repo = QuranCorpusRepository(db: db);
    await repo.initialize();

    expect(TajwidCatalog.items, hasLength(6220));
    final Set<int> juzs = <int>{};
    final Set<int> surahNumbers = <int>{};
    for (final TajwidItem item in TajwidCatalog.items) {
      final QuranVerse? verse = await repo.verseById(item.verseId);
      expect(verse, isNotNull, reason: item.verseId);
      expect(verse!.tajwidMarkup, isNotEmpty, reason: item.verseId);
      expect(verse.plainArabic, verse.arabic, reason: item.verseId);
      expect(
        verse.tajwidSegments.any(
          (TajwidSegment segment) => segment.rule != TajwidRule.none,
        ),
        isTrue,
        reason: item.verseId,
      );
      juzs.add(verse.juz);
      surahNumbers.add(int.parse(item.verseId.split(':').first));
    }
    expect(juzs, Set<int>.from(List<int>.generate(30, (i) => i + 1)));
    expect(surahNumbers, Set<int>.from(List<int>.generate(114, (i) => i + 1)));
    expect(TajwidCatalog.markupFor('1:1', 'teks yang salah'), isEmpty);

    final plainVerse = await repo.verseById('18:85');
    expect(plainVerse, isNotNull);
    expect(plainVerse!.tajwidMarkup, isEmpty);
  });

  test('search is paginated and stays inside the SQL result window', () async {
    final repo = QuranCorpusRepository(db: db);
    await repo.initialize();

    final first = await repo.searchPage('Allah', page: 1, pageSize: 6);
    final second = await repo.searchPage('Allah', page: 2, pageSize: 6);

    expect(first.total, greaterThan(100));
    expect(first.verses, hasLength(6));
    expect(second.verses, hasLength(6));
    expect(first.pageCount, greaterThan(2));
    expect(first.page, 1);
    expect(second.page, 2);
    expect(
      first.verses
          .map((verse) => verse.id)
          .toSet()
          .intersection(second.verses.map((verse) => verse.id).toSet()),
      isEmpty,
    );

    final pengasih = await repo.searchPage('Pengasih', pageSize: 10);
    expect(pengasih.total, 65);
    expect(
      pengasih.verses.every((verse) => verse.translation.isNotEmpty),
      isTrue,
    );
  });

  test(
    'second initialization is idempotent and does not duplicate rows',
    () async {
      final first = QuranCorpusRepository(db: db);
      await first.initialize();
      expect(await first.totalVerses(), 6236);

      final second = QuranCorpusRepository(db: db);
      await second.initialize();
      expect(await second.totalVerses(), 6236);
      expect(
        (await db.rawQuery('SELECT COUNT(*) AS c FROM quran_surahs'))
            .first['c'],
        114,
      );
    },
  );

  test(
    'prepared Tajwid data is built once and reused until invalidated',
    () async {
      final repo = QuranCorpusRepository(db: db);
      await repo.initialize();

      final Stopwatch coldWatch = Stopwatch()..start();
      final Future<TajwidStudyData> firstFuture = repo.loadTajwidStudyData();
      final Future<TajwidStudyData> secondFuture = repo.loadTajwidStudyData();
      expect(identical(firstFuture, secondFuture), isTrue);
      final TajwidStudyData data = await firstFuture;
      coldWatch.stop();

      expect(data.items, hasLength(6220));
      expect(data.versesById, hasLength(6220));
      expect(data.browseIndex.juzOptions, List<int>.generate(30, (i) => i + 1));
      expect(data.items.first.verseId, '1:1');
      for (int i = 1; i < data.items.length; i++) {
        final QuranVerse previous = data.versesById[data.items[i - 1].verseId]!;
        final QuranVerse current = data.versesById[data.items[i].verseId]!;
        final int previousOrder =
            (previous.surahNumber ?? 0) * 1000 + previous.ayah;
        final int currentOrder =
            (current.surahNumber ?? 0) * 1000 + current.ayah;
        expect(currentOrder, greaterThan(previousOrder));
      }

      final Stopwatch warmWatch = Stopwatch()..start();
      final TajwidStudyData cached = await repo.loadTajwidStudyData();
      warmWatch.stop();
      expect(identical(cached, data), isTrue);
      expect(warmWatch.elapsedMilliseconds, lessThan(250));

      final List<QuranVerse> deduped = await repo.versesByIds(<String>[
        '2:255',
        '2:255',
        '1:1',
        '2:255',
      ]);
      expect(deduped.map((QuranVerse verse) => verse.id), <String>[
        '2:255',
        '1:1',
      ]);

      repo.invalidateTajwidStudyData();
      final TajwidStudyData rebuilt = await repo.loadTajwidStudyData();
      expect(identical(rebuilt, data), isFalse);
      expect(rebuilt.items, hasLength(6220));
      debugPrint(
        'Tajwid study data: cold=${coldWatch.elapsedMilliseconds}ms, '
        'cache-hit=${warmWatch.elapsedMilliseconds}ms',
      );
    },
  );

  test(
    'invalid asset is rejected without replacing usable corpus rows',
    () async {
      final broken = QuranCorpusRepository(
        db: db,
        loadAssetJson: () async =>
            '{"format":"qflow-quran","version":1,'
            '"totalSurahs":114,"totalAyahs":6236,"surahs":[]}',
      );
      await broken.initialize();

      expect(broken.hasFullCorpus, isFalse);
      expect(broken.error, isNotNull);
      expect(await broken.totalVerses(), QFlowCorpus.verses.length);
      expect(await db.query('quran_ayahs'), isEmpty);
    },
  );
}
