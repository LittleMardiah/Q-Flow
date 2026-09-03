import 'package:q_flow/domain/services/cloze_parser.dart';
import 'package:q_flow/domain/services/text_matcher_service.dart';

class ClozeMatchResult {
  final bool isMatch;
  final Map<int, MatchResult> matchResult;
  final int clozesInCard;
  final int clozesAnswered;

  const ClozeMatchResult({
    required this.isMatch,
    required this.matchResult,
    required this.clozesInCard,
    required this.clozesAnswered,
  });

  @override
  String toString() =>
      'ClozeMatchResult(isMatch: $isMatch, inCard: $clozesInCard, '
      'answered: $clozesAnswered, results: $matchResult)';
}

class ClozeMatcher {
  static ClozeMatchResult matchCloze(String userAnswer, String frontText) {
    final clozes = ClozeDeletionParser.parse(frontText);
    final results = <int, MatchResult>{};
    var clozesAnswered = 0;

    final answers = userAnswer.trim().isEmpty
        ? <String>[]
        : userAnswer.trim().split(RegExp(r'\s+'));

    for (var i = 0; i < clozes.length; i++) {
      final cloze = clozes[i];
      final provided = i < answers.length ? answers[i] : '';
      final matchResult = TextMatcher.match(provided, cloze.expectedAnswer);
      results[cloze.index] = matchResult;
      if (matchResult.isMatch) {
        clozesAnswered++;
      }
    }

    final isMatch = clozes.isNotEmpty && clozesAnswered == clozes.length;

    return ClozeMatchResult(
      isMatch: isMatch,
      matchResult: results,
      clozesInCard: clozes.length,
      clozesAnswered: clozesAnswered,
    );
  }
}
