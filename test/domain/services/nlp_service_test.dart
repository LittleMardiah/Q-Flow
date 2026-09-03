import 'package:flutter_test/flutter_test.dart';

import 'package:q_flow/domain/services/harakat_stripper.dart';
import 'package:q_flow/domain/services/levenshtein_calculator.dart';

void main() {
  group('HarakatStripper', () {
    test('strips FATHA (U+064E)', () {
      const input = 'بِسْمِ';
      const expected = 'بسم';
      expect(HarakatStripper.strip(input), expected);
      expect(HarakatStripper.hasHarakat(input), isTrue);
      expect(HarakatStripper.hasHarakat(expected), isFalse);
    });

    test('strips SHADDA + FATHA (U+0651 + U+064E)', () {
      const input = 'شَدّ';
      const expected = 'شد';
      expect(HarakatStripper.strip(input), expected);
      expect(HarakatStripper.findHarakat(input).length, 2);
    });

    test('strips SUPERSCRIPT ALEF (U+0670)', () {
      const input = 'بٰن';
      const expected = 'بن';
      expect(HarakatStripper.strip(input), expected);
    });
  });

  group('LevenshteinCalculator', () {
    test('identical strings have distance 0', () {
      expect(LevenshteinCalculator.distance('quran', 'quran'), 0);
      expect(LevenshteinCalculator.ratio('quran', 'quran'), 1.0);
    });

    test('one insertion has distance 1', () {
      expect(LevenshteinCalculator.distance('quran', 'quraan'), 1);
    });

    test('one substitution has distance 1', () {
      expect(LevenshteinCalculator.distance('quran', 'quran'.replaceRange(0, 1, 'k')), 1);
    });
  });
}
