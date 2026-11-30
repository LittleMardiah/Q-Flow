import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/quran_corpus_repository.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../widget/db_test_utils.dart';

const Set<int> _waqfMarks = <int>{
  0x06D6, // ۖ
  0x06D7, // ۗ
  0x06D8, // ۘ
  0x06D9, // ۙ
  0x06DA, // ۚ
  0x06DB, // ۛ
  0x06DC, // ۜ
};

bool _isAttachedMark(int code) {
  return (code >= 0x064B && code <= 0x065F) ||
      code == 0x0670 ||
      (code >= 0x06E1 && code <= 0x06E8) ||
      (code >= 0x08D3 && code <= 0x08FF);
}

bool _isLetter(int code) {
  return (code >= 0x0621 && code <= 0x064A) ||
      (code >= 0x066E && code <= 0x06D3) ||
      (code >= 0x06FA && code <= 0x06FC) ||
      (code >= 0x0750 && code <= 0x077F);
}

/// Memastikan batas segmen selalu jatuh di antara klaster, bukan di tengah
/// gabungan huruf + harakat atau di tengah surrogate pair.
void _expectVerseClustersSafe(QuranVerse verse) {
  final List<TajwidSegment> segments = verse.tajwidSegments;
  final String joined = segments
      .map((TajwidSegment segment) => segment.text)
      .join();
  if (joined != verse.arabic) {
    int mismatch = 0;
    while (mismatch < joined.length &&
        mismatch < verse.arabic.length &&
        joined.codeUnitAt(mismatch) == verse.arabic.codeUnitAt(mismatch)) {
      mismatch++;
    }
    final int from = mismatch < 8 ? 0 : mismatch - 8;
    fail(
      '${verse.id}: teks berubah setelah refinement di $mismatch '
      '(asli ${verse.arabic.length}, hasil ${joined.length})\n'
      'ASLI: ${verse.arabic.substring(from, (mismatch + 24).clamp(0, verse.arabic.length))}\n'
      'HASIL: ${joined.substring(from, (mismatch + 24).clamp(0, joined.length))}',
    );
  }
  if (segments.any((TajwidSegment segment) => segment.text.isEmpty)) {
    fail('${verse.id}: ada segmen kosong');
  }

  int boundary = 0;
  for (final TajwidSegment segment in segments) {
    if (boundary > 0 && boundary < verse.arabic.length) {
      final int code = verse.arabic.codeUnitAt(boundary);
      if (_isAttachedMark(code)) {
        final int from = boundary < 6 ? 0 : boundary - 6;
        final int to = (boundary + 8).clamp(0, verse.arabic.length);
        fail(
          '${verse.id}: batas $boundary memisahkan harakat '
          '(U+${code.toRadixString(16)}) '
          '"${verse.arabic.substring(from, to)}"',
        );
      }
      final int before = verse.arabic.codeUnitAt(boundary - 1);
      if (code >= 0xDC00 &&
          code <= 0xDFFF &&
          before >= 0xD800 &&
          before <= 0xDBFF) {
        fail('${verse.id}: batas $boundary membelah surrogate pair');
      }
    }
    if (segment.rule != TajwidRule.none) {
      final int first = segment.text.codeUnitAt(0);
      if (!_isLetter(first)) {
        fail(
          '${verse.id}: segmen berwarna dimulai dengan non-huruf '
          '(U+${first.toRadixString(16)}) "${segment.text}"',
        );
      }
      if (segment.text.codeUnits.any(_waqfMarks.contains)) {
        fail('${verse.id}: tanda waqaf ikut berwarna (${segment.text})');
      }
    }
    boundary += segment.text.length;
  }
  if (boundary != verse.arabic.length) {
    fail('${verse.id}: panjang segmen tidak menutup ayat');
  }
}

QuranVerse _annotate(QuranVerse verse, String needle, String tag) {
  final int start = verse.arabic.indexOf(needle);
  if (start < 0) {
    fail('${verse.id}: sampel "$needle" tidak ditemukan di ${verse.arabic}');
  }
  return QuranVerse(
    id: verse.id,
    juz: verse.juz,
    surah: verse.surah,
    surahNumber: verse.surahNumber,
    ayah: verse.ayah,
    arabic: verse.arabic,
    translation: verse.translation,
    tajwidMarkup:
        '${verse.arabic.substring(0, start)}[$tag]$needle[/$tag]'
        '${verse.arabic.substring(start + needle.length)}',
  );
}

List<String> _colored(QuranVerse verse) {
  return verse.tajwidSegments
      .where((TajwidSegment segment) => segment.rule != TajwidRule.none)
      .map((TajwidSegment segment) => segment.text)
      .toList(growable: false);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('full SQLite corpus keeps every Uthmani cluster intact', (
    WidgetTester tester,
  ) async {
    final Database db = await openTestDbAsync(tester);
    final QuranCorpusRepository corpus = QuranCorpusRepository(db: db);
    await realAsync(tester, corpus.initialize);

    final List<Map<String, Object?>> rows = await realAsync(
      tester,
      () => db.query(
        'quran_ayahs',
        columns: <String>['id'],
        orderBy: 'surah_number, ayah',
      ),
    );
    final List<String> ids = rows
        .map((Map<String, Object?> row) => row['id']! as String)
        .toList(growable: false);
    final List<QuranVerse> verses = await realAsync(
      tester,
      () => corpus.versesByIds(ids),
    );

    expect(verses, hasLength(QuranCorpusRepository.expectedAyahs));
    int annotated = 0;
    int coloredSegments = 0;
    for (final QuranVerse verse in verses) {
      _expectVerseClustersSafe(verse);
      if (verse.tajwidSegments.any(
        (TajwidSegment segment) => segment.rule != TajwidRule.none,
      )) {
        annotated++;
        coloredSegments += verse.tajwidSegments
            .where((TajwidSegment segment) => segment.rule != TajwidRule.none)
            .length;
      }
    }
    expect(annotated, greaterThan(6000));
    expect(coloredSegments, greaterThan(6000));

    await realAsync(tester, db.close);
  });

  testWidgets(
    'real Uthmani samples stay byte-identical and waqf stays neutral',
    (WidgetTester tester) async {
      final Database db = await openTestDbAsync(tester);
      final QuranCorpusRepository corpus = QuranCorpusRepository(db: db);
      await realAsync(tester, corpus.initialize);

      final List<QuranVerse> verses = await realAsync(
        tester,
        () => corpus.versesByIds(<String>[
          '1:1',
          '2:2',
          '2:5',
          '2:19',
          '2:61',
          '67:3',
          '75:27',
        ]),
      );
      expect(verses, hasLength(7));
      for (final QuranVerse verse in verses) {
        _expectVerseClustersSafe(verse);
      }

      final QuranVerse tabaq = verses.firstWhere(
        (QuranVerse verse) => verse.id == '67:3',
      );
      final int tabaqStart = tabaq.arabic.indexOf('طِبَاق');
      expect(tabaqStart, greaterThanOrEqualTo(0));
      // Ambil persis dari korpus agar urutan shadda/harakat tidak diasumsikan.
      final String tabaqNeedle = tabaq.arabic.substring(
        tabaqStart,
        tabaqStart + 14,
      );
      final String tabaqTarget = tabaq.arabic.substring(
        tabaqStart + 10,
        tabaqStart + 13,
      );
      final QuranVerse idgham = _annotate(
        tabaq,
        tabaqNeedle,
        'idgham_bighunnah',
      );
      expect(_colored(idgham), <String>['قٗا', tabaqTarget]);
      expect(
        idgham.tajwidSegments.any(
          (TajwidSegment segment) =>
              segment.rule == TajwidRule.none && segment.text.contains('ۖ'),
        ),
        isTrue,
      );
      _expectVerseClustersSafe(idgham);

      final QuranVerse raq = _annotate(
        verses.firstWhere((QuranVerse verse) => verse.id == '75:27'),
        'مَنۡۜ رَاقٖ',
        'idgham',
      );
      expect(_colored(raq), <String>['نۡ', 'رَ']);
      _expectVerseClustersSafe(raq);

      final QuranVerse ikhfa = _annotate(tabaq, 'مِن تَفَٰوُتٖ', 'ikhfa');
      expect(_colored(ikhfa), <String>['ن', 'تَ']);
      _expectVerseClustersSafe(ikhfa);

      await realAsync(tester, db.close);
    },
  );
}
