import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/domain/services/audio_sync_detector.dart';

/// Unit test untuk AudioSyncDetector (Phase 3 Hari 18-19 / Day 20 validasi).
///
/// Fokus pada logika murni yang dapat diuji tanpa audio fisik:
/// - cross-correlation lag search (calculateSyncDriftFromWaveforms)
/// - validasi SLA per tier perangkat (isWithinSLA)
///
/// Catatan kejujuran (tidak halusinasi):
/// - calculateSyncDriftMs bergantung pada WaveformGenerator.generateWaveform
///   yang saat ini PLACEHOLDER (mengembalikan list kosong), sehingga jalur
///   file-to-drift menghasilkan 0.0 sampai ekstraksi peak nyata
///   diimplementasikan (lihat TD-QF-009).
/// - Test berikut menguji fungsi murni calculateSyncDriftFromWaveforms yang
///   berisi logika cross-correlation sesungguhnya.
void main() {
  // Waveform sintetis berbentuk gelombang sinus ter-normalisasi.
  List<double> sineWave(int n, {double phase = 0.0}) {
    return List<double>.generate(
      n,
      (i) => (math.sin((i.toDouble() / 10.0) + phase).abs()),
    );
  }

  // Waveform impulse: satu puncak tegas di posisi tertentu, sisanya 0.
  // Membuat puncak cross-correlation tidak ambigu (memakai gelombang
  // periodik seperti sinus bisa menghasilkan beberapa lag dengan korelasi
  // hampir sama, sehingga pencarian lag terbaik tidak deterministik).
  List<double> impulseWave(int n, {required int pulseIndex}) {
    return List<double>.generate(
      n,
      (i) => i == pulseIndex ? 1.0 : 0.0,
    );
  }

  group('AudioSyncDetector.calculateSyncDriftFromWaveforms', () {
    test('identical waveforms -> 0ms drift (perfect sync)', () {
      final List<double> w = sineWave(200);
      final double drift = AudioSyncDetector.calculateSyncDriftFromWaveforms(
        w,
        w,
      );
      expect(drift, 0.0);
    });

    test('positive lag shifts drift proportional to sample period', () {
      // qari memimpin 4 sampel => user tertinggal 4 sampel -> drift 4*5ms.
      final List<double> qari = impulseWave(200, pulseIndex: 0);
      final List<double> user = impulseWave(200, pulseIndex: 4);
      final double drift = AudioSyncDetector.calculateSyncDriftFromWaveforms(
        qari,
        user,
      );
      expect(drift, closeTo(20.0, 1.0)); // 4 lag * 5ms
    });

    test('empty qari waveform -> 0ms drift', () {
      final double drift = AudioSyncDetector.calculateSyncDriftFromWaveforms(
        <double>[],
        sineWave(200),
      );
      expect(drift, 0.0);
    });

    test('empty user waveform -> 0ms drift', () {
      final double drift = AudioSyncDetector.calculateSyncDriftFromWaveforms(
        sineWave(200),
        <double>[],
      );
      expect(drift, 0.0);
    });

    test('custom sampleRate changes ms conversion', () {
      // 2 lag di 200Hz = 10ms; di 100Hz = 20ms.
      final List<double> qari = impulseWave(100, pulseIndex: 0);
      final List<double> user = impulseWave(100, pulseIndex: 2);
      final double drift200 = AudioSyncDetector.calculateSyncDriftFromWaveforms(
        qari,
        user,
      );
      final double drift100 = AudioSyncDetector.calculateSyncDriftFromWaveforms(
        qari,
        user,
        sampleRate: 100.0,
      );
      expect(drift200, closeTo(10.0, 1.0));
      expect(drift100, closeTo(20.0, 1.0));
    });

    test('drift is bounded by maxLag', () {
      // True lag = 60; maxLag membatasi pencarian => drift terkunci <= 20 lag.
      final List<double> qari = impulseWave(200, pulseIndex: 0);
      final List<double> user = impulseWave(200, pulseIndex: 60);
      final double drift = AudioSyncDetector.calculateSyncDriftFromWaveforms(
        qari,
        user,
        maxLag: 20,
      );
      expect(drift, lessThanOrEqualTo(100.0)); // 20 * 5ms
    });
  });

  group('AudioSyncDetector.isWithinSLA', () {
    test('T1 allows drift <= 100ms', () {
      expect(AudioSyncDetector.isWithinSLA(0, 'T1'), isTrue);
      expect(AudioSyncDetector.isWithinSLA(100, 'T1'), isTrue);
      expect(AudioSyncDetector.isWithinSLA(101, 'T1'), isFalse);
    });

    test('T2 allows drift <= 100ms', () {
      expect(AudioSyncDetector.isWithinSLA(100, 'T2'), isTrue);
      expect(AudioSyncDetector.isWithinSLA(150, 'T2'), isFalse);
    });

    test('T3 allows drift <= 300ms', () {
      expect(AudioSyncDetector.isWithinSLA(250, 'T3'), isTrue);
      expect(AudioSyncDetector.isWithinSLA(300, 'T3'), isTrue);
      expect(AudioSyncDetector.isWithinSLA(301, 'T3'), isFalse);
    });

    test('unknown/default tier uses T3 SLA (300ms)', () {
      expect(AudioSyncDetector.isWithinSLA(300, 'UNKNOWN'), isTrue);
      expect(AudioSyncDetector.isWithinSLA(301, 'UNKNOWN'), isFalse);
    });
  });

  group('AudioSyncDetector.calculateSyncDriftMs (placeholder pipeline)', () {
    test('returns 0.0 while WaveformGenerator is placeholder', () async {
      // generateWaveform saat ini placeholder -> list kosong -> drift 0.0.
      final double drift = await AudioSyncDetector.calculateSyncDriftMs(
        '/nonexistent/qari.aac',
        '/nonexistent/user.aac',
      );
      expect(drift, 0.0);
    });
  });
}
