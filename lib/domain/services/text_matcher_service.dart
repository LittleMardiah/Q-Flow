import 'package:q_flow/domain/services/harakat_stripper.dart';
import 'package:q_flow/domain/services/levenshtein_calculator.dart';

class MatchResult {
  final bool isMatch;
  final double ratio;
  final int distance;
  final String cleanedUser;
  final String cleanedExpected;
  final double confidence;
  final String matchedByRule;

  const MatchResult({
    required this.isMatch,
    required this.ratio,
    required this.distance,
    required this.cleanedUser,
    required this.cleanedExpected,
    required this.confidence,
    required this.matchedByRule,
  });

  @override
  String toString() =>
      'MatchResult(isMatch: $isMatch, ratio: ${ratio.toStringAsFixed(4)}, '
      'distance: $distance, rule: $matchedByRule, confidence: ${confidence.toStringAsFixed(4)})';
}

class TextMatcher {
  static MatchResult match(
    String userInput,
    String expectedAnswer, {
    double ratioThreshold = 0.95,
    int maxDistance = 2,
  }) {
    final cleanedUser = HarakatStripper.strip(userInput.trim());
    final cleanedExpected = HarakatStripper.strip(expectedAnswer.trim());

    final distance = LevenshteinCalculator.distance(
      cleanedUser,
      cleanedExpected,
    );
    final ratio = LevenshteinCalculator.clampRatio(
      LevenshteinCalculator.ratio(cleanedUser, cleanedExpected),
    );

    // RULE 1: ratio >= threshold (0.95) → match
    if (ratio >= ratioThreshold) {
      return MatchResult(
        isMatch: true,
        ratio: ratio,
        distance: distance,
        cleanedUser: cleanedUser,
        cleanedExpected: cleanedExpected,
        confidence: ratio,
        matchedByRule: 'RULE_1_HIGH_RATIO',
      );
    }

    // RULE 2: ratio >= 0.85 AND distance <= maxDistance (2) → match
    if (ratio >= 0.85 && distance <= maxDistance) {
      return MatchResult(
        isMatch: true,
        ratio: ratio,
        distance: distance,
        cleanedUser: cleanedUser,
        cleanedExpected: cleanedExpected,
        confidence: 0.85 + (ratio - 0.85) * 0.5,
        matchedByRule: 'RULE_2_THRESHOLD_DISTANCE',
      );
    }

    // RULE 3: else → no match
    return MatchResult(
      isMatch: false,
      ratio: ratio,
      distance: distance,
      cleanedUser: cleanedUser,
      cleanedExpected: cleanedExpected,
      confidence: ratio,
      matchedByRule: 'RULE_3_NO_MATCH',
    );
  }
}
