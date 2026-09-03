import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/domain/services/harakat_stripper.dart';
import 'package:q_flow/domain/services/levenshtein_calculator.dart';
import 'package:q_flow/domain/services/text_matcher_service.dart';

/// Benchmark text matching Phase 2 (Roadmap Day 15)
///
/// Mengukur latensi gabungan harakat stripping + Levenshtein (ratio) pada
/// teks Arab ~100 karakter. Target roadmap: rata-rata < 10ms per operasi.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const int iterations = 1000;

  test('Harakat stripping + Levenshtein ratio <10ms (avg)', () {
    final String arabicText =
        _buildArabicText(100);
    final String variant = '${arabicText.substring(0, 97)}م';

    // Pastikan fixture bermakna (punya harakat dan bukan identik penuh).
    expect(HarakatStripper.hasHarakat(arabicText), isTrue);
    expect(arabicText.length, greaterThanOrEqualTo(100));

    final List<double> samples = <double>[];
    for (int i = 0; i < iterations; i++) {
      final Stopwatch sw = Stopwatch()..start();

      final String strippedUser = HarakatStripper.strip(arabicText);
      final String strippedExpected = HarakatStripper.strip(variant);
      final int distance =
          LevenshteinCalculator.distance(strippedUser, strippedExpected);
      final double ratio = LevenshteinCalculator.clampRatio(
        LevenshteinCalculator.ratio(strippedUser, strippedExpected),
      );

      sw.stop();
      samples.add(sw.elapsedMicroseconds / 1000.0);

      // Sanity: hasil komputasi konsisten tiap iterasi.
      expect(distance, greaterThanOrEqualTo(0));
      expect(ratio, inInclusiveRange(0.0, 1.0));
    }

    final double meanMs = samples.reduce((a, b) => a + b) / samples.length;
    final double p95Ms = _percentile(samples, 0.95);

    debugPrint(
      'Text matching benchmark: n=$iterations avg=${meanMs.toStringAsFixed(3)}ms '
      'p95=${p95Ms.toStringAsFixed(3)}ms (target <10ms avg)',
    );

    expect(
      meanMs,
      lessThan(10.0),
      reason: 'avg ${meanMs.toStringAsFixed(3)}ms harus < 10ms',
    );
  });

  test('TextMatcher.match full pipeline <10ms (avg)', () {
    final String userInput =
        'بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ الْحَمْدُ لِلَّهِ رَبِّ الْعَالَمِينَ';
    final String expected =
        'بسم الله الرحمن الرحيم الحمد لله رب العالمين';

    final List<double> samples = <double>[];
    for (int i = 0; i < iterations; i++) {
      final Stopwatch sw = Stopwatch()..start();

      final result = TextMatcher.match(userInput, expected);

      sw.stop();
      samples.add(sw.elapsedMicroseconds / 1000.0);

      expect(result.isMatch, isTrue);
      expect(result.distance, greaterThanOrEqualTo(0));
    }

    final double meanMs = samples.reduce((a, b) => a + b) / samples.length;

    debugPrint(
      'TextMatcher pipeline benchmark: n=$iterations '
      'avg=${meanMs.toStringAsFixed(3)}ms (target <10ms)',
    );

    expect(
      meanMs,
      lessThan(10.0),
      reason: 'avg ${meanMs.toStringAsFixed(3)}ms harus < 10ms',
    );
  });
}

String _buildArabicText(int chars) {
  const String a = 'بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ ';
  final StringBuffer sb = StringBuffer();
  while (sb.length < chars) {
    sb.write(a);
  }
  return sb.toString().substring(0, chars);
}

double _percentile(List<double> samples, double p) {
  final List<double> sorted = <double>[...samples]..sort();
  final int index = (p * (sorted.length - 1)).floor();
  return sorted[index];
}
