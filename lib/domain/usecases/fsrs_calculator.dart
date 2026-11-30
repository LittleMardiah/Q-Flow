import 'dart:math';

/// Kalkulator penjadwalan bergaya FSRS untuk MVP Q-Flow.
///
/// PENTING (TD-QF-023): ini adalah pendekatan HEURISTIK, bukan implementasi
/// persamaan FSRS-4.5 penuh. Tidak ada optimizer/fitting parameter, tidak ada
/// state lapse terpisah, dan `calculateRetention` menerima elapsedDays dari
/// pemanggil. Jangan membaca kelas ini sebagai sertifikasi kompatibilitas
/// FSRS-4.5; lihat docs/TECHNICAL DEBT.txt TD-QF-023.
class FSRSCalculator {
  static const double _minStability = 1.0;
  static const double _maxStability = 36500.0;
  static const double _minDifficulty = 0.0;
  static const double _maxDifficulty = 1.0;
  static const double _minRetention = 0.0;
  static const double _maxRetention = 1.0;
  static const double _defaultInitialStability = 2.2;
  static const double _retentionDecay = 0.05;

  static double calculateStability(
    double stability,
    int score,
    double difficulty,
    double retention,
  ) {
    // Nilai non-finite dari data legacy/restore korup tidak boleh menyebar
    // menjadi NaN di kolom FSRS maupun UI.
    if (!difficulty.isFinite) {
      difficulty = 0.5;
    }
    if (!retention.isFinite) {
      retention = 0.95;
    }
    double multiplier;
    switch (score) {
      case 5:
        multiplier = 2.0 - 0.5 * difficulty - 0.2 * retention;
        break;
      case 4:
        multiplier = 1.6 - 0.4 * difficulty - 0.15 * retention;
        break;
      case 3:
        multiplier = 1.26;
        break;
      case 2:
        multiplier = 1.0;
        break;
      case 1:
        multiplier = 0.6;
        break;
      case 0:
      default:
        multiplier = 0.1;
        break;
    }

    if (!stability.isFinite || stability < 0) {
      return _clamp(
        _defaultInitialStability * multiplier,
        _minStability,
        _maxStability,
      );
    }

    return _clamp(stability * multiplier, _minStability, _maxStability);
  }

  static double calculateDifficulty(double difficulty, int score) {
    if (!difficulty.isFinite) {
      difficulty = 0.5;
    }
    double delta;
    switch (score) {
      case 5:
        delta = -0.08;
        break;
      case 4:
        delta = -0.04;
        break;
      case 3:
        delta = 0.0;
        break;
      case 2:
        delta = 0.05;
        break;
      case 1:
        delta = 0.1;
        break;
      case 0:
      default:
        delta = 0.15;
        break;
    }

    return _clamp(difficulty + delta, _minDifficulty, _maxDifficulty);
  }

  static double calculateRetention(
    double retention,
    double elapsedDays,
    double stability,
  ) {
    if (!retention.isFinite) {
      retention = 0.95;
    }
    if (!elapsedDays.isFinite || !stability.isFinite || stability <= 0) {
      return retention;
    }

    final double decayed =
        retention * exp(-elapsedDays / stability) - _retentionDecay;

    return _clamp(decayed, _minRetention, _maxRetention);
  }

  static int calculateInterval(int score, double stability) {
    int interval;

    if (score < 3 || !stability.isFinite) {
      interval = 1;
    } else {
      // `round()` melempar pada Infinity; jepit dulu ke batas aman.
      final double safe = stability.clamp(_minStability, _maxStability);
      interval = max(1, safe.round());
    }

    return interval;
  }

  static double _clamp<T extends num>(T value, T min, T max) {
    if (value is double && value.isNaN) {
      return min.toDouble();
    }
    return value.clamp(min, max).toDouble();
  }
}
