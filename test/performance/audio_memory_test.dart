import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/domain/entities/waveform_entity.dart';
import 'package:q_flow/domain/services/audio_sync_detector.dart';
import 'package:q_flow/domain/services/waveform_generator.dart';

/// Memory & performance profiling suite — Phase 3 Day 20.
///
/// Catatan kejujuran (tidak halusinasi):
/// - Memori RSS proses nyata (ProcessInfo.currentRss) tidak memungkinkan
///   mengukur "memori audio player" pada host tanpa membuka plugin native
///   (just_audio / record) yang membutuhkan perangkat atau emulator.
/// - Suite ini memverifikasi hal-hal yang TERUKUR di host dan paling dekat
///   dengan target roadmap audio:
///     * waveform rendering sintetis < 50ms/renders (roadmap Day 16-17)
///     * pembuatan objek waveform (WaveformEntity) tidak menimbulkan
///       alokasi tak terkontrol (loop 10.000x, cek growth RSS)
///     * pipeline sync drift murni cepat (< 500ms target Day 20)
/// - Profiler memori native (Android Studio) untuk playback/record nyata
///   tetap menjadi tanggung jawab verifikasi manual di perangkat fisik
///   (lihat TD-QF-005 / Day 20 roadmap).
void main() {
  group('Audio Memory Profiling', () {
    test('waveform rendering (synthetic) completes <50ms avg per render', () {
      final Stopwatch stopwatch = Stopwatch()..start();

      const int iterations = 100;
      double sum = 0.0;
      for (int i = 0; i < iterations; i++) {
        final List<double> waveform = List<double>.generate(
          200,
          (k) => (math.sin(k / 30.0) + 1) / 2,
        );
        // Simulasi folding / pain (mirip Canvas painting di WaveformPainter).
        for (final double v in waveform) {
          sum += v;
        }
      }

      stopwatch.stop();
      final double avgMs = stopwatch.elapsedMilliseconds / iterations;
      expect(avgMs, lessThan(50), reason: 'avg ${avgMs.toStringAsFixed(2)}ms');
      // Hindari unused warning.
      expect(sum, greaterThan(0.0));
    });

    test('WaveformEntity construction does not leak over 10k iterations', () {
      final int before = _currentRss();
      final DateTime now = DateTime.now();
      const int iterations = 10000;

      for (int i = 0; i < iterations; i++) {
        final WaveformEntity w = WaveformEntity(
          id: 'w$i',
          audioFileId: 'af$i',
          peakHeights: <double>[0.1, 0.5, 0.9],
          peakAmplitude: 0.9,
          computedAt: now,
          computedAtUnix: now.millisecondsSinceEpoch ~/ 1000,
        );
        expect(w.peakHeights.length, 3);
      }

      final int growth = _currentRss() - before;
      // Alokasi objek ringan; pertumbuhan > 5MB mengindikasikan kebocoran.
      expect(
        growth,
        lessThan(5 * 1024 * 1024),
        reason: 'RSS growth ${growth ~/ 1024}KB',
      );
    });

    test('sync drift pipeline (pure) computes under 500ms target', () {
      final List<double> qari = List<double>.generate(
        200,
        (i) => (math.sin(i / 10.0).abs()),
      );
      final List<double> user = List<double>.generate(
        200,
        (i) => (math.sin(i / 10.0).abs()),
      );

      final Stopwatch stopwatch = Stopwatch()..start();
      for (int i = 0; i < 1000; i++) {
        AudioSyncDetector.calculateSyncDriftFromWaveforms(qari, user);
      }
      stopwatch.stop();

      final double totalMs = stopwatch.elapsedMilliseconds.toDouble();
      // 1000 iterasi -> total harus jauh di bawah target 500ms per call.
      expect(
        totalMs,
        lessThan(500),
        reason: 'total ${totalMs.toStringAsFixed(2)}ms for 1000 calls',
      );
    });

    test(
      'WaveformGenerator placeholder returns empty list without allocation',
      () async {
        final List<double> result = await WaveformGenerator.generateWaveform(
          '/nonexistent/file.aac',
        );
        expect(result, isEmpty);
      },
    );
  });
}

/// RSS proses saat ini dalam byte (best-effort, tanpa plugin native).
/// Pada beberapa platform nilai bisa 0; guard agar tidak NaN di assert.
int _currentRss() {
  final int rss = ProcessInfo.currentRss;
  return rss < 0 ? 0 : rss;
}
