import 'package:sqflite/sqflite.dart';

import '../entities/waveform_entity.dart';

class WaveformGenerator {
  WaveformGenerator._();

  /// Placeholder: MVP uses AudioWaveforms widget directly in UI.
  /// TODO(Phase+): Implement real waveform extraction via isar_audio_waveform
  /// or a custom decoder when flutter_audio_waveforms is replaced.
  static Future<List<double>> generateWaveform(
    String audioFilePath, {
    int samplePoints = 200,
  }) async {
    return <double>[];
  }

  static Future<WaveformEntity> computeAndCache(
    String audioFileId,
    Database db,
  ) async {
    final List<Map<String, Object?>> rows = await db.query(
      'audio_files',
      columns: <String>['file_path'],
      where: 'id = ? AND is_deleted = 0',
      whereArgs: <Object?>[audioFileId],
      limit: 1,
    );

    if (rows.isEmpty) {
      throw StateError('Audio file not found: $audioFileId');
    }

    final String filePath = rows.first['file_path'] as String;
    final List<double> peaks = await generateWaveform(filePath);

    final DateTime now = DateTime.now();
    final WaveformEntity waveform = WaveformEntity(
      id: '${audioFileId}_waveform',
      audioFileId: audioFileId,
      peakHeights: peaks,
      peakAmplitude: peaks.isEmpty ? 0.0 : _max(peaks),
      computedAt: now,
      computedAtUnix: now.millisecondsSinceEpoch ~/ 1000,
    );

    await db.insert(
      'waveforms',
      waveform.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );

    return waveform;
  }

  static double _max(List<double> values) {
    double max = values.first;
    for (final double v in values) {
      if (v > max) {
        max = v;
      }
    }
    return max;
  }
}
