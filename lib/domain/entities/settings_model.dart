/// DTO (domain model) untuk preferensi settings pengguna.
///
/// PERSISTENSI MAPPING (honest, sesuai schema V001):
///   - languageCode          -> settings.language_code        (ada)
///   - themeMode             -> settings.theme_mode           (ada)
///   - fsrsTargetRetention   -> settings.fsrs_target_retention (ada)
///   - audioAutoplay         -> settings.autoplay_qari_audio  (ada)
///   - audioRecordingBitrate -> users.recording_bitrate_kbps  (ada, di tabel users)
///   - audioWaveformDisplay  -> users.waveform_display_enabled (ada, di tabel users)
///   - fsrsMaxStability      -> TIDAK ada kolom di V001; nilai default dijaga
///                              di model (belum dipersist), ditandai TD-QF-014.
class SettingsModel {
  static const String defaultLanguageCode = 'id';
  static const String defaultThemeMode = 'light';
  static const double defaultFsrsTargetRetention = 0.9;
  static const double defaultFsrsMaxStability = 36.0;
  static const bool defaultAudioAutoplay = true;
  static const int defaultAudioRecordingBitrate = 64;
  static const bool defaultAudioWaveformDisplay = true;
  static const bool defaultShowTranslation = true;
  static const double defaultArabicFontSize = 28.0;
  static const double defaultTranslationFontSize = 14.0;

  final String languageCode;
  final String themeMode;
  final double fsrsTargetRetention;
  final double fsrsMaxStability;
  final bool audioAutoplay;
  final int audioRecordingBitrate;
  final bool audioWaveformDisplay;
  final bool showTranslation;
  final double arabicFontSize;
  final double translationFontSize;

  const SettingsModel({
    this.languageCode = defaultLanguageCode,
    this.themeMode = defaultThemeMode,
    this.fsrsTargetRetention = defaultFsrsTargetRetention,
    this.fsrsMaxStability = defaultFsrsMaxStability,
    this.audioAutoplay = defaultAudioAutoplay,
    this.audioRecordingBitrate = defaultAudioRecordingBitrate,
    this.audioWaveformDisplay = defaultAudioWaveformDisplay,
    this.showTranslation = defaultShowTranslation,
    this.arabicFontSize = defaultArabicFontSize,
    this.translationFontSize = defaultTranslationFontSize,
  });

  SettingsModel copyWith({
    String? languageCode,
    String? themeMode,
    double? fsrsTargetRetention,
    double? fsrsMaxStability,
    bool? audioAutoplay,
    int? audioRecordingBitrate,
    bool? audioWaveformDisplay,
    bool? showTranslation,
    double? arabicFontSize,
    double? translationFontSize,
  }) {
    return SettingsModel(
      languageCode: languageCode ?? this.languageCode,
      themeMode: themeMode ?? this.themeMode,
      fsrsTargetRetention: fsrsTargetRetention ?? this.fsrsTargetRetention,
      fsrsMaxStability: fsrsMaxStability ?? this.fsrsMaxStability,
      audioAutoplay: audioAutoplay ?? this.audioAutoplay,
      audioRecordingBitrate:
          audioRecordingBitrate ?? this.audioRecordingBitrate,
      audioWaveformDisplay: audioWaveformDisplay ?? this.audioWaveformDisplay,
      showTranslation: showTranslation ?? this.showTranslation,
      arabicFontSize: arabicFontSize ?? this.arabicFontSize,
      translationFontSize: translationFontSize ?? this.translationFontSize,
    );
  }

  factory SettingsModel.fromMap(Map<String, Object?> map) {
    return SettingsModel(
      languageCode: map['language_code'] as String? ?? defaultLanguageCode,
      themeMode: map['theme_mode'] as String? ?? defaultThemeMode,
      fsrsTargetRetention:
          (map['fsrs_target_retention'] as num?)?.toDouble() ??
          defaultFsrsTargetRetention,
      fsrsMaxStability:
          (map['fsrs_max_stability'] as num?)?.toDouble() ??
          defaultFsrsMaxStability,
      audioAutoplay: _readBool(map, const <String>[
        'autoplay_qari_audio',
        'audio_autoplay',
      ], defaultAudioAutoplay),
      audioRecordingBitrate:
          (map['audio_recording_bitrate'] as num?)?.toInt() ??
          (map['recording_bitrate_kbps'] as num?)?.toInt() ??
          defaultAudioRecordingBitrate,
      audioWaveformDisplay: _readBool(map, const <String>[
        'waveform_display_enabled',
        'audio_waveform_display',
      ], defaultAudioWaveformDisplay),
      showTranslation: _readBool(map, const <String>[
        'show_translation',
      ], defaultShowTranslation),
      arabicFontSize:
          (map['arabic_font_size'] as num?)?.toDouble() ??
          defaultArabicFontSize,
      translationFontSize:
          (map['translation_font_size'] as num?)?.toDouble() ??
          defaultTranslationFontSize,
    );
  }

  static bool _readBool(
    Map<String, Object?> map,
    List<String> keys,
    bool fallback,
  ) {
    for (final String key in keys) {
      final Object? value = map[key];
      if (value is bool) {
        return value;
      }
      if (value is num) {
        return value.toInt() == 1;
      }
      if (value is String) {
        return value == '1' || value == 'true';
      }
    }
    return fallback;
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'languageCode': languageCode,
      'themeMode': themeMode,
      'fsrsTargetRetention': fsrsTargetRetention,
      'fsrsMaxStability': fsrsMaxStability,
      'audioAutoplay': audioAutoplay,
      'audioRecordingBitrate': audioRecordingBitrate,
      'audioWaveformDisplay': audioWaveformDisplay,
      'showTranslation': showTranslation,
      'arabicFontSize': arabicFontSize,
      'translationFontSize': translationFontSize,
    };
  }
}
