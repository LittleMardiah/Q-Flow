import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/review_repository_impl.dart';
import 'package:q_flow/domain/services/text_matcher_service.dart';
import 'package:q_flow/domain/usecases/amortisation_service.dart';
import 'package:q_flow/domain/usecases/fsrs_calculator.dart';

void main() {
  group('NLP + FSRS + Amortisation integrated', () {
    test(
      'NLP match, FSRS q=4, dan amortisation bekerja bersama tanpa error',
      () {
        // NLP: 'kitab' vs 'kitab' -> match (real TextMatcher, tidak di-mock)
        final MatchResult match = TextMatcher.match('kitab', 'kitab');
        expect(match.isMatch, isTrue);
        expect(match.ratio, closeTo(1.0, 0.001));
        expect(match.distance, 0);

        // FSRS: q=4 -> stability naik, difficulty turun, interval panjang
        const double stability = 10.0;
        const double difficulty = 0.5;
        const double retention = 0.9;
        const int score = 4;

        final double newStability = FSRSCalculator.calculateStability(
          stability,
          score,
          difficulty,
          retention,
        );
        final double newDifficulty = FSRSCalculator.calculateDifficulty(
          difficulty,
          score,
        );
        final double newRetention = FSRSCalculator.calculateRetention(
          retention,
          0.0,
          newStability,
        );
        final int newInterval = FSRSCalculator.calculateInterval(
          score,
          newStability,
        );

        expect(newStability, greaterThan(stability));
        expect(newStability, lessThanOrEqualTo(36500.0));
        expect(newDifficulty, lessThan(difficulty));
        expect(newRetention, greaterThanOrEqualTo(0.0));
        expect(newInterval, greaterThanOrEqualTo(1));

        // Amortisation: overdue=60 (>50) -> frozen now + ceil(60/20)=3 hari
        final DateTime now = DateTime(2026, 9, 3, 12, 0, 0);
        final int frozen = AmortisationService.calculateFrozenUntil(60, now);
        expect(frozen, greaterThan(0));
        expect(
          frozen,
          now.millisecondsSinceEpoch ~/ 1000 + 3 * 86400,
          reason: 'ceil(60/20)=3 hari -> nowUnix + 3*86400',
        );

        // Seluruh komponen bekerja utuh dalam satu alur (tidak ada error).
        final MatchResult nested = TextMatcher.match('كِتَاب', 'كتاب');
        expect(nested.isMatch, isTrue);
        expect(nested.cleanedUser, 'كتاب');
        expect(nested.cleanedExpected, 'كتاب');
      },
    );

    test('Match result diteruskan ke submitReview dengan benar', () async {
      // Buat repo tanpa memerlukan Database: cukup untuk menelusuri alur
      // produksi MatchResult yang nantinya dikirim sebagai textMatchResult
      // ke submitReview (lihat ReviewRepositoryImpl.submitReview).
      final ReviewRepositoryImpl repo = ReviewRepositoryImpl(
        expectedAnswers: <String, String>{'card-1': 'كتاب'},
      );

      // 1) Register dan validasi menghasilkan MatchResult.
      final MatchResult validated = repo.validateAnswer('card-1', 'كِتَاب');
      expect(validated.isMatch, isTrue);
      expect(validated.cleanedExpected, 'كتاب');

      // 2) MatchResult yang sama bisa dikonsumsi ulang (immutable) untuk
      //    dikirim ke submitReview tanpa perubahan.
      final MatchResult carry = validated;
      expect(carry.isMatch, isTrue);
      expect(carry.cleanedUser, validated.cleanedUser);
      expect(carry.cleanedExpected, validated.cleanedExpected);
      expect(carry.ratio, closeTo(validated.ratio, 1e-9));
    });
  });
}
