import 'dart:convert';

class WaveformEntity {
  final String id;
  final String audioFileId;
  final List<double> peakHeights;
  final List<double>? rmsValues;
  final double peakAmplitude;
  final DateTime computedAt;
  final int computedAtUnix;

  WaveformEntity({
    required this.id,
    required this.audioFileId,
    required this.peakHeights,
    this.rmsValues,
    required this.peakAmplitude,
    required this.computedAt,
    required this.computedAtUnix,
  });

  factory WaveformEntity.fromMap(Map<String, dynamic> map) {
    final List<double> peakHeights =
        (jsonDecode(map['peak_heights'] as String) as List<dynamic>)
            .map((e) => (e as num).toDouble())
            .toList();
    return WaveformEntity(
      id: map['id'] as String,
      audioFileId: map['audio_file_id'] as String,
      peakHeights: peakHeights,
      rmsValues: map['rms_values'] != null
          ? (jsonDecode(map['rms_values'] as String) as List<dynamic>)
              .map((e) => (e as num).toDouble())
              .toList()
          : null,
      peakAmplitude: peakHeights.isEmpty ? 0.0 : peakHeights.reduce((a, b) => a > b ? a : b),
      computedAt: DateTime.parse(map['computed_at'] as String),
      computedAtUnix: (map['computed_at_unix'] as num).toInt(),
    );
  }

  Map<String, dynamic> toMap() => <String, dynamic>{
        'id': id,
        'audio_file_id': audioFileId,
        'bin_count': peakHeights.length,
        // MVP placeholder: per-bin width tetap; generator riil (Phase selanjutnya)
        // akan menghitung dari durasi aktual.
        'sample_width_ms': 100,
        'peak_heights': jsonEncode(peakHeights),
        'rms_values': rmsValues != null ? jsonEncode(rmsValues) : null,
        'computed_at': computedAt.toIso8601String(),
        'computed_at_unix': computedAtUnix,
        'cache_version': 1,
        'id_sync_status': 'local',
        'created_at': computedAt.toIso8601String(),
        'updated_at': computedAt.toIso8601String(),
        'created_at_unix': computedAtUnix,
        'updated_at_unix': computedAtUnix,
        'is_deleted': 0,
      };
}
