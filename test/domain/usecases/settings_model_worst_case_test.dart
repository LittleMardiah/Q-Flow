import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/domain/entities/settings_model.dart';

/// Preferensi lokal bisa hilang, bertipe salah, atau berisi nilai di luar
/// rentang (mis. hasil edit manual/restore lama). `fromMap` wajib menormalkan
/// semuanya agar layar Settings tidak memicu assertion (Slider/Dropdown).
void main() {
  test('map kosong memakai seluruh default model', () {
    const SettingsModel settings = SettingsModel();
    final SettingsModel parsed = SettingsModel.fromMap(<String, Object?>{});

    expect(parsed.languageCode, SettingsModel.defaultLanguageCode);
    expect(parsed.themeMode, SettingsModel.defaultThemeMode);
    expect(
      parsed.fsrsTargetRetention,
      SettingsModel.defaultFsrsTargetRetention,
    );
    expect(parsed.fsrsMaxStability, SettingsModel.defaultFsrsMaxStability);
    expect(parsed.audioAutoplay, SettingsModel.defaultAudioAutoplay);
    expect(
      parsed.audioRecordingBitrate,
      SettingsModel.defaultAudioRecordingBitrate,
    );
    expect(
      parsed.audioWaveformDisplay,
      SettingsModel.defaultAudioWaveformDisplay,
    );
    expect(parsed.showTranslation, SettingsModel.defaultShowTranslation);
    expect(parsed.arabicFontSize, SettingsModel.defaultArabicFontSize);
    expect(
      parsed.translationFontSize,
      SettingsModel.defaultTranslationFontSize,
    );
    // Konstanta default harus konsisten dengan konstruktor.
    expect(parsed.languageCode, settings.languageCode);
    expect(parsed.audioRecordingBitrate, settings.audioRecordingBitrate);
  });

  test('nilai bertipe salah tidak melempar, kembali ke default', () {
    final SettingsModel parsed = SettingsModel.fromMap(<String, Object?>{
      'language_code': 42,
      'theme_mode': true,
      'fsrs_target_retention': 'bukan angka',
      'fsrs_max_stability': <String>['x'],
      'audio_recording_bitrate': 'abc',
      'arabic_font_size': null,
      'translation_font_size': false,
    });

    expect(parsed.languageCode, SettingsModel.defaultLanguageCode);
    expect(parsed.themeMode, SettingsModel.defaultThemeMode);
    expect(
      parsed.fsrsTargetRetention,
      SettingsModel.defaultFsrsTargetRetention,
    );
    expect(parsed.fsrsMaxStability, SettingsModel.defaultFsrsMaxStability);
    expect(
      parsed.audioRecordingBitrate,
      SettingsModel.defaultAudioRecordingBitrate,
    );
    expect(parsed.arabicFontSize, SettingsModel.defaultArabicFontSize);
    expect(
      parsed.translationFontSize,
      SettingsModel.defaultTranslationFontSize,
    );
  });

  test('nilai di luar rentang dijepit ke batas yang valid', () {
    final SettingsModel high = SettingsModel.fromMap(<String, Object?>{
      'fsrs_target_retention': 5.0,
      'fsrs_max_stability': 1000.0,
      'arabic_font_size': 999.0,
      'translation_font_size': 99.0,
    });
    expect(high.fsrsTargetRetention, 0.99);
    expect(high.fsrsMaxStability, 50.0);
    // Model 6 memperlebar rentang ukuran huruf Arab menjadi 24–42 px.
    expect(high.arabicFontSize, 42.0);
    expect(high.translationFontSize, 20.0);

    final SettingsModel low = SettingsModel.fromMap(<String, Object?>{
      'fsrs_target_retention': 0.1,
      'fsrs_max_stability': -3.0,
      'arabic_font_size': 0.0,
      'translation_font_size': 1.0,
    });
    expect(low.fsrsTargetRetention, 0.6);
    expect(low.fsrsMaxStability, 10.0);
    expect(low.arabicFontSize, 24.0);
    expect(low.translationFontSize, 12.0);
  });

  test('NaN/infinity dan enum tak dikenal tidak lolos ke UI', () {
    final SettingsModel parsed = SettingsModel.fromMap(<String, Object?>{
      'language_code': 'fr',
      'theme_mode': 'neon',
      'fsrs_target_retention': double.nan,
      'fsrs_max_stability': double.infinity,
      'audio_recording_bitrate': 7,
      'arabic_font_size': double.negativeInfinity,
    });

    expect(parsed.languageCode, SettingsModel.defaultLanguageCode);
    expect(parsed.themeMode, SettingsModel.defaultThemeMode);
    expect(
      parsed.fsrsTargetRetention,
      SettingsModel.defaultFsrsTargetRetention,
    );
    expect(parsed.fsrsMaxStability, SettingsModel.defaultFsrsMaxStability);
    expect(
      parsed.audioRecordingBitrate,
      SettingsModel.defaultAudioRecordingBitrate,
    );
    expect(parsed.arabicFontSize, SettingsModel.defaultArabicFontSize);
    expect(parsed.fsrsTargetRetention.isNaN, isFalse);
    expect(parsed.fsrsMaxStability.isFinite, isTrue);
    expect(parsed.arabicFontSize.isFinite, isTrue);
  });

  test('nilai teks numerik valid tetap diterima dan dirapikan', () {
    final SettingsModel parsed = SettingsModel.fromMap(<String, Object?>{
      'language_code': ' en ',
      'theme_mode': 'dark',
      'fsrs_target_retention': '0.85',
      'audio_recording_bitrate': '96',
      'arabic_font_size': '30',
      'translation_font_size': '16.5',
    });

    expect(parsed.languageCode, 'en');
    expect(parsed.themeMode, 'dark');
    expect(parsed.fsrsTargetRetention, 0.85);
    expect(parsed.audioRecordingBitrate, 96);
    expect(parsed.arabicFontSize, 30.0);
    expect(parsed.translationFontSize, 16.5);
  });

  test('boolean menerima 1/0, true/false, dan string legacy', () {
    expect(
      SettingsModel.fromMap(<String, Object?>{'show_translation': 0})
          .showTranslation,
      isFalse,
    );
    expect(
      SettingsModel.fromMap(<String, Object?>{'show_translation': 1})
          .showTranslation,
      isTrue,
    );
    expect(
      SettingsModel.fromMap(<String, Object?>{'show_translation': 'true'})
          .showTranslation,
      isTrue,
    );
    expect(
      SettingsModel.fromMap(<String, Object?>{'autoplay_qari_audio': '0'})
          .audioAutoplay,
      isFalse,
    );
  });

  test('round trip toMap/fromMap stabil untuk nilai valid', () {
    const SettingsModel original = SettingsModel(
      languageCode: 'ar',
      themeMode: 'dark',
      fsrsTargetRetention: 0.8,
      fsrsMaxStability: 42,
      audioAutoplay: false,
      audioRecordingBitrate: 128,
      audioWaveformDisplay: false,
      showTranslation: false,
      arabicFontSize: 34,
      translationFontSize: 18,
    );

    final SettingsModel parsed = SettingsModel.fromMap(original.toMap());
    expect(parsed.languageCode, original.languageCode);
    expect(parsed.themeMode, original.themeMode);
    expect(parsed.fsrsTargetRetention, original.fsrsTargetRetention);
    expect(parsed.fsrsMaxStability, original.fsrsMaxStability);
    expect(parsed.audioAutoplay, original.audioAutoplay);
    expect(parsed.audioRecordingBitrate, original.audioRecordingBitrate);
    expect(parsed.audioWaveformDisplay, original.audioWaveformDisplay);
    expect(parsed.showTranslation, original.showTranslation);
    expect(parsed.arabicFontSize, original.arabicFontSize);
    expect(parsed.translationFontSize, original.translationFontSize);
  });
}
