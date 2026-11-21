import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/corpus/qflow_corpus.dart';
import 'package:q_flow/data/corpus/tajwid_catalog.dart';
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

    expect(TajwidCatalog.items, hasLength(4284));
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
    expect(juzs, <int>{
      1,
      2,
      3,
      4,
      5,
      6,
      7,
      8,
      9,
      10,
      11,
      12,
      13,
      14,
      15,
      16,
      17,
      18,
      19,
      20,
      21,
      22,
      23,
      30,
    });
    expect(
      surahNumbers,
      containsAll(<int>[
        2,
        3,
        4,
        5,
        6,
        7,
        8,
        9,
        10,
        11,
        12,
        13,
        14,
        15,
        16,
        17,
        18,
        19,
        20,
        21,
        22,
        23,
        24,
        25,
        26,
        27,
        28,
        29,
        30,
        31,
        32,
        33,
        34,
        35,
        36,
        78,
        79,
        80,
        81,
        82,
        83,
        84,
        85,
        86,
        87,
        88,
        89,
        90,
        91,
        92,
        93,
        94,
        95,
        96,
        97,
        98,
        99,
        100,
        101,
        102,
        103,
        104,
        105,
        106,
        107,
        109,
        110,
        111,
      ]),
    );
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
