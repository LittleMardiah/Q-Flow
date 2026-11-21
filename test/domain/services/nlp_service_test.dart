import 'package:flutter_test/flutter_test.dart';

import 'package:q_flow/domain/services/harakat_stripper.dart';
import 'package:q_flow/data/repositories/review_repository_impl.dart';
import 'package:q_flow/domain/services/levenshtein_calculator.dart';
import 'package:q_flow/domain/services/text_matcher_service.dart';
import 'package:q_flow/domain/services/cloze_parser.dart';
import 'package:q_flow/domain/services/cloze_matcher.dart';

void main() {
  group('HarakatStripper', () {
    test('A1: strips FATHA (U+064E): كِتَاب -> كتاب', () {
      const input = 'كِتَاب';
      const expected = 'كتاب';
      expect(HarakatStripper.strip(input), expected);
      expect(HarakatStripper.hasHarakat(input), isTrue);
      expect(HarakatStripper.hasHarakat(expected), isFalse);
    });

    test('A2: strips DAMMA (U+064F): مُحَمَّد -> محمد', () {
      const input = 'مُحَمَّد';
      const expected = 'محمد';
      expect(HarakatStripper.strip(input), expected);
    });

    test('A3: strips KASRA (U+0650): بِسْم -> بسم', () {
      const input = 'بِسْم';
      const expected = 'بسم';
      expect(HarakatStripper.strip(input), expected);
    });

    test(
      'A4: strips SHADDA + FATHA (U+0651 + U+064E): الرَّحْمَٰن -> الرحمن',
      () {
        const input = 'الرَّحْمَٰن';
        const expected = 'الرحمن';
        expect(HarakatStripper.strip(input), expected);
      },
    );

    test('A5: strips SUKUN (U+0652): يَوْم -> يوم', () {
      const input = 'يَوْم';
      const expected = 'يوم';
      expect(HarakatStripper.strip(input), expected);
    });

    test('A6: strips TANWIN (U+064B, U+064C, U+064D): رَحْمَٰنً -> رحمن', () {
      const input = 'رَحْمَٰنً';
      const expected = 'رحمن';
      expect(HarakatStripper.strip(input), expected);
    });

    test('A7: strips SUPERSCRIPT ALEF (U+0670): الرَّحْمَٰن -> الرحمن', () {
      const input = 'الرَّحْمَٰن';
      const expected = 'الرحمن';
      expect(HarakatStripper.strip(input), expected);
    });

    test('A8: strips MADDAH ABOVE (U+0653): آٰ -> آ', () {
      const input = 'آٰ';
      const expected = 'آ';
      expect(HarakatStripper.strip(input), expected);
    });

    test('A9: handles ALEF WASLA (U+0671) gracefully (preserved)', () {
      const input = '\u0671لله';
      expect(HarakatStripper.strip(input), input);
      expect(HarakatStripper.hasHarakat(input), isFalse);
    });

    test('A10: strips multiple harakat per letter: كِتَّابٌ -> كتاب', () {
      const input = 'كِتَّابٌ';
      const expected = 'كتاب';
      expect(HarakatStripper.strip(input), expected);
    });

    test('A11: text without harakat unchanged: كتاب -> كتاب', () {
      const input = 'كتاب';
      expect(HarakatStripper.strip(input), input);
    });

    test('A12: empty string stays empty', () {
      expect(HarakatStripper.strip(''), '');
    });

    test('A13: only harakat (no letters) strips to empty', () {
      const input = '\u0651\u064E\u064B';
      expect(HarakatStripper.strip(input), '');
      expect(HarakatStripper.hasHarakat(input), isTrue);
    });

    test('A14: harakat at start, middle and end of word: َكَتَبَ -> كتب', () {
      const input = 'َكَتَبَ';
      const expected = 'كتب';
      expect(HarakatStripper.strip(input), expected);
    });

    test(
      'A15: harakat in mixed Arabic + Latin text: Hello مُحَمَّد -> Hello محمد',
      () {
        const input = 'Hello مُحَمَّد';
        const expected = 'Hello محمد';
        expect(HarakatStripper.strip(input), expected);
      },
    );
  });

  group('LevenshteinCalculator.distance', () {
    test('B1: identical strings have distance 0', () {
      expect(LevenshteinCalculator.distance('cat', 'cat'), 0);
    });

    test('B2: one insertion: cat -> cats = 1', () {
      expect(LevenshteinCalculator.distance('cat', 'cats'), 1);
    });

    test('B3: one deletion: cats -> cat = 1', () {
      expect(LevenshteinCalculator.distance('cats', 'cat'), 1);
    });

    test('B4: one substitution: cat -> hat = 1', () {
      expect(LevenshteinCalculator.distance('cat', 'hat'), 1);
    });

    test('B5: Arabic typo: كتاب -> كتب = 1 (deletion)', () {
      expect(LevenshteinCalculator.distance('كتاب', 'كتب'), 1);
    });

    test('B6: Arabic multiple edits: كتب -> مكتبة = 2', () {
      expect(LevenshteinCalculator.distance('كتب', 'مكتبة'), 2);
    });
  });

  group('LevenshteinCalculator.ratio', () {
    test('C1: identical strings have ratio 1.0', () {
      expect(
        LevenshteinCalculator.ratio('hello', 'hello'),
        closeTo(1.0, 0.001),
      );
    });

    test('C2: one edit in a 5-char word: hello/hallo = 0.9', () {
      expect(
        LevenshteinCalculator.ratio('hello', 'hallo'),
        closeTo(0.9, 0.001),
      );
    });

    test('C3: completely different words: abc/xyz = 0.5 (low ratio)', () {
      expect(LevenshteinCalculator.ratio('abc', 'xyz'), closeTo(0.5, 0.001));
    });

    test('C4: empty strings have ratio 1.0', () {
      expect(LevenshteinCalculator.ratio('', ''), closeTo(1.0, 0.001));
    });
  });

  group('Match threshold rules (TextMatcher)', () {
    test('D1: RULE 1 ratio >= 0.95 -> is_match true', () {
      final result = TextMatcher.match('كتاب', 'كتاب');
      expect(result.isMatch, isTrue);
      expect(result.distance, 0);
      expect(result.ratio, closeTo(1.0, 0.001));
      expect(result.matchedByRule, 'RULE_1_HIGH_RATIO');
    });

    test('D2: RULE 2 ratio >= 0.85 AND distance <= 2 -> is_match true', () {
      final result = TextMatcher.match('كتاب', 'كتب');
      expect(result.isMatch, isTrue);
      expect(result.distance, 1);
      expect(result.matchedByRule, 'RULE_2_THRESHOLD_DISTANCE');
    });

    test('D3: no match ratio < 0.85 AND distance > 2 -> is_match false', () {
      final result = TextMatcher.match('الله', 'محمد');
      expect(result.isMatch, isFalse);
      expect(result.matchedByRule, 'RULE_3_NO_MATCH');
    });

    test('D4: no match ratio >= 0.85 BUT distance > 2 -> is_match false', () {
      final result = TextMatcher.match('abcdefghijkl', 'abcXYZghijkl');
      expect(result.isMatch, isFalse);
      expect(result.matchedByRule, 'RULE_3_NO_MATCH');
    });

    test('D5: harakat-stripped match: كِتَاب vs كتاب -> match', () {
      final result = TextMatcher.match('كِتَاب', 'كتاب');
      expect(result.isMatch, isTrue);
      expect(result.cleanedUser, 'كتاب');
      expect(result.cleanedExpected, 'كتاب');
    });

    test('D6: MatchResult carries cleaned fields and confidence', () {
      final result = TextMatcher.match('  كِتَاب  ', 'كتاب');
      expect(result.isMatch, isTrue);
      expect(result.cleanedUser, 'كتاب');
      expect(result.cleanedExpected, 'كتاب');
      expect(result.confidence, closeTo(1.0, 0.001));
    });
  });

  group('ReviewRepositoryImpl.validateAnswer', () {
    test('R1: matches registered expected answer via cardId', () {
      final repo = ReviewRepositoryImpl()
        ..registerExpectedAnswer('card-1', 'كتاب');
      final result = repo.validateAnswer('card-1', 'كِتَاب');
      expect(result.isMatch, isTrue);
    });

    test('R2: throws when no expected answer is known', () {
      final repo = ReviewRepositoryImpl();
      expect(() => repo.validateAnswer('card-X', 'كتاب'), throwsArgumentError);
    });
  });

  group('ClozeDeletionParser.parse', () {
    test('E1: Parse single cloze: [Paris]', () {
      final clozes = ClozeDeletionParser.parse('The capital is [Paris]');
      expect(clozes, hasLength(1));
      expect(clozes[0].expectedAnswer, 'Paris');
      expect(clozes[0].index, 0);
      expect(clozes[0].startPosition, 'The capital is '.length);
      expect(clozes[0].endPosition, 'The capital is [Paris]'.length);
    });

    test('E2: Parse multiple clozes: [France] [Paris]', () {
      final clozes = ClozeDeletionParser.parse(
        'Country is [France], capital is [Paris]',
      );
      expect(clozes, hasLength(2));
      expect(clozes[0].expectedAnswer, 'France');
      expect(clozes[0].index, 0);
      expect(clozes[1].expectedAnswer, 'Paris');
      expect(clozes[1].index, 1);
    });
  });

  group('ClozeDeletionParser.generatePrompt', () {
    test('E3: Generate prompt with underscores', () {
      final prompt = ClozeDeletionParser.generatePrompt(
        'The capital is [Paris]',
      );
      expect(prompt, 'The capital is _____');
      expect(
        ClozeDeletionParser.generatePrompt('[France] [Paris]'),
        '______ _____',
      );
    });

    test('E4: No cloze detected', () {
      expect(ClozeDeletionParser.hasCloze('The capital is Paris'), isFalse);
      expect(ClozeDeletionParser.parse('The capital is Paris'), isEmpty);
    });
  });

  group('ClozeDeletionParser helpers', () {
    test('E5: hasCloze returns true when brackets present', () {
      expect(ClozeDeletionParser.hasCloze('The capital is [Paris]'), isTrue);
    });

    test('E6: extractAnswers returns bracket contents', () {
      expect(ClozeDeletionParser.extractAnswers('[France] [Paris]'), [
        'France',
        'Paris',
      ]);
    });
  });

  group('ClozeMatcher.matchCloze', () {
    test('E7: Cloze match validation - correct answer', () {
      final result = ClozeMatcher.matchCloze('Paris', 'The capital is [Paris]');
      expect(result.isMatch, isTrue);
      expect(result.clozesInCard, 1);
      expect(result.clozesAnswered, 1);
      expect(result.matchResult[0]!.isMatch, isTrue);
    });

    test('E8: Cloze match validation - incorrect answer', () {
      final result = ClozeMatcher.matchCloze(
        'London',
        'The capital is [Paris]',
      );
      expect(result.isMatch, isFalse);
      expect(result.clozesInCard, 1);
      expect(result.clozesAnswered, 0);
      expect(result.matchResult[0]!.isMatch, isFalse);
    });

    test('E9: Cloze match validation - all clozes must match', () {
      final result = ClozeMatcher.matchCloze(
        'France Paris',
        'Country is [France], capital is [Paris]',
      );
      expect(result.isMatch, isTrue);
      expect(result.clozesInCard, 2);
      expect(result.clozesAnswered, 2);
    });
  });
}
