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

  /// Snapshot dari storage lokal. Nilai yang hilang, bertipe salah, atau di
  /// luar batas yang diizinkan dinormalkan ke default/rentang valid agar satu
  /// baris rusak tidak membuat seluruh layar Settings gagal (mis. Slider yang
  /// menerima nilai di luar min/max atau Dropdown dengan bitrate tak dikenal).
  factory SettingsModel.fromMap(Map<String, Object?> map) {
    return SettingsModel(
      languageCode: _readStringEnum(
        map,
        const <String>['language_code', 'languageCode'],
        const <String>['id', 'en', 'ar'],
        defaultLanguageCode,
      ),
      themeMode: _readStringEnum(
        map,
        const <String>['theme_mode', 'themeMode'],
        const <String>['light', 'dark', 'auto'],
        defaultThemeMode,
      ),
      fsrsTargetRetention: _readDouble(
        map,
        const <String>['fsrs_target_retention', 'fsrsTargetRetention'],
        defaultFsrsTargetRetention,
        min: 0.6,
        max: 0.99,
      ),
      fsrsMaxStability: _readDouble(
        map,
        const <String>['fsrs_max_stability', 'fsrsMaxStability'],
        defaultFsrsMaxStability,
        min: 10.0,
        max: 50.0,
      ),
      audioAutoplay: _readBool(map, const <String>[
        'autoplay_qari_audio',
        'audio_autoplay',
        'audioAutoplay',
      ], defaultAudioAutoplay),
      audioRecordingBitrate: _readIntEnum(
        map,
        const <String>[
          'audio_recording_bitrate',
          'recording_bitrate_kbps',
          'audioRecordingBitrate',
        ],
        const <int>[32, 64, 96, 128],
        defaultAudioRecordingBitrate,
      ),
      audioWaveformDisplay: _readBool(map, const <String>[
        'waveform_display_enabled',
        'audio_waveform_display',
        'audioWaveformDisplay',
      ], defaultAudioWaveformDisplay),
      showTranslation: _readBool(map, const <String>[
        'show_translation',
        'showTranslation',
      ], defaultShowTranslation),
      arabicFontSize: _readDouble(
        map,
        const <String>['arabic_font_size', 'arabicFontSize'],
        defaultArabicFontSize,
        min: 22,
        max: 38,
      ),
      translationFontSize: _readDouble(
        map,
        const <String>['translation_font_size', 'translationFontSize'],
        defaultTranslationFontSize,
        min: 12,
        max: 20,
      ),
    );
  }

  static String _readStringEnum(
    Map<String, Object?> map,
    List<String> keys,
    List<String> allowed,
    String fallback,
  ) {
    for (final String key in keys) {
      final Object? value = map[key];
      if (value is String) {
        final String trimmed = value.trim();
        if (allowed.contains(trimmed)) return trimmed;
      }
    }
    return fallback;
  }

  static int _readIntEnum(
    Map<String, Object?> map,
    List<String> keys,
    List<int> allowed,
    int fallback,
  ) {
    for (final String key in keys) {
      final Object? value = map[key];
      int? parsed;
      if (value is num) {
        parsed = value.toInt();
      } else if (value is String) {
        parsed = int.tryParse(value.trim());
      }
      if (parsed != null && allowed.contains(parsed)) return parsed;
    }
    return fallback;
  }

  static double _readDouble(
    Map<String, Object?> map,
    List<String> keys,
    double fallback, {
    required double min,
    required double max,
  }) {
    for (final String key in keys) {
      final Object? value = map[key];
      double? parsed;
      if (value is num) {
        parsed = value.toDouble();
      } else if (value is String) {
        parsed = double.tryParse(value.trim());
      }
      if (parsed == null || !parsed.isFinite) continue;
      return parsed.clamp(min, max).toDouble();
    }
    return fallback;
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
