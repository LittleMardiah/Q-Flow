import 'package:q_flow/domain/entities/card.dart';
import 'package:q_flow/domain/services/text_matcher_service.dart';

class ReviewRepositoryImpl {
  final Map<String, String> _expectedAnswers;

  ReviewRepositoryImpl({Map<String, String>? expectedAnswers})
      : _expectedAnswers = expectedAnswers ?? <String, String>{};

  MatchResult validateAnswer(String cardId, String userAnswer,
      {String? expectedAnswer}) {
    final resolvedExpected = expectedAnswer ?? _expectedAnswers[cardId];
    if (resolvedExpected == null) {
      throw ArgumentError(
        'No expected answer provided for card $cardId. '
        'Pass expectedAnswer or register via addExpectedAnswer().',
      );
    }
    return TextMatcher.match(userAnswer, resolvedExpected);
  }

  bool registerExpectedAnswer(String cardId, String expectedAnswer) {
    _expectedAnswers[cardId] = expectedAnswer;
    return true;
  }

  String? expectedAnswerOf(Card card) => _expectedAnswers[card.id];
}
