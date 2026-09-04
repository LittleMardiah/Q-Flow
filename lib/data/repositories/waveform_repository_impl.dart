import 'package:sqflite/sqflite.dart';

import '../../domain/entities/waveform_entity.dart';

class WaveformRepositoryImpl {
  WaveformRepositoryImpl({required this.db});

  final Database db;

  Future<WaveformEntity?> getWaveform(String audioFileId) async {
    final List<Map<String, Object?>> rows = await db.query(
      'waveforms',
      where: 'audio_file_id = ? AND is_deleted = 0',
      whereArgs: <Object?>[audioFileId],
      limit: 1,
    );

    if (rows.isEmpty) {
      return null;
    }

    return WaveformEntity.fromMap(rows.first);
  }

  Future<void> cacheWaveform(WaveformEntity waveform) async {
    await db.insert(
      'waveforms',
      waveform.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }
}
