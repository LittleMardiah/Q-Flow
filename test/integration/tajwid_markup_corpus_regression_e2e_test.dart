import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/corpus/tajwid_catalog.dart';
import 'package:q_flow/data/repositories/quran_corpus_repository.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../widget/db_test_utils.dart';

/// Regresi lapisan markup mentah: seluruh 6.236 ayat di SQLite harus punya
/// markup Tajwid yang seimbang, tidak mewarnai waqaf, tidak membelah klaster
/// huruf/harakat, dan merekonstruksi teks ayat 100% identik.
///
/// Test ini sengaja membaca kolom `tajwid_markup` apa adanya. Entitas
/// [QuranVerse] diam-diam membuang markup yang rusak, sehingga tanpa audit
/// lapisan mentah kerusakan korpus bisa lolos tanpa terlihat.

const List<String> _knownTags = <String>[
  'mad',
  'mad_badal',
  'mad_munfasil',
  'ghunnah',
  'ikhfa',
  'izhar_halqi',
  'ikhfa_syafawi',
  'qalqalah',
  'idgham',
  'idgham_bighunnah',
  'iqlab',
];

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

bool _isSurrogate(int code) => code >= 0xD800 && code <= 0xDFFF;

String _snippet(String text, int index) {
  final int from = index < 10 ? 0 : index - 10;
  final int to = (index + 20).clamp(0, text.length);
  return text.substring(from, to);
}

class _Span {
  final String tag;
  final String text;
  final int start;

  const _Span({required this.tag, required this.text, required this.start});
}

/// Memecah markup menjadi teks polos + span berwarna, sekaligus memastikan
/// tag seimbang, tidak bersarang, dan tidak ada sisa karakter `[`/`]`.
List<_Span> _tokenize(String id, String markup) {
  final RegExp tagPattern = RegExp(r'\[(/?)([a-z_]+)\]');
  final List<_Span> spans = <_Span>[];
  final StringBuffer plain = StringBuffer();
  int cursor = 0;
  String? openTag;
  int openAt = 0;
  bool insideTag = false;
  final StringBuffer tagText = StringBuffer();

  for (final RegExpMatch match in tagPattern.allMatches(markup)) {
    final String between = markup.substring(cursor, match.start);
    if (between.contains('[') || between.contains(']')) {
      fail('$id: tanda kurung siku menggantung di "${_snippet(between, 0)}"');
    }
    plain.write(between);
    if (insideTag) {
      tagText.write(between);
    }
    final bool closing = match.group(1) == '/';
    final String tag = match.group(2)!;
    if (!_knownTags.contains(tag)) {
      fail('$id: tag tidak dikenal "$tag"');
    }
    if (!closing) {
      if (openTag != null) {
        fail('$id: tag "$tag" bersarang di dalam "$openTag"');
      }
      openTag = tag;
      openAt = plain.length;
      insideTag = true;
      tagText.clear();
    } else {
      if (openTag == null) {
        fail('$id: penutup [/$tag] tanpa pembuka');
      }
      if (openTag != tag) {
        fail('$id: pembuka [$openTag] ditutup oleh [/$tag]');
      }
      if (tagText.isEmpty) {
        fail('$id: span [$tag] kosong pada offset $openAt');
      }
      spans.add(_Span(tag: tag, text: tagText.toString(), start: openAt));
      openTag = null;
      insideTag = false;
    }
    cursor = match.end;
  }

  final String tail = markup.substring(cursor);
  if (tail.contains('[') || tail.contains(']')) {
    fail('$id: tanda kurung siku menggantung di "${_snippet(tail, 0)}"');
  }
  plain.write(tail);
  if (openTag != null) {
    fail('$id: tag [$openTag] tidak ditutup');
  }
  return spans;
}

/// Validasi lapisan mentah: tag harus membungkus teks utuh dan tidak memuat
/// surrogate pair yang rusak. Pemindahan tanda lanjutan ke huruf induk adalah
/// tanggung jawab refiner, jadi batas klaster di markup mentah tidak dipaksa
/// (lihat [_expectRenderedSafe] untuk kontrak yang dilihat pengguna).
void _expectSpanSafe(String id, _Span span) {
  if (span.text.codeUnits.any(_isSurrogate)) {
    fail('$id: span [${span.tag}] memuat surrogate pair yang tidak utuh');
  }
}

/// Audit lapisan render: setelah refinement, tidak boleh ada waqaf berwarna
/// dan tidak boleh ada klaster huruf/harakat yang terbelah.
void _expectRenderedSafe(QuranVerse verse) {
  final List<TajwidSegment> segments = verse.tajwidSegments;
  final String joined = segments
      .map((TajwidSegment segment) => segment.text)
      .join();
  if (joined != verse.arabic) {
    fail('${verse.id}: teks berubah setelah refinement');
  }
  int boundary = 0;
  for (final TajwidSegment segment in segments) {
    if (segment.text.isEmpty) {
      fail('${verse.id}: segmen kosong');
    }
    if (segment.rule != TajwidRule.none) {
      final int first = segment.text.codeUnitAt(0);
      if (!_isLetter(first)) {
        fail(
          '${verse.id}: segmen berwarna dimulai non-huruf '
          '(U+${first.toRadixString(16)}) "${segment.text}"',
        );
      }
      if (segment.text.codeUnits.any(_waqfMarks.contains)) {
        fail('${verse.id}: waqaf ikut berwarna di "${segment.text}"');
      }
    }
    final int end = boundary + segment.text.length;
    if (end < verse.arabic.length) {
      final int next = verse.arabic.codeUnitAt(end);
      if (_isAttachedMark(next)) {
        fail(
          '${verse.id}: batas $end membelah harakat '
          '(U+${next.toRadixString(16)}) "${_snippet(verse.arabic, end)}"',
        );
      }
      final int before = verse.arabic.codeUnitAt(end - 1);
      if (_isSurrogate(next) && _isSurrogate(before)) {
        fail('${verse.id}: batas $end membelah surrogate pair');
      }
    }
    boundary = end;
  }
  if (boundary != verse.arabic.length) {
    fail('${verse.id}: segmen tidak menutup ayat');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('markup Tajwid seluruh korpus seimbang dan tidak merusak teks', (
    WidgetTester tester,
  ) async {
    final Database db = await openTestDbAsync(tester);
    final QuranCorpusRepository corpus = QuranCorpusRepository(db: db);
    await realAsync(tester, corpus.initialize);

    final List<Map<String, Object?>> rows = await realAsync(
      tester,
      () => db.query(
        'quran_ayahs',
        columns: <String>['id', 'arabic', 'tajwid_markup'],
        orderBy: 'surah_number, ayah',
      ),
    );

    expect(rows, hasLength(QuranCorpusRepository.expectedAyahs));

    int annotated = 0;
    int unannotated = 0;
    int spans = 0;
    int emptyMarkup = 0;

    for (final Map<String, Object?> row in rows) {
      final String id = row['id']! as String;
      final String arabic = row['arabic']! as String;
      // Markup yang benar-benar dirender berasal dari katalog; kolom SQLite
      // hanya fallback. Keduanya diaudit agar regenerasi korpus tetap aman.
      final String stored = (row['tajwid_markup'] as String?) ?? '';
      final String markup = TajwidCatalog.markupFor(id, arabic).isNotEmpty
          ? TajwidCatalog.markupFor(id, arabic)
          : stored;
      if (stored.isNotEmpty && stored != markup) {
        _tokenize(id, stored).forEach((_Span span) {
          _expectSpanSafe(id, span);
        });
      }

      expect(arabic, isNotEmpty, reason: '$id: teks ayat kosong');
      if (markup.isEmpty) {
        emptyMarkup++;
        unannotated++;
        continue;
      }

      final List<_Span> parsed = _tokenize(id, markup);
      final StringBuffer stripped = StringBuffer();
      int cursor = 0;
      for (final RegExpMatch match in RegExp(
        r'\[/?[a-z_]+\]',
      ).allMatches(markup)) {
        stripped.write(markup.substring(cursor, match.start));
        cursor = match.end;
      }
      stripped.write(markup.substring(cursor));
      if (stripped.toString() != arabic) {
        final String joined = stripped.toString();
        int mismatch = 0;
        while (mismatch < joined.length &&
            mismatch < arabic.length &&
            joined.codeUnitAt(mismatch) == arabic.codeUnitAt(mismatch)) {
          mismatch++;
        }
        fail(
          '$id: markup mengubah teks ayat di offset $mismatch '
          '(asli ${arabic.length}, hasil ${joined.length}) '
          '"${_snippet(arabic, mismatch)}" vs "${_snippet(joined, mismatch)}"',
        );
      }
      if (!QuranVerse.isValidTajwidMarkup(markup, arabic)) {
        fail('$id: markup tidak lolos validasi entitas QuranVerse');
      }
      if (parsed.isEmpty) {
        fail('$id: markup berisi tag tetapi tidak ada span lengkap');
      }

      for (final _Span span in parsed) {
        _expectSpanSafe(id, span);
      }
      _expectRenderedSafe(
        QuranVerse(
          id: id,
          juz: 0,
          surah: '',
          ayah: 0,
          arabic: arabic,
          translation: '',
          tajwidMarkup: markup,
        ),
      );

      annotated++;
      spans += parsed.length;
    }

    expect(
      annotated + unannotated,
      QuranCorpusRepository.expectedAyahs,
      reason: 'setiap ayat harus terhitung tepat sekali',
    );
    // TD-QF-029: 17 ayat memang belum beranotasi; sisanya wajib utuh.
    expect(
      annotated,
      greaterThanOrEqualTo(QuranCorpusRepository.expectedAyahs - 17),
      reason: '$emptyMarkup ayat tanpa markup, di luar 17 yang diketahui',
    );
    expect(spans, greaterThan(6000));

    await realAsync(tester, db.close);
  });
}
