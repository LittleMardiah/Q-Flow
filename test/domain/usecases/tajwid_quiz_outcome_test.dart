import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/domain/usecases/tajwid_quiz_outcome.dart';

void main() {
  group('TajwidQuizOutcome', () {
    test('computes rounded accuracy and clear wrong labels', () {
      const TajwidQuizOutcome outcome = TajwidQuizOutcome(
        correct: 6,
        total: 8,
        wrong: 2,
      );

      expect(outcome.accuracyPercent, 75);
      expect(outcome.accuracyLabel, '75%');
      expect(outcome.correctLabel, '6 / 8 benar');
      expect(outcome.wrongLabel, '2 soal salah');
      expect(outcome.summaryLabel, '6 dari 8 benar · 2 perlu diulang.');
    });

    test('handles perfect and empty sessions deterministically', () {
      const TajwidQuizOutcome perfect = TajwidQuizOutcome(
        correct: 8,
        total: 8,
        wrong: 0,
      );
      const TajwidQuizOutcome empty = TajwidQuizOutcome(
        correct: 0,
        total: 0,
        wrong: 0,
      );

      expect(perfect.accuracyPercent, 100);
      expect(perfect.wrongLabel, '0 soal salah');
      expect(empty.accuracyPercent, 0);
      expect(empty.summaryLabel, '0 dari 0 benar · 0 perlu diulang.');
    });
  });
}
