import '../services/waveform_generator.dart';

class AudioSyncDetector {
  AudioSyncDetector._();

  static const int slaT1Ms = 100;
  static const int slaT2Ms = 100;
  static const int slaT3Ms = 300;

  static Future<double> calculateSyncDriftMs(
    String qariAudioPath,
    String userAudioPath,
  ) async {
    final List<double> qariWaveform = await WaveformGenerator.generateWaveform(
      qariAudioPath,
    );
    final List<double> userWaveform = await WaveformGenerator.generateWaveform(
      userAudioPath,
      samplePoints: 200,
    );

    return calculateSyncDriftFromWaveforms(qariWaveform, userWaveform);
  }

  /// Pure cross-correlation based sync drift in milliseconds between two
  /// normalized waveform arrays. Testable without real audio files.
  static double calculateSyncDriftFromWaveforms(
    List<double> qariWaveform,
    List<double> userWaveform, {
    int maxLag = 40,
    double sampleRate = 200.0,
  }) {
    if (qariWaveform.isEmpty || userWaveform.isEmpty) {
      return 0.0;
    }

    double bestCorrelation = -1.0;
    int bestLag = 0;

    for (int lag = -maxLag; lag <= maxLag; lag++) {
      final double correlation = _correlationAtLag(
        qariWaveform,
        userWaveform,
        lag,
      );
      if (correlation > bestCorrelation) {
        bestCorrelation = correlation;
        bestLag = lag;
      }
    }

    final double samplePeriodMs = 1000.0 / sampleRate;
    return (bestLag * samplePeriodMs).abs();
  }

  static double _correlationAtLag(
    List<double> signal,
    List<double> other,
    int lag,
  ) {
    double sum = 0.0;
    int n = 0;
    final int len = signal.length;

    for (int i = 0; i < len; i++) {
      final int j = i + lag;
      if (j >= 0 && j < other.length) {
        sum += signal[i] * other[j];
        n++;
      }
    }

    if (n == 0) {
      return 0.0;
    }
    return sum / n;
  }

  static bool isWithinSLA(double driftMs, String deviceTier) {
    final int slaMs = _getSLA(deviceTier);
    return driftMs <= slaMs;
  }

  static int _getSLA(String deviceTier) {
    switch (deviceTier) {
      case 'T1':
        return slaT1Ms;
      case 'T2':
        return slaT2Ms;
      case 'T3':
      default:
        return slaT3Ms;
    }
  }
}
