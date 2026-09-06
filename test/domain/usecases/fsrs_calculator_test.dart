import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/domain/usecases/fsrs_calculator.dart';

void main() {
  group('FSRSCalculator.calculateStability', () {
    test('q=5 given difficulty 0.5 retention 0.9 returns ~1.77x multiplier',
        () {
      const double stability = 10.0;
      const double difficulty = 0.5;
      const double retention = 0.9;
      final double result = FSRSCalculator.calculateStability(
        stability,
        5,
        difficulty,
        retention,
      );
      final double expected = stability *
          (2.0 - 0.5 * difficulty - 0.2 * retention);
      expect(result, closeTo(expected, 1e-9));
      expect(result, closeTo(15.7, 1e-9));
    });

    test('q=5 multiplier is clamped to min stability when result below lower '
        'bound', () {
      final double result = FSRSCalculator.calculateStability(
        0.01,
        5,
        0.9,
        0.9,
      );
      expect(result, greaterThanOrEqualTo(1.0));
    });

    test('q=4 (Good) uses 1.6 - 0.4*D - 0.15*R multiplier', () {
      const double stability = 10.0;
      const double difficulty = 0.5;
      const double retention = 0.9;
      final double result = FSRSCalculator.calculateStability(
        stability,
        4,
        difficulty,
        retention,
      );
      final double expected = stability *
          (1.6 - 0.4 * difficulty - 0.15 * retention);
      expect(result, closeTo(expected, 1e-9));
      expect(result, closeTo(12.65, 1e-9));
    });

    test('q=2 (Hard correct) keeps stability unchanged (1.0x multiplier)', () {
      const double stability = 100.0;
      final double result = FSRSCalculator.calculateStability(
        stability,
        2,
        0.5,
        0.9,
      );
      expect(result, closeTo(100.0, 1e-9));
    });

    test('q=3 uses 1.26 multiplier', () {
      const double stability = 100.0;
      final double result = FSRSCalculator.calculateStability(
        stability,
        3,
        0.5,
        0.9,
      );
      expect(result, closeTo(126.0, 1e-9));
    });

    test('q=1 uses 0.6 multiplier', () {
      const double stability = 50.0;
      final double result = FSRSCalculator.calculateStability(
        stability,
        1,
        0.5,
        0.9,
      );
      expect(result, closeTo(30.0, 1e-9));
    });

    test('q=0 uses 0.1 multiplier and resets towards min', () {
      const double stability = 200.0;
      final double result = FSRSCalculator.calculateStability(
        stability,
        0,
        0.5,
        0.9,
      );
      expect(result, closeTo(20.0, 1e-9));
    });

    test('stability is clamped to max 36500', () {
      final double result = FSRSCalculator.calculateStability(
        1e9,
        5,
        0.0,
        0.0,
      );
      expect(result, lessThanOrEqualTo(36500.0));
    });

    test('negative initial stability uses default initial stability', () {
      final double result = FSRSCalculator.calculateStability(
        -1.0,
        3,
        0.5,
        0.9,
      );
      final double expected = 2.2 * 1.26;
      expect(result, closeTo(expected, 1e-9));
    });

    test('stability = 0 clamps result to minimum stability 1.0', () {
      final double result = FSRSCalculator.calculateStability(
        0.0,
        3,
        0.5,
        0.9,
      );
      expect(result, 1.0);
    });
  });

  group('FSRSCalculator.calculateDifficulty', () {
    test('q=5 decreases difficulty by 0.08', () {
      final double result = FSRSCalculator.calculateDifficulty(0.5, 5);
      expect(result, closeTo(0.42, 1e-9));
    });

    test('q=3 keeps difficulty unchanged', () {
      final double result = FSRSCalculator.calculateDifficulty(0.5, 3);
      expect(result, closeTo(0.5, 1e-9));
    });

    test('q=4 (Good) decreases difficulty by 0.04', () {
      final double result = FSRSCalculator.calculateDifficulty(0.5, 4);
      expect(result, closeTo(0.46, 1e-9));
    });

    test('q=2 (Hard correct) increases difficulty by 0.05', () {
      final double result = FSRSCalculator.calculateDifficulty(0.5, 2);
      expect(result, closeTo(0.55, 1e-9));
    });

    test('q=0 increases difficulty by 0.15', () {
      final double result = FSRSCalculator.calculateDifficulty(0.5, 0);
      expect(result, closeTo(0.65, 1e-9));
    });

    test('difficulty is clamped to [0, 1]', () {
      expect(FSRSCalculator.calculateDifficulty(0.97, 0), lessThanOrEqualTo(1.0));
      expect(FSRSCalculator.calculateDifficulty(0.02, 5), greaterThanOrEqualTo(0.0));
    });
  });

  group('FSRSCalculator.calculateRetention', () {
    test('retention decays exponentially with elapsed days / stability', () {
      final double result = FSRSCalculator.calculateRetention(
        0.9,
        10.0,
        20.0,
      );
      final double expected = 0.9 * exp(-0.5) - 0.05;
      expect(result, closeTo(expected, 1e-9));
      expect(result, lessThan(0.9));
      expect(result, greaterThan(0.0));
    });

    test('retention is clamped to [0, 1]', () {
      final double result = FSRSCalculator.calculateRetention(
        0.9,
        100000.0,
        1.0,
      );
      expect(result, greaterThanOrEqualTo(0.0));
    });

    test('zero elapsed days returns retention close to input', () {
      final double result = FSRSCalculator.calculateRetention(
        0.9,
        0.0,
        20.0,
      );
      expect(result, closeTo(0.9 - 0.05, 1e-9));
    });

    test('non-positive stability returns input retention unchanged', () {
      final double result = FSRSCalculator.calculateRetention(
        0.9,
        10.0,
        0.0,
      );
      expect(result, closeTo(0.9, 1e-9));
    });

    test('stability = 0 with any elapsed days returns retention unchanged '
        '(no NaN)', () {
      final double result = FSRSCalculator.calculateRetention(
        0.9,
        1e9,
        0.0,
      );
      expect(result.isNaN, isFalse);
      expect(result, closeTo(0.9, 1e-9));
    });
  });

  group('FSRSCalculator.calculateInterval', () {
    test('score >= 3 uses rounded stability as interval', () {
      final int result = FSRSCalculator.calculateInterval(4, 12.6);
      expect(result, 13);
    });

    test('score < 3 forces interval of 1 day', () {
      final int result = FSRSCalculator.calculateInterval(1, 500.0);
      expect(result, 1);
    });

    test('interval is at least 1 day', () {
      final int result = FSRSCalculator.calculateInterval(3, 0.4);
      expect(result, greaterThanOrEqualTo(1));
    });
  });
}
