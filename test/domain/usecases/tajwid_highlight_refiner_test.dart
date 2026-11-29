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

  test('invalid markup still falls back to one clean span', () {
    final QuranVerse verse = _verse('بِسْمِ', '[mad]بِس[/mad]');
    expect(verse.tajwidSegments, hasLength(1));
    expect(verse.tajwidSegments.single.rule, TajwidRule.none);
  });
}
