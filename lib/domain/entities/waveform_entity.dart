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

  factory WaveformEntity.fromMap(Map<String, dynamic> map) => WaveformEntity(
        id: map['id'] as String,
        audioFileId: map['audio_file_id'] as String,
        peakHeights: (jsonDecode(map['peak_heights'] as String) as List<dynamic>)
            .map((e) => (e as num).toDouble())
            .toList(),
        rmsValues: map['rms_values'] != null
            ? (jsonDecode(map['rms_values'] as String) as List<dynamic>)
                .map((e) => (e as num).toDouble())
                .toList()
            : null,
        peakAmplitude: (map['peak_amplitude'] as num).toDouble(),
        computedAt: DateTime.parse(map['computed_at'] as String),
        computedAtUnix: (map['computed_at_unix'] as num).toInt(),
      );

  Map<String, dynamic> toMap() => <String, dynamic>{
        'id': id,
        'audio_file_id': audioFileId,
        'peak_heights': jsonEncode(peakHeights),
        'rms_values': rmsValues != null ? jsonEncode(rmsValues) : null,
        'peak_amplitude': peakAmplitude,
        'computed_at': computedAt.toIso8601String(),
        'computed_at_unix': computedAtUnix,
      };
}
