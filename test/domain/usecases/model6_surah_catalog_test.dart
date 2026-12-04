import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/corpus/qflow_corpus.dart';
import 'package:q_flow/data/repositories/quran_corpus_repository.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/domain/entities/tajwid_law_config.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../widget/db_test_utils.dart';

/// Unit test Model 6 — katalog surah untuk halaman `Baca Quran`.
///
/// Halaman mushaf harus mendukung seluruh surah, bukan hanya surah yang muncul
/// pada satu juz. Test ini mengunci kontrak `surahOptions()` dan
/// `versesForSurah()` baik pada korpus penuh maupun pada fallback sampel.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('10 hukum Tajwid Model 6', () {
    test('memuat tepat 10 hukum dengan kunci unik dan warna berbeda', () {
      expect(TajwidLawConfig.all, hasLength(10));
      final Set<String> keys = TajwidLawConfig.all
          .map((TajwidLawConfig law) => law.key)
          .toSet();
      expect(keys, hasLength(10));
      final Set<int> colors = TajwidLawConfig.all
          .map((TajwidLawConfig law) => law.colorLight.toARGB32())
          .toSet();
      expect(colors, hasLength(10));
    });

    test('forKey mengembalikan null untuk kunci tak dikenal', () {
      expect(TajwidLawConfig.forKey('ikhfa')?.label, 'Ikhfa Haqiqi');
      expect(TajwidLawConfig.forKey('tidak-ada'), isNull);
    });
  });

  group('QFlowCorpus fallback', () {
    test('surahOptions menurunkan nomor surah dari id kanonik', () {
      final List<QuranSurahOption> options = QFlowCorpus.surahOptions;
      expect(options, isNotEmpty);
      for (final QuranSurahOption option in options) {
        expect(option.number, greaterThanOrEqualTo(1));
        expect(option.name, isNotEmpty);
        expect(option.ayahCount, greaterThan(0));
        expect(option.label, contains(option.name));
      }
    });

    test('versesForSurah mengembalikan ayat berurutan dan konsisten', () {
      const int surah = 1;
      final List<QuranVerse> verses = QFlowCorpus.versesForSurah(surah);
      expect(verses, isNotEmpty);
      for (int i = 1; i < verses.length; i++) {
        expect(verses[i].ayah, greaterThan(verses[i - 1].ayah));
      }
      expect(QFlowCorpus.versesForSurah(0), isEmpty);
      expect(QFlowCorpus.versesForSurah(999), isEmpty);
    });
  });

  group('QuranCorpusRepository.surahOptions / versesForSurah', () {
    late Database db;
    late QuranCorpusRepository corpus;

    setUp(() async {
      db = await openTestDatabase();
      corpus = QuranCorpusRepository(db: db);
      await corpus.initialize();
    });

    tearDown(() async {
      await db.close();
    });

    test('menyediakan 114 surah dengan jumlah ayat positif', () async {
      final List<QuranSurahOption> options = await corpus.surahOptions();
      expect(options, hasLength(114));
      expect(options.first.number, 1);
      expect(options.first.name, 'Al-Fatihah');
      expect(options.first.ayahCount, 7);
      expect(options.last.number, 114);
      for (final QuranSurahOption option in options) {
        expect(option.ayahCount, greaterThan(0));
      }
    });

    test('versesForSurah memuat seluruh ayat satu surah', () async {
      final List<QuranVerse> fatihah = await corpus.versesForSurah(1);
      expect(fatihah, hasLength(7));
      expect(fatihah.first.id, '1:1');
      expect(fatihah.last.ayah, 7);
      // Seluruh ayat memakai surah yang sama dan juz valid.
      expect(
        fatihah.every((QuranVerse verse) => verse.surahNumber == 1),
        isTrue,
      );
      expect(
        fatihah.every((QuranVerse verse) => verse.juz >= 1 && verse.juz <= 30),
        isTrue,
      );
    });

    test('surah di luar 1..114 mengembalikan daftar kosong', () async {
      expect(await corpus.versesForSurah(0), isEmpty);
      expect(await corpus.versesForSurah(115), isEmpty);
      expect(await corpus.versesForSurah(-3), isEmpty);
    });
  });
}
