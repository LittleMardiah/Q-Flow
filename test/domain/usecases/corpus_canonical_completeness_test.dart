import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/quran_corpus_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../widget/db_test_utils.dart';

/// Membuktikan korpus lokal benar-benar lengkap 6.236 ayat / 114 surah.
///
/// Catatan audit: TD-QF-029 adalah cakupan anotasi Tajwid (6.220 ayat), bukan
/// jumlah ayat korpus. Teks Arab, terjemahan, nomor surah/ayat, dan Juz sudah
/// lengkap; test ini mengunci fakta tersebut agar tidak ada regresi diam-diam.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Database db;

  setUp(() async {
    db = await openTestDatabase();
  });

  tearDown(() async {
    await db.close();
  });

  test('korpus lokal tepat 6.236 ayat dan 114 surah', () async {
    final QuranCorpusRepository repo = QuranCorpusRepository(db: db);
    await repo.initialize();

    expect(repo.error, isNull);
    expect(repo.hasFullCorpus, isTrue);
    expect(await repo.totalVerses(), QuranCorpusRepository.expectedAyahs);

    final List<Map<String, Object?>> surahRows = await db.rawQuery(
      'SELECT COUNT(*) AS c FROM quran_surahs',
    );
    expect(
      (surahRows.single['c'] as num).toInt(),
      QuranCorpusRepository.expectedSurahs,
    );
  });

  test('setiap surah 1..114 memiliki jumlah ayat kanonik lengkap', () async {
    final QuranCorpusRepository repo = QuranCorpusRepository(db: db);
    await repo.initialize();

    final List<Map<String, Object?>> rows = await db.rawQuery('''
      SELECT surah_number, COUNT(*) AS total, MIN(ayah) AS first_ayah,
             MAX(ayah) AS last_ayah
      FROM quran_ayahs
      GROUP BY surah_number
      ORDER BY surah_number
    ''');

    expect(rows, hasLength(QuranCorpusRepository.expectedSurahs));
    expect(
      QuranCorpusRepository.expectedAyahCounts,
      hasLength(QuranCorpusRepository.expectedSurahs),
    );

    int grandTotal = 0;
    for (int index = 0; index < rows.length; index++) {
      final int surahNumber = (rows[index]['surah_number'] as num).toInt();
      final int expected = QuranCorpusRepository.expectedAyahCounts[index];
      final int total = (rows[index]['total'] as num).toInt();

      expect(surahNumber, index + 1, reason: 'urutan surah');
      expect(total, expected, reason: 'jumlah ayat surah $surahNumber');
      expect(
        (rows[index]['first_ayah'] as num).toInt(),
        1,
        reason: 'ayat pertama surah $surahNumber',
      );
      expect(
        (rows[index]['last_ayah'] as num).toInt(),
        expected,
        reason: 'ayat terakhir surah $surahNumber',
      );
      grandTotal += total;
    }

    expect(grandTotal, QuranCorpusRepository.expectedAyahs);
  });

  test('setiap ayat memiliki teks Arab, terjemahan, dan Juz valid', () async {
    final QuranCorpusRepository repo = QuranCorpusRepository(db: db);
    await repo.initialize();

    final List<Map<String, Object?>> broken = await db.rawQuery('''
      SELECT id FROM quran_ayahs
      WHERE TRIM(arabic) = ''
         OR TRIM(translation) = ''
         OR juz < 1
         OR juz > 30
    ''');
    expect(broken, isEmpty);

    final List<Map<String, Object?>> juzRows = await db.rawQuery('''
      SELECT juz, COUNT(*) AS c FROM quran_ayahs
      GROUP BY juz ORDER BY juz
    ''');
    expect(
      juzRows.map((Map<String, Object?> row) => (row['c'] as num).toInt()),
      QuranCorpusRepository.expectedJuzCounts,
    );
    expect(
      juzRows.map((Map<String, Object?> row) => (row['juz'] as num).toInt()),
      List<int>.generate(30, (int i) => i + 1),
    );
  });
}
