import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/corpus/qflow_corpus.dart';
import 'package:q_flow/data/repositories/quran_corpus_repository.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/presentation/l10n/qflow_l10n.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../widget/db_test_utils.dart';

/// Putaran 85 — data-backed jump Juz dan lokalisasi `id`/`en`/`ar` untuk jeda,
/// status audio, dan ringkasan sesi. Tidak ada peta halaman hard-coded: Juz
/// diresolusi dari kolom `juz` korpus.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('QFlowCorpus.firstVerseOfJuz', () {
    test('juz 1 dan 30 memakai ayat dengan surah/ayah terkecil', () {
      final QuranVerse? first = QFlowCorpus.firstVerseOfJuz(1);
      expect(first, isNotNull);
      expect(first!.surahNumber, 1);
      expect(first.ayah, 1);

      final QuranVerse? last = QFlowCorpus.firstVerseOfJuz(30);
      expect(last, isNotNull);
      expect(last!.surahNumber, 112);
      expect(last.ayah, 1);
    });

    test('juz di luar 1..30 tidak mengembalikan ayat', () {
      expect(QFlowCorpus.firstVerseOfJuz(0), isNull);
      expect(QFlowCorpus.firstVerseOfJuz(31), isNull);
      expect(QFlowCorpus.firstVerseOfJuz(-1), isNull);
    });
  });

  group('QuranCorpusRepository.firstVerseOfJuz', () {
    test('tanpa database memakai korpus sampel yang aman', () async {
      final QuranCorpusRepository corpus = QuranCorpusRepository(
        loadFullCorpusFromAsset: false,
      );

      final QuranVerse? verse = await corpus.firstVerseOfJuz(30);

      expect(verse, isNotNull);
      expect(verse!.surahNumber, 112);
      expect(await corpus.firstVerseOfJuz(0), isNull);
      expect(await corpus.firstVerseOfJuz(31), isNull);
    });

    test('database mengembalikan ayat pertama juz yang konsisten', () async {
      final Database db = await openTestDatabase();
      addTearDown(db.close);
      final QuranCorpusRepository corpus = QuranCorpusRepository(db: db);
      await corpus.initialize();

      final QuranVerse? first = await corpus.firstVerseOfJuz(1);
      expect(first, isNotNull);
      expect(first!.surahNumber, 1);
      expect(first.ayah, 1);

      // Ayat pertama juz 30 harus berasal dari surah pertama juz tersebut.
      final List<String> surahs = await corpus.surahsForJuz(30);
      expect(surahs, isNotEmpty);
      final QuranVerse? juz30 = await corpus.firstVerseOfJuz(30);
      expect(juz30, isNotNull);
      expect(juz30!.ayah, 1);
      expect(juz30.surah, surahs.first);
    });
  });

  group('Lokalisasi Putaran 85', () {
    const QFlowL10n id = QFlowL10n('id');
    const QFlowL10n en = QFlowL10n('en');
    const QFlowL10n ar = QFlowL10n('ar');

    test('jeda otomatis dan label Juz tersedia di tiga bahasa', () {
      expect(id.playerGapLabel(0), 'Jeda off');
      expect(en.playerGapLabel(0), 'Gap off');
      expect(ar.playerGapLabel(0), contains('فاصل'));
      expect(id.playerGapLabel(2), contains('2'));
      expect(en.playerGapLabel(4), contains('4'));
      expect(id.playerGapWaiting(2), contains('2'));
      expect(en.playerGapWaiting(2), contains('2'));
      expect(ar.playerGapWaiting(2), contains('2'));

      expect(id.quickJumpJuz, contains('Juz'));
      expect(en.quickJumpJuz, contains('Juz'));
      expect(ar.quickJumpJuz, isNotEmpty);
      expect(id.juzLabel(7), contains('7'));
      expect(en.juzLabel(7), contains('7'));
      expect(ar.juzLabel(7), contains('7'));
    });

    test('status audio ringan tersedia di tiga bahasa', () {
      expect(id.playerStatusLoading, isNotEmpty);
      expect(en.playerStatusLoading, isNotEmpty);
      expect(ar.playerStatusLoading, isNotEmpty);
      expect(id.playerStatusFallback, isNotEmpty);
      expect(en.playerStatusFallback, isNotEmpty);
      expect(ar.playerStatusFallback, isNotEmpty);
      expect(id.playerStatusSlowNetwork, isNotEmpty);
      expect(en.playerStatusSlowNetwork, isNotEmpty);
      expect(ar.playerStatusSlowNetwork, isNotEmpty);
      expect(id.playerStatusPrefetching, isNotEmpty);
      expect(en.playerStatusStreaming, isNotEmpty);
      expect(ar.playerStatusStreaming, isNotEmpty);
    });

    test('ringkasan sesi memuat jumlah ayat/surah dan aksi lanjut', () {
      expect(id.sessionSummary, 'Ringkasan Sesi');
      expect(en.sessionSummary, 'Session Summary');
      expect(ar.sessionSummary, isNotEmpty);
      expect(id.sessionSummaryVerses(12), contains('12'));
      expect(en.sessionSummaryVerses(12), contains('12'));
      expect(ar.sessionSummaryVerses(12), contains('12'));
      expect(id.sessionSummarySurahs(3), contains('3'));
      expect(en.sessionSummarySurahs(3), contains('3'));
      expect(ar.sessionSummarySurahs(3), contains('3'));
      expect(id.sessionNext, isNotEmpty);
      expect(en.sessionNext, isNotEmpty);
      expect(ar.sessionNext, isNotEmpty);
      expect(id.sessionRepeatSurah, isNotEmpty);
      expect(en.sessionRepeatSurah, isNotEmpty);
      expect(ar.sessionRepeatSurah, isNotEmpty);
      expect(id.sessionLastTarget, isNotEmpty);
      expect(en.sessionLastTarget, isNotEmpty);
      expect(ar.sessionLastTarget, isNotEmpty);
    });
  });
}
