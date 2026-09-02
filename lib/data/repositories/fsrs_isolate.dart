import 'package:flutter/foundation.dart';

import '../../domain/entities/card.dart';
import '../../domain/entities/fsrs_result.dart';
import '../../domain/usecases/fsrs_calculator.dart';

class FSRSIsolate {
  static Future<FSRSUpdateResult> calculateSchedule(
    Card card,
    int userScore,
  ) async {
    return compute(
      _fsrsCalculation,
      <String, dynamic>{
        'card': card.toJson(),
        'userScore': userScore,
      },
    );
  }

  static FSRSUpdateResult _fsrsCalculation(Map<String, dynamic> data) {
    final Card card = Card.fromJson(
      data['card'] as Map<String, dynamic>,
    );
    final int userScore = data['userScore'] as int;

    final double nowRetention = card.retention;
    final double elapsedDays = 0.0;

    final double newStability = FSRSCalculator.calculateStability(
      card.stability,
      userScore,
      card.difficulty,
      nowRetention,
    );

    final double newDifficulty = FSRSCalculator.calculateDifficulty(
      card.difficulty,
      userScore,
    );

    final double newRetention = FSRSCalculator.calculateRetention(
      nowRetention,
      elapsedDays,
      newStability,
    );

    final int newInterval = FSRSCalculator.calculateInterval(
      userScore,
      newStability,
    );

    final int oldRepetitions = card.repetitions;
    int newRepetitions;
    if (userScore >= 3) {
      newRepetitions = oldRepetitions + 1;
    } else {
      newRepetitions = 0;
    }

    final DateTime nextDueDate = DateTime.now().add(
      Duration(days: newInterval),
    );

    return FSRSUpdateResult(
      cardId: card.id,
      newStability: newStability,
      newDifficulty: newDifficulty,
      newRetention: newRetention,
      newInterval: newInterval,
      newRepetitions: newRepetitions,
      nextDueDate: nextDueDate,
    );
  }
}
