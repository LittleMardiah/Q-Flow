import 'tajwid_law_config.dart';

/// DTO (domain model) untuk preferensi settings pengguna.
///
/// PERSISTENSI MAPPING (honest, sesuai schema V001):
///   - languageCode          -> settings.language_code        (ada)
///   - themeMode             -> settings.theme_mode           (ada)
///   - fsrsTargetRetention   -> settings.fsrs_target_retention (ada)
///   - audioAutoplay         -> settings.autoplay_qari_audio  (ada)
///   - audioRecordingBitrate -> users.recording_bitrate_kbps  (ada, di tabel users)
///   - audioWaveformDisplay  -> users.waveform_display_enabled (ada, di tabel users)
///   - smoothCenterScroll    -> settings.smooth_center_scroll   (ada)
///   - hideArabicFontControls -> settings.hide_arabic_font_controls (ada)
///   - hideSecondaryShortcuts -> settings.hide_secondary_shortcuts  (ada)
///   - calmMushafMode        -> settings.calm_mushaf_mode        (ada)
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
  static const bool defaultSmoothCenterScroll = true;
  static const bool defaultHideArabicFontControls = false;
  static const bool defaultHideSecondaryShortcuts = false;
  static const bool defaultCalmMushafMode = false;
  static const double defaultArabicFontSize = 28.0;
  static const double defaultTranslationFontSize = 14.0;
  static const double defaultArabicFontSizeMin = 24.0;
  static const double defaultArabicFontSizeMax = 42.0;
  static const String defaultModel6Theme = 'light';
  static const String defaultQariId = 'qari-alafasy';

  final String languageCode;
  final String themeMode;
  final double fsrsTargetRetention;
  final double fsrsMaxStability;
  final bool audioAutoplay;
  final int audioRecordingBitrate;
  final bool audioWaveformDisplay;
  final bool showTranslation;

  /// Perpindahan halus ke ayat aktif (Center Focus). Saat dimatikan, daftar
  /// langsung melompat ke posisi tengah dan lebih hemat untuk HP low-range.
  final bool smoothCenterScroll;

  /// Progressive disclosure Mushaf: sembunyikan tombol ukuran teks Arab.
  final bool hideArabicFontControls;

  /// Sembunyikan pintasan sekunder bar atas (bookmark cepat & ringkasan sesi).
  final bool hideSecondaryShortcuts;

  /// Preset tenang: sembunyikan kontrol tambahan, sisakan teks & pemutar.
  final bool calmMushafMode;
  final double arabicFontSize;
  final double translationFontSize;
  final double arabicFontSizeRangeMin;
  final double arabicFontSizeRangeMax;
  final String model6ThemeMode;
  final String qariId;
  final Map<String, bool> tajwidLawToggles;

  const SettingsModel({
    this.languageCode = defaultLanguageCode,
    this.themeMode = defaultThemeMode,
    this.fsrsTargetRetention = defaultFsrsTargetRetention,
    this.fsrsMaxStability = defaultFsrsMaxStability,
    this.audioAutoplay = defaultAudioAutoplay,
    this.audioRecordingBitrate = defaultAudioRecordingBitrate,
    this.audioWaveformDisplay = defaultAudioWaveformDisplay,
    this.showTranslation = defaultShowTranslation,
    this.smoothCenterScroll = defaultSmoothCenterScroll,
    this.hideArabicFontControls = defaultHideArabicFontControls,
    this.hideSecondaryShortcuts = defaultHideSecondaryShortcuts,
    this.calmMushafMode = defaultCalmMushafMode,
    this.arabicFontSize = defaultArabicFontSize,
    this.translationFontSize = defaultTranslationFontSize,
    this.arabicFontSizeRangeMin = defaultArabicFontSizeMin,
    this.arabicFontSizeRangeMax = defaultArabicFontSizeMax,
    this.model6ThemeMode = defaultModel6Theme,
    this.qariId = defaultQariId,
    this.tajwidLawToggles = const {
      'ikhfa': true,
      'qalqalah': true,
      'idgham_bi': true,
      'idgham_bila': true,
      'iqlab': true,
      'mad_thabii': true,
      'mad_farqi': true,
      'izhar': true,
      'ghunnah': true,
      'idgham_mimi': true,
    },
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
    bool? smoothCenterScroll,
    bool? hideArabicFontControls,
    bool? hideSecondaryShortcuts,
    bool? calmMushafMode,
    double? arabicFontSize,
    double? translationFontSize,
    double? arabicFontSizeRangeMin,
    double? arabicFontSizeRangeMax,
    String? model6ThemeMode,
    String? qariId,
    Map<String, bool>? tajwidLawToggles,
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
      smoothCenterScroll: smoothCenterScroll ?? this.smoothCenterScroll,
      hideArabicFontControls:
          hideArabicFontControls ?? this.hideArabicFontControls,
      hideSecondaryShortcuts:
          hideSecondaryShortcuts ?? this.hideSecondaryShortcuts,
      calmMushafMode: calmMushafMode ?? this.calmMushafMode,
      arabicFontSize: arabicFontSize ?? this.arabicFontSize,
      translationFontSize: translationFontSize ?? this.translationFontSize,
      arabicFontSizeRangeMin:
          arabicFontSizeRangeMin ?? this.arabicFontSizeRangeMin,
      arabicFontSizeRangeMax:
          arabicFontSizeRangeMax ?? this.arabicFontSizeRangeMax,
      model6ThemeMode: model6ThemeMode ?? this.model6ThemeMode,
      qariId: qariId ?? this.qariId,
      tajwidLawToggles: tajwidLawToggles ?? this.tajwidLawToggles,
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
      smoothCenterScroll: _readBool(map, const <String>[
        'smooth_center_scroll',
        'smoothCenterScroll',
      ], defaultSmoothCenterScroll),
      hideArabicFontControls: _readBool(map, const <String>[
        'hide_arabic_font_controls',
        'hideArabicFontControls',
      ], defaultHideArabicFontControls),
      hideSecondaryShortcuts: _readBool(map, const <String>[
        'hide_secondary_shortcuts',
        'hideSecondaryShortcuts',
      ], defaultHideSecondaryShortcuts),
      calmMushafMode: _readBool(map, const <String>[
        'calm_mushaf_mode',
        'calmMushafMode',
      ], defaultCalmMushafMode),
      arabicFontSize: _readDouble(
        map,
        const <String>['arabic_font_size', 'arabicFontSize'],
        defaultArabicFontSize,
        // Model 6: rentang ukuran huruf Arab 24–42 px.
        min: defaultArabicFontSizeMin,
        max: defaultArabicFontSizeMax,
      ),
      translationFontSize: _readDouble(
        map,
        const <String>['translation_font_size', 'translationFontSize'],
        defaultTranslationFontSize,
        min: 12,
        max: 20,
      ),
      arabicFontSizeRangeMin: defaultArabicFontSizeMin,
      arabicFontSizeRangeMax: defaultArabicFontSizeMax,
      model6ThemeMode: _readStringEnum(
        map,
        const <String>['model6_theme_mode', 'model6ThemeMode'],
        const <String>['light', 'dark'],
        defaultModel6Theme,
      ),
      qariId: _readStringEnum(
        map,
        const <String>['qari_id', 'qariId'],
        const <String>['qari-alafasy', 'qari-maher'],
        defaultQariId,
      ),
      tajwidLawToggles: _readTajwidLawToggles(map),
    );
  }

  /// Membaca 10 sakelar hukum Tajwid dari storage.
  ///
  /// Setiap hukum disimpan sebagai kolom `tw_<kunci>` (INTEGER 1/0) sehingga
  /// `fromMap` tidak perlu mendekode JSON. Nilai hilang/rusak kembali ke `true`
  /// agar pewarnaan Tajwid tetap hidup bila pengguna belum pernah mengubahnya.
  static Map<String, bool> _readTajwidLawToggles(Map<String, Object?> map) {
    final Map<String, bool> toggles = <String, bool>{};
    for (final TajwidLawConfig law in TajwidLawConfig.all) {
      toggles[law.key] = _readBool(map, <String>[
        'tw_${law.key}',
        'law_${law.key}',
      ], true);
    }
    return toggles;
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
      'smoothCenterScroll': smoothCenterScroll,
      'hideArabicFontControls': hideArabicFontControls,
      'hideSecondaryShortcuts': hideSecondaryShortcuts,
      'calmMushafMode': calmMushafMode,
      'arabicFontSize': arabicFontSize,
      'translationFontSize': translationFontSize,
      'arabicFontSizeMin': arabicFontSizeRangeMin,
      'arabicFontSizeMax': arabicFontSizeRangeMax,
      'model6ThemeMode': model6ThemeMode,
      'qariId': qariId,
      'tajwidLawToggles': tajwidLawToggles,
    };
  }
}
