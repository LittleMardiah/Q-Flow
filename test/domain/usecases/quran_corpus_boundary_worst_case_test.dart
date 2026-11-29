import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/corpus/qflow_corpus.dart';
import 'package:q_flow/data/corpus/tajwid_browse_index.dart';
import 'package:q_flow/data/repositories/quran_corpus_repository.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:sqflite/sqflite.dart' show Sqflite;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../widget/db_test_utils.dart';

/// Ketahanan pemuatan korpus offline & lookup batas (putaran 59).
///
/// Fokus:
///   * pemuatan korpus bersamaan tidak menggandakan kerja (single-flight);
///   * kegagalan aset tidak disimpan permanen: percobaan berikutnya mencoba
///     lagi dan fallback sampel tetap aman;
///   * lookup juz/surah/id/halaman menerima nilai di luar rentang, kosong,
///     atau negatif dan mengembalikan fallback aman tanpa exception.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Database db;
  late QuranCorpusRepository corpus;

  setUpAll(() async {
    db = await openTestDatabase();
    corpus = QuranCorpusRepository(db: db);
    await corpus.initialize();
  });

  tearDownAll(() async {
    await db.close();
  });

  group('pemuatan korpus bersamaan', () {
    test(
      'initialize dan loadTajwidStudyData dipakai ulang, bukan dimuat dobel',
      () async {
        expect(corpus.hasFullCorpus, isTrue);
        expect(corpus.error, isNull);

        // Panggilan bersamaan pada repository yang sama berbagi future yang
        // sama, sehingga seeding 6.236 ayat tidak berjalan dua kali.
        final List<Future<void>> attempts = <Future<void>>[
          corpus.initialize(),
          corpus.initialize(),
          corpus.initialize(),
        ];
        await Future.wait(attempts);
        expect(corpus.hasFullCorpus, isTrue);

        final Future<dynamic> first = corpus.loadTajwidStudyData();
        final Future<dynamic> second = corpus.loadTajwidStudyData();
        expect(identical(first, second), isTrue);
        final dynamic data = await first;
        expect(identical(await corpus.loadTajwidStudyData(), data), isTrue);
        expect((data.items as List<Object?>), isNotEmpty);

        final int ayahs = Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) AS c FROM quran_ayahs'),
        )!;
        expect(ayahs, QuranCorpusRepository.expectedAyahs);
      },
    );

    test('kegagalan aset dapat dicoba ulang dan tidak permanen', () async {
      final Database local = await openTestDatabase();
      addTearDown(local.close);
      int loads = 0;
      final QuranCorpusRepository retryable = QuranCorpusRepository(
        db: local,
        loadAssetJson: () async {
          loads++;
          return '{"format":"qflow-quran"}';
        },
      );

      await Future.wait(<Future<void>>[
        retryable.initialize(),
        retryable.initialize(),
        retryable.initialize(),
      ]);
      expect(loads, 1, reason: 'tiga pemanggilan bersamaan = satu pemuatan');
      expect(retryable.error, isNotNull);
      expect(retryable.hasFullCorpus, isFalse);

      // Percobaan berikutnya benar-benar mencoba lagi (bukan memakai
      // kegagalan yang tersimpan).
      await retryable.initialize();
      expect(loads, 2);
      expect(retryable.error, isNotNull);

      // reset() membuang status error supaya berikutnya fresh.
      retryable.reset();
      expect(retryable.error, isNull);
      expect(retryable.hasFullCorpus, isFalse);
      expect(await retryable.totalVerses(), QFlowCorpus.verses.length);
      expect(await local.query('quran_ayahs'), isEmpty);
    });
  });

  group('lookup batas pada korpus penuh', () {
    test('juz dan surah di luar 1..30 mengembalikan daftar kosong', () async {
      for (final int juz in <int>[-30, -1, 0, 31, 99, 1 << 20]) {
        expect(
          await corpus.surahsForJuz(juz),
          isEmpty,
          reason: 'juz $juz harus kosong',
        );
        expect(
          await corpus.versesFor(juz: juz, surah: 'Al-Fatihah'),
          isEmpty,
          reason: 'ayat juz $juz harus kosong',
        );
      }

      final List<int> juzs = await corpus.juzOptions();
      expect(juzs, List<int>.generate(30, (i) => i + 1));
    });

    test('nama surah kosong/aneh tidak melempar exception', () async {
      for (final String surah in <String>[
        '',
        '   ',
        'Surah Tidak Ada',
        '%',
        '_',
      ]) {
        expect(await corpus.versesFor(juz: 1, surah: surah), isEmpty);
      }
      expect(await corpus.surahsForJuz(1), isNotEmpty);
    });

    test('rentang ayat terbalik dan negatif aman', () async {
      expect(
        await corpus.versesFor(
          juz: 1,
          surah: 'Al-Fatihah',
          fromAyah: 7,
          toAyah: 2,
        ),
        isEmpty,
      );
      expect(
        await corpus
            .versesFor(juz: 1, surah: 'Al-Fatihah', fromAyah: -5, toAyah: 3)
            .then((List<QuranVerse> v) => v.map((e) => e.ayah).toList()),
        <int>[1, 2, 3],
      );
      expect(
        await corpus.versesFor(juz: 1, surah: 'Al-Fatihah', toAyah: 0),
        isEmpty,
      );
    });

    test('limit/offset negatif tidak menghasilkan RangeError', () async {
      final List<QuranVerse> negativeOffset = await corpus.versesFor(
        juz: 1,
        surah: 'Al-Fatihah',
        offset: -10,
        limit: 2,
      );
      expect(negativeOffset.map((QuranVerse verse) => verse.ayah), <int>[1, 2]);

      final List<QuranVerse> negativeLimit = await corpus.versesFor(
        juz: 1,
        surah: 'Al-Fatihah',
        limit: -3,
      );
      expect(negativeLimit, hasLength(7));

      final List<QuranVerse> beyondEnd = await corpus.versesFor(
        juz: 1,
        surah: 'Al-Fatihah',
        offset: 999,
      );
      expect(beyondEnd, isEmpty);
    });

    test(
      'lookup id kosong/asing mengembalikan null atau daftar kosong',
      () async {
        expect(await corpus.verseById(''), isNull);
        expect(await corpus.verseById('   '), isNull);
        expect(await corpus.verseById('999:999'), isNull);
        expect(await corpus.verseById('bukan-id-ayat'), isNull);

        expect(
          await corpus.versesByIds(<String>['', '   ', '999:999']),
          isEmpty,
        );
        final List<QuranVerse> mixed = await corpus.versesByIds(<String>[
          ' 2:255 ',
          '999:999',
          '2:255',
          '',
        ]);
        expect(mixed.map((QuranVerse verse) => verse.id), <String>['2:255']);
        expect(await corpus.versesByIds(const <String>[]), isEmpty);
      },
    );

    test('halaman pencarian menahan pageSize/page ekstrem', () async {
      for (final int size in <int>[0, -1, -100]) {
        final QuranSearchPage page = await corpus.searchPage(
          'Allah',
          pageSize: size,
        );
        expect(page.pageSize, 1, reason: 'pageSize $size dijepit ke 1');
        expect(page.pageCount, greaterThanOrEqualTo(1));
        expect(page.verses.length, lessThanOrEqualTo(1));
      }

      final QuranSearchPage capped = await corpus.searchPage(
        'Allah',
        pageSize: 100000,
      );
      expect(capped.pageSize, 100);
      expect(capped.verses.length, lessThanOrEqualTo(100));

      final QuranSearchPage negativePage = await corpus.searchPage(
        'Allah',
        page: -7,
      );
      expect(negativePage.page, 1);

      final QuranSearchPage tooFar = await corpus.searchPage(
        'Allah',
        page: 99999,
      );
      expect(tooFar.page, tooFar.pageCount);

      final QuranSearchPage blank = await corpus.searchPage('   ');
      expect(blank.total, 0);
      expect(blank.verses, isEmpty);
      expect(blank.page, 1);
      expect(blank.pageCount, 1);
    });
  });

  group('fallback saat database tidak tersedia', () {
    test('semua lookup batas aman tanpa database', () async {
      final QuranCorpusRepository fallback = QuranCorpusRepository();
      await fallback.initialize();
      expect(fallback.hasFullCorpus, isFalse);
      expect(await fallback.totalVerses(), QFlowCorpus.verses.length);

      expect(await fallback.surahsForJuz(0), isEmpty);
      expect(await fallback.surahsForJuz(99), isEmpty);
      expect(await fallback.surahsForJuz(1), isNotEmpty);
      expect(await fallback.juzOptions(), QFlowCorpus.juzOptions);

      expect(
        await fallback.versesFor(juz: 1, surah: 'Al-Fatihah', limit: -1),
        hasLength(7),
      );
      expect(
        await fallback.versesFor(
          juz: 1,
          surah: 'Al-Fatihah',
          offset: -3,
          limit: 2,
        ),
        hasLength(2),
      );
      expect(await fallback.verseById(''), isNull);
      expect(await fallback.versesByIds(<String>['', '  ']), isEmpty);

      final QuranSearchPage page = await fallback.searchPage(
        'Pengasih',
        pageSize: 0,
      );
      expect(page.pageSize, 1);
      expect(page.pageCount, greaterThanOrEqualTo(1));
      expect(page.verses.length, lessThanOrEqualTo(1));

      final QuranSearchPage tooFar = await fallback.searchPage(
        'Pengasih',
        page: 500,
      );
      expect(tooFar.page, tooFar.pageCount);
    });

    test('data Tajwid sampel tetap bisa dimuat walau database gagal', () async {
      final QuranCorpusRepository fallback = QuranCorpusRepository();
      final dynamic data = await fallback.loadTajwidStudyData();
      expect((data.items as List<Object?>), isNotEmpty);
      expect(identical(await fallback.loadTajwidStudyData(), data), isTrue);
      fallback.invalidateTajwidStudyData();
      expect(identical(await fallback.loadTajwidStudyData(), data), isFalse);
    });
  });

  group('indeks jelajah Tajwid batas', () {
    test('juz/surah/hukum asing mengembalikan koleksi kosong', () {
      final TajwidBrowseIndex index = TajwidBrowseIndex.build(
        QFlowCorpus.tajwidItems,
        <String, QuranVerse>{
          for (final QuranVerse verse in QFlowCorpus.verses) verse.id: verse,
        },
      );

      expect(index.juzOptions, isNotEmpty);
      expect(index.surahsForJuz(-1), isEmpty);
      expect(index.surahsForJuz(999), isEmpty);
      expect(index.itemsFor(-1, 'Al-Fatihah'), isEmpty);
      expect(index.itemsFor(1, null), isEmpty);
      expect(index.itemsFor(1, ''), isEmpty);
      expect(index.itemsFor(1, 'Surah Tidak Ada'), isEmpty);
      expect(index.itemsFor(1, 'Al-Fatihah'), isNotEmpty);
    });
  });
}
