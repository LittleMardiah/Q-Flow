import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';

QuranVerse _verse(String arabic, String markup) {
  return QuranVerse(
    id: 'test:1',
    juz: 1,
    surah: 'Test',
    ayah: 1,
    arabic: arabic,
    translation: 'Test',
    tajwidMarkup: markup,
  );
}

List<String> _colored(QuranVerse verse) {
  return verse.tajwidSegments
      .where((TajwidSegment segment) => segment.rule != TajwidRule.none)
      .map((TajwidSegment segment) => segment.text)
      .toList(growable: false);
}

bool _isAttachedMark(int code) {
  return (code >= 0x064B && code <= 0x065F) ||
      code == 0x0670 ||
      (code >= 0x06E1 && code <= 0x06E8) ||
      (code >= 0x08D3 && code <= 0x08FF);
}

/// Batas segmen tidak boleh membelah surrogate pair atau memisahkan harakat
/// dari huruf induknya.
void _expectClusterSafe(String text, List<TajwidSegment> segments) {
  expect(segments.map((TajwidSegment s) => s.text).join(), text);
  expect(segments.every((TajwidSegment s) => s.text.isNotEmpty), isTrue);
  int boundary = 0;
  for (final TajwidSegment segment in segments) {
    if (boundary > 0 && boundary < text.length) {
      final int code = text.codeUnitAt(boundary);
      expect(
        _isAttachedMark(code),
        isFalse,
        reason: 'batas $boundary memisahkan harakat pada ${segment.text}',
      );
      final int before = text.codeUnitAt(boundary - 1);
      expect(
        code >= 0xDC00 &&
            code <= 0xDFFF &&
            before >= 0xD800 &&
            before <= 0xDBFF,
        isFalse,
        reason: 'batas $boundary membelah surrogate pair',
      );
    }
    boundary += segment.text.length;
  }
  expect(boundary, text.length);
}

void main() {
  test(
    'qalqalah only colors the sakin qalqalah letter, not the whole word',
    () {
      const String arabic = 'سَبْعَ';
      final QuranVerse verse = _verse(arabic, '[qalqalah]سَبْعَ[/qalqalah]');

      expect(_colored(verse), <String>['بْ']);
      expect(
        verse.tajwidSegments
            .map((TajwidSegment segment) => segment.text)
            .join(),
        arabic,
      );
    },
  );

  test('ikhfa colors tanwin and the following ikhfa letter only', () {
    const String arabic = 'سَمَاوَاتٍ طِبَاقًا';
    final QuranVerse verse = _verse(
      arabic,
      '[ikhfa]سَمَاوَاتٍ طِبَاقًا[/ikhfa]',
    );

    expect(_colored(verse), <String>['تٍ', 'طِ']);
    expect(
      verse.tajwidSegments.map((TajwidSegment segment) => segment.text).join(),
      arabic,
    );
  });

  test('ikhfa colors bare nun and the following letter, not the phrase', () {
    const String arabic = 'مِن تَفَاوُتٍ';
    final QuranVerse verse = _verse(arabic, '[ikhfa]مِن تَفَاوُتٍ[/ikhfa]');

    expect(_colored(verse), <String>['ن', 'تَ']);
  });

  test('idgham colors tanwin with its alif and the following letter only', () {
    const String arabic = 'طِبَاقًا ۖ مَّا';
    final QuranVerse verse = _verse(
      arabic,
      '[idgham_bighunnah]طِبَاقًا ۖ مَّا[/idgham_bighunnah]',
    );

    expect(_colored(verse), <String>['قًا', 'مَّ']);
    expect(
      verse.tajwidSegments.map((TajwidSegment segment) => segment.text).join(),
      arabic,
    );
  });

  test('izhar colors nun sukun and the halqi letter only', () {
    const String arabic = 'أَنْعَمْتَ';
    final QuranVerse verse = _verse(
      arabic,
      '[izhar_halqi]أَنْعَمْتَ[/izhar_halqi]',
    );

    expect(_colored(verse), <String>['نْعَ']);
  });

  test('mad colors the mad letter with its lengthening vowel only', () {
    const String arabic = 'قَالَ';
    final QuranVerse verse = _verse(arabic, '[mad]قَالَ[/mad]');

    expect(_colored(verse), <String>['قَا']);
  });

  test('already precise annotations keep their exact spans', () {
    final QuranVerse precise = _verse('سَبْعَ', 'سَ[qalqalah]بْ[/qalqalah]عَ');
    expect(_colored(precise), <String>['بْ']);
    expect(
      precise.tajwidSegments
          .map((TajwidSegment segment) => segment.text)
          .join(),
      'سَبْعَ',
    );

    final QuranVerse ikhfa = _verse('نفَاقٌ', '[ikhfa]نفَ[/ikhfa]اقٌ');
    expect(_colored(ikhfa), hasLength(1));
    expect(
      ikhfa.tajwidSegments.map((TajwidSegment segment) => segment.text).join(),
      'نفَاقٌ',
    );
  });

  test('refinement never changes the verse text or introduces gaps', () {
    const String arabic = 'فَأَمَّا مَن ثَقُلَتْ مَوَازِينُهُ';
    final QuranVerse verse = _verse(
      arabic,
      '[ghunnah]فَأَمَّا[/ghunnah] [ikhfa]مَن ثَقُلَتْ[/ikhfa] '
      'مَوَازِينُهُ',
    );
    final List<TajwidSegment> segments = verse.tajwidSegments;

    expect(
      segments.map((TajwidSegment segment) => segment.text).join(),
      arabic,
    );
    expect(
      segments.every((TajwidSegment segment) => segment.text.isNotEmpty),
      isTrue,
    );
    expect(_colored(verse), <String>['مَّ', 'ن', 'ثَ']);
  });

  test('waqf attached to tanwin alif stays uncolored', () {
    const String arabic = 'طِبَاقٗاۖ مَّا';
    final QuranVerse verse = _verse(
      arabic,
      '[idgham_bighunnah]طِبَاقٗاۖ مَّا[/idgham_bighunnah]',
    );

    expect(_colored(verse), <String>['قٗا', 'مَّ']);
    expect(
      verse.tajwidSegments.any(
        (TajwidSegment segment) =>
            segment.rule == TajwidRule.none && segment.text.contains('ۖ'),
      ),
      isTrue,
    );
    _expectClusterSafe(arabic, verse.tajwidSegments);
  });

  test('waqf and double spaces between iqlab letters stay uncolored', () {
    const String arabic = 'مِنْۖ  بَعْدِ';
    final QuranVerse verse = _verse(arabic, '[iqlab]مِنْۖ  بَعْدِ[/iqlab]');

    expect(_colored(verse), <String>['نْ', 'بَ']);
    expect(
      verse.tajwidSegments
          .where((TajwidSegment segment) => segment.rule != TajwidRule.none)
          .any((TajwidSegment segment) => segment.text.contains('ۖ')),
      isFalse,
    );
    _expectClusterSafe(arabic, verse.tajwidSegments);
  });

  test('waqf between ikhfa letters does not merge the colored spans', () {
    const String arabic = 'مِن ۚ تَفَاوُتٍ';
    final QuranVerse verse = _verse(arabic, '[ikhfa]مِن ۚ تَفَاوُتٍ[/ikhfa]');

    expect(_colored(verse), <String>['ن', 'تَ']);
    _expectClusterSafe(arabic, verse.tajwidSegments);
  });

  test('small waqf attached after sukun stays uncolored', () {
    const String arabic = 'مَنۡۜ رَاقٖ';
    final QuranVerse verse = _verse(arabic, '[idgham]مَنۡۜ رَاقٖ[/idgham]');

    expect(_colored(verse), <String>['نۡ', 'رَ']);
    _expectClusterSafe(arabic, verse.tajwidSegments);
  });

  test('superscript alef stays attached to its base in a mad span', () {
    const String arabic = 'ٱلرَّحْمَٰنِ';
    final QuranVerse verse = _verse(arabic, '[mad]ٱلرَّحْمَٰنِ[/mad]');

    expect(_colored(verse), <String>['مَٰ']);
    _expectClusterSafe(arabic, verse.tajwidSegments);
  });

  test('hamzah washal and alif maqsurah survive refinement byte-for-byte', () {
    const String arabic = 'ٱلْحَمْدُ لِلَّهِ رَبِّ ٱلْعَٰلَمِينَ';
    final QuranVerse verse = _verse(
      arabic,
      'ٱلْحَمْدُ لِلَّهِ رَبِّ [mad]ٱلْعَٰلَمِينَ[/mad]',
    );

    expect(_colored(verse), <String>['عَٰ']);
    _expectClusterSafe(arabic, verse.tajwidSegments);

    const String maqsurah = 'مِنْ هُدًى';
    final QuranVerse izhar = _verse(
      maqsurah,
      '[izhar_halqi]مِنْ هُدًى[/izhar_halqi]',
    );
    expect(_colored(izhar), <String>['نْ', 'هُ']);
    _expectClusterSafe(maqsurah, izhar.tajwidSegments);
  });

  test('stacked shadda, harakat, and maddah remain one grapheme cluster', () {
    const String arabic = 'إِنَّ آمَنُوا';
    final QuranVerse ghunnah = _verse(
      arabic,
      'إِ[ghunnah]نَّ[/ghunnah] آمَنُوا',
    );
    expect(_colored(ghunnah), <String>['نَّ']);
    _expectClusterSafe(arabic, ghunnah.tajwidSegments);

    const String maddah = 'قَآلَ';
    final QuranVerse mad = _verse(maddah, '[mad]قَآلَ[/mad]');
    expect(_colored(mad), <String>['قَآ']);
    _expectClusterSafe(maddah, mad.tajwidSegments);
  });

  test('a non-BMP grapheme is never split by refinement boundaries', () {
    const String arabic = 'قَالَ 😀';
    final QuranVerse verse = _verse(arabic, '[mad]قَالَ 😀[/mad]');

    expect(_colored(verse), <String>['قَا']);
    expect(
      verse.tajwidSegments.any(
        (TajwidSegment segment) => segment.text.contains('😀'),
      ),
      isTrue,
    );
    _expectClusterSafe(arabic, verse.tajwidSegments);
  });

  test('annotation ending before a mark keeps the mark with its base', () {
    const String arabic = 'إِنسَٰنُ';
    final QuranVerse verse = _verse(arabic, '[ikhfa]إِنسَ[/ikhfa]ٰنُ');

    _expectClusterSafe(arabic, verse.tajwidSegments);
    expect(
      verse.tajwidSegments
          .where((TajwidSegment segment) => segment.rule != TajwidRule.none)
          .map((TajwidSegment segment) => segment.text)
          .join(),
      'نسَٰ',
    );
  });

  test('target cluster past the annotation is not colored twice', () {
    const String arabic =
        'فَقَدۡ كَذَّبُواْ بِٱلۡحَقِّ لَمَّا جَآءَهُمۡ فَسَوۡفَ يَأۡتِيهِمۡ '
        'أَنۢبَـٰٓؤُاْ مَا كَانُواْ بِهِۦ يَسۡتَهۡزِءُونَ';
    const String markup =
        'فَقَ[qalqalah]دۡ[/qalqalah] كَذَّبُواْ بِٱلۡحَقِّ لَ[ghunnah]مَّ[/ghunnah]'
        '[mad]ا[/mad] جَآءَهُمۡ فَسَوۡفَ يَأۡتِ[mad]ي[/mad]هِمۡ أَ'
        '[iqlab]نۢبَ[/iqlab]ـٰٓؤُاْ مَ[mad]ا[/mad] كَ[mad]ا[/mad]نُواْ بِهِۦ '
        'يَسۡتَهۡزِءُ[mad]و[/mad]نَ';
    final QuranVerse verse = _verse(arabic, markup);
    final List<TajwidSegment> segments = verse.tajwidSegments;

    _expectClusterSafe(arabic, segments);
    expect(
      segments.map((TajwidSegment segment) => segment.text).join(),
      arabic,
    );
    expect(
      segments
          .map((TajwidSegment segment) => segment.text)
          .join()
          .split('ـٰٓ')
          .length,
      2,
    );
  });

  test('invalid markup still falls back to one clean span', () {
    final QuranVerse verse = _verse('بِسْمِ', '[mad]بِس[/mad]');
    expect(verse.tajwidSegments, hasLength(1));
    expect(verse.tajwidSegments.single.rule, TajwidRule.none);
  });
}
