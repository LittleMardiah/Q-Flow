import 'package:sqflite/sqflite.dart';

import '../../domain/entities/settings_model.dart';
import '../../domain/entities/tajwid_law_config.dart';

/// Exception untuk value settings yang tidak valid.
class SettingsValidationError implements Exception {
  final String message;

  const SettingsValidationError(this.message);

  @override
  String toString() => 'SettingsValidationError: $message';
}

class SettingsRepositoryImpl {
  static const String defaultUserId = 'default-user';

  final Database _db;

  const SettingsRepositoryImpl(this._db);

  static const List<String> _validLanguageCodes = <String>['id', 'en', 'ar'];
  static const List<String> _validThemeModes = <String>[
    'light',
    'dark',
    'auto',
  ];
  static const Set<int> _validBitrates = <int>{32, 64, 96, 128};

  /// Model 6: dua Qari resmi yang dapat dipilih sebagai pemutar utama.
  static const List<String> _validQariIds = <String>[
    'qari-alafasy',
    'qari-maher',
  ];

  /// Model 6: dua tema kanvas resmi.
  static const List<String> _validModel6Themes = <String>['light', 'dark'];

  /// Ambil seluruh preferensi sebagai [SettingsModel].
  ///
  /// Membaca dari tabel settings (language_code, theme_mode,
  /// fsrs_target_retention, autoplay_qari_audio) dan dari tabel users
  /// (recording_bitrate_kbps, waveform_display_enabled) untuk kolom yang
  /// hanya ada di users. fsrs_max_stability tidak ada kolomnya di V001,
  /// sehingga memakai nilai default model.
  Future<SettingsModel> getSettings(String userId) async {
    final Map<String, Object?> map = <String, Object?>{};

    final List<Map<String, Object?>> settingsRows = await _db.query(
      'settings',
      where: 'user_id = ?',
      whereArgs: <Object?>[userId],
      limit: 1,
    );
    if (settingsRows.isNotEmpty) {
      map.addAll(settingsRows.first);
    }

    final List<Map<String, Object?>> userRows = await _db.query(
      'users',
      columns: const <String>[
        'recording_bitrate_kbps',
        'waveform_display_enabled',
      ],
      where: 'id = ?',
      whereArgs: <Object?>[userId],
      limit: 1,
    );
    if (userRows.isNotEmpty) {
      map.addAll(userRows.first);
    }

    return SettingsModel.fromMap(map);
  }

  /// Update satu setting. `key` memakai nama field [SettingsModel].
  ///
  /// VALIDASI (diuji):
  ///   - languageCode            : salah satu dari id/en/ar
  ///   - themeMode               : light/dark/auto
  ///   - fsrsTargetRetention     : 0.6..0.99 (tolak di luar)
  ///   - fsrsMaxStability        : 10.0..50.0
  ///   - audioRecordingBitrate   : 32/64/96/128
  ///
  /// PERSISTENSI: tulis ke kolom settings atau users sesuai pemetaan
  /// (lihat komentar [SettingsModel]); fsrsMaxStability tidak dipersist
  /// (tidak ada kolom di V001) -> hanya validasi + return.
  Future<void> updateSetting(String userId, String key, dynamic value) async {
    await _ensureDisplayColumns();
    final String trimmedKey = key.trim();
    final dynamic validated = _validateAndCoerce(trimmedKey, value);

    if (trimmedKey == 'fsrsMaxStability') {
      // Tidak ada kolom fsrs_max_stability di V001; tidak dipersist (TD-QF-014).
      return;
    }

    if (trimmedKey == 'tajwidLawToggles') {
      // 10 sakelar hukum disimpan sebagai kolom `tw_<kunci>` sehingga
      // `SettingsModel.fromMap` membacanya tanpa dekode JSON.
      final Map<String, bool> toggles = _coerceLawToggles(value);
      final DateTime now = DateTime.now();
      final Map<String, Object?> updateMap = <String, Object?>{
        for (final MapEntry<String, bool> entry in toggles.entries)
          'tw_${entry.key}': entry.value ? 1 : 0,
        'updated_at': now.toIso8601String(),
        'updated_at_unix': now.millisecondsSinceEpoch ~/ 1000,
      };
      final int updated = await _db.update(
        'settings',
        updateMap,
        where: 'user_id = ?',
        whereArgs: <Object?>[userId],
      );
      if (updated == 0) {
        throw SettingsValidationError(
          'No settings row for user $userId; cannot persist $key.',
        );
      }
      return;
    }

    final String column;
    final String table;
    switch (trimmedKey) {
      case 'languageCode':
        table = 'settings';
        column = 'language_code';
        break;
      case 'themeMode':
        table = 'settings';
        column = 'theme_mode';
        break;
      case 'fsrsTargetRetention':
        table = 'settings';
        column = 'fsrs_target_retention';
        break;
      case 'audioAutoplay':
        table = 'settings';
        column = 'autoplay_qari_audio';
        break;
      case 'audioRecordingBitrate':
        table = 'users';
        column = 'recording_bitrate_kbps';
        break;
      case 'audioWaveformDisplay':
        table = 'users';
        column = 'waveform_display_enabled';
        break;
      case 'showTranslation':
        table = 'settings';
        column = 'show_translation';
        break;
      case 'smoothCenterScroll':
        table = 'settings';
        column = 'smooth_center_scroll';
        break;
      case 'hideArabicFontControls':
        table = 'settings';
        column = 'hide_arabic_font_controls';
        break;
      case 'hideSecondaryShortcuts':
        table = 'settings';
        column = 'hide_secondary_shortcuts';
        break;
      case 'calmMushafMode':
        table = 'settings';
        column = 'calm_mushaf_mode';
        break;
      case 'arabicFontSize':
        table = 'settings';
        column = 'arabic_font_size';
        break;
      case 'translationFontSize':
        table = 'settings';
        column = 'translation_font_size';
        break;
      case 'qariId':
        table = 'settings';
        column = 'qari_id';
        break;
      case 'model6ThemeMode':
        table = 'settings';
        column = 'model6_theme_mode';
        break;
      default:
        throw SettingsValidationError('Unknown settings key: $key');
    }

    final String whereColumn = table == 'settings' ? 'user_id' : 'id';
    final DateTime now = DateTime.now();
    // updated_at juga diperbarui untuk kolom yang tinggal di tabel users;
    // sebelumnya settings audio di users tidak pernah menggeser timestamp.
    final Map<String, Object?> updateMap = <String, Object?>{
      column: validated,
      'updated_at': now.toIso8601String(),
      'updated_at_unix': now.millisecondsSinceEpoch ~/ 1000,
    };
    final int updated = await _db.update(
      table,
      updateMap,
      where: '$whereColumn = ?',
      whereArgs: <Object?>[userId],
    );

    if (updated == 0) {
      throw SettingsValidationError(
        'No settings row for user $userId; cannot persist $key.',
      );
    }
  }

  /// Reset seluruh settings ke nilai default (settings + users + voices).
  Future<void> resetSettings(String userId) async {
    await _ensureDisplayColumns();
    final DateTime now = DateTime.now();
    final String nowIso = now.toIso8601String();
    final int nowUnix = now.millisecondsSinceEpoch ~/ 1000;

    await _db.update(
      'settings',
      <String, Object?>{
        'language_code': SettingsModel.defaultLanguageCode,
        'theme_mode': SettingsModel.defaultThemeMode,
        'fsrs_target_retention': SettingsModel.defaultFsrsTargetRetention,
        'autoplay_qari_audio': SettingsModel.defaultAudioAutoplay ? 1 : 0,
        'show_translation': SettingsModel.defaultShowTranslation ? 1 : 0,
        'smooth_center_scroll': SettingsModel.defaultSmoothCenterScroll ? 1 : 0,
        'hide_arabic_font_controls': SettingsModel.defaultHideArabicFontControls
            ? 1
            : 0,
        'hide_secondary_shortcuts': SettingsModel.defaultHideSecondaryShortcuts
            ? 1
            : 0,
        'calm_mushaf_mode': SettingsModel.defaultCalmMushafMode ? 1 : 0,
        'arabic_font_size': SettingsModel.defaultArabicFontSize,
        'translation_font_size': SettingsModel.defaultTranslationFontSize,
        'qari_id': SettingsModel.defaultQariId,
        'model6_theme_mode': SettingsModel.defaultModel6Theme,
        for (final TajwidLawConfig law in TajwidLawConfig.all)
          'tw_${law.key}': 1,
        'updated_at': nowIso,
        'updated_at_unix': nowUnix,
      },
      where: 'user_id = ?',
      whereArgs: <Object?>[userId],
    );

    await _db.update(
      'users',
      <String, Object?>{
        'recording_bitrate_kbps': SettingsModel.defaultAudioRecordingBitrate,
        'waveform_display_enabled': SettingsModel.defaultAudioWaveformDisplay
            ? 1
            : 0,
        'updated_at': nowIso,
        'updated_at_unix': nowUnix,
      },
      where: 'id = ?',
      whereArgs: <Object?>[userId],
    );
  }

  /// F015: cek status first-run.
  ///
  /// Mengembalikan `true` selama onboarding belum diselesaikan
  /// (settings.first_run_completed != 1). Baris settings yang belum punya
  /// nilai kolom dianggap `true` (first run).
  Future<bool> getFirstRun(String userId) async {
    final List<Map<String, Object?>> rows = await _db.query(
      'settings',
      columns: const <String>['first_run_completed'],
      where: 'user_id = ?',
      whereArgs: <Object?>[userId],
      limit: 1,
    );
    if (rows.isEmpty) {
      return true;
    }
    final Object? value = rows.first['first_run_completed'];
    if (value is bool) {
      return !value;
    }
    if (value is num) {
      return value.toInt() != 1;
    }
    return true;
  }

  /// F015: tandai onboarding selesai / belum (`completed = true/false`).
  Future<void> setFirstRun(String userId, bool completed) async {
    final DateTime now = DateTime.now();
    final int updated = await _db.update(
      'settings',
      <String, Object?>{
        'first_run_completed': completed ? 1 : 0,
        'updated_at': now.toIso8601String(),
        'updated_at_unix': now.millisecondsSinceEpoch ~/ 1000,
      },
      where: 'user_id = ?',
      whereArgs: <Object?>[userId],
    );

    if (updated == 0) {
      throw SettingsValidationError(
        'No settings row for user $userId; cannot persist firstRun.',
      );
    }
  }

  /// Pastikan kolom tampilan Study & Model 6 tersedia secara idempotent.
  Future<void> ensureSchema() => _ensureDisplayColumns();

  /// DB uji/lama bisa belum memiliki kolom tampilan Study. Tambahkan secara
  /// idempotent sebelum menulis, tanpa mengubah skema tabel lain.
  Future<void> _ensureDisplayColumns() async {
    const Map<String, String> columns = <String, String>{
      'show_translation': 'INTEGER NOT NULL DEFAULT 1',
      'smooth_center_scroll': 'INTEGER NOT NULL DEFAULT 1',
      'hide_arabic_font_controls': 'INTEGER NOT NULL DEFAULT 0',
      'hide_secondary_shortcuts': 'INTEGER NOT NULL DEFAULT 0',
      'calm_mushaf_mode': 'INTEGER NOT NULL DEFAULT 0',
      'arabic_font_size': 'REAL NOT NULL DEFAULT 28',
      'translation_font_size': 'REAL NOT NULL DEFAULT 14',
      // Model 6: Qari utama, tema kanvas, dan 10 sakelar hukum Tajwid.
      'qari_id': "TEXT NOT NULL DEFAULT 'qari-alafasy'",
      'model6_theme_mode': "TEXT NOT NULL DEFAULT 'light'",
      'tw_ikhfa': 'INTEGER NOT NULL DEFAULT 1',
      'tw_qalqalah': 'INTEGER NOT NULL DEFAULT 1',
      'tw_idgham_bi': 'INTEGER NOT NULL DEFAULT 1',
      'tw_idgham_bila': 'INTEGER NOT NULL DEFAULT 1',
      'tw_iqlab': 'INTEGER NOT NULL DEFAULT 1',
      'tw_mad_thabii': 'INTEGER NOT NULL DEFAULT 1',
      'tw_mad_farqi': 'INTEGER NOT NULL DEFAULT 1',
      'tw_izhar': 'INTEGER NOT NULL DEFAULT 1',
      'tw_ghunnah': 'INTEGER NOT NULL DEFAULT 1',
      'tw_idgham_mimi': 'INTEGER NOT NULL DEFAULT 1',
    };
    for (final MapEntry<String, String> entry in columns.entries) {
      final List<Map<String, Object?>> found = await _db.rawQuery(
        "SELECT name FROM pragma_table_info('settings') WHERE name = ?",
        <Object?>[entry.key],
      );
      if (found.isEmpty) {
        try {
          await _db.execute(
            'ALTER TABLE settings ADD COLUMN ${entry.key} ${entry.value}',
          );
        } on DatabaseException catch (e) {
          // Dua pemanggil bisa berlomba pada DB tanpa kolom baru. Jika
          // kolom sudah dibuat pemanggil lain, lanjutkan; error lain tetap
          // dilempar agar tidak menutupi kerusakan skema.
          if (!e.toString().contains('duplicate column name')) {
            rethrow;
          }
        }
      }
    }
  }

  /// Menormalkan peta 10 sakelar hukum Tajwid.
  ///
  /// Hanya kunci yang dikenal yang ditulis; kunci asing diabaikan agar satu
  /// peta rusak tidak menambah kolom tak dikenal. Nilai non-bool diperlakukan
  /// sebagai `false` hanya bila eksplisit 0/'0'/'false'.
  static Map<String, bool> _coerceLawToggles(dynamic value) {
    if (value is! Map) {
      throw SettingsValidationError(
        'tajwidLawToggles must be a Map<String, bool>.',
      );
    }
    final Map<String, bool> result = <String, bool>{};
    for (final TajwidLawConfig law in TajwidLawConfig.all) {
      final Object? raw = value[law.key];
      if (raw is bool) {
        result[law.key] = raw;
      } else if (raw is num) {
        result[law.key] = raw.toInt() == 1;
      } else if (raw is String) {
        result[law.key] = raw == '1' || raw.toLowerCase() == 'true';
      } else {
        result[law.key] = true;
      }
    }
    return result;
  }

  dynamic _validateAndCoerce(String key, dynamic value) {
    switch (key) {
      case 'languageCode':
        final String raw = (value as String).trim();
        if (!_validLanguageCodes.contains(raw)) {
          throw SettingsValidationError(
            'Invalid language: "$raw". Must be one of ${_validLanguageCodes.join(', ')}.',
          );
        }
        return raw;
      case 'themeMode':
        final String raw = (value as String).trim();
        if (!_validThemeModes.contains(raw)) {
          throw SettingsValidationError(
            'Invalid theme: "$raw". Must be one of ${_validThemeModes.join(', ')}.',
          );
        }
        return raw;
      case 'fsrsTargetRetention':
        final double d = (value as num).toDouble();
        if (d < 0.6 || d > 0.99) {
          throw SettingsValidationError(
            'Invalid target retention: $d. Must be within 0.6..0.99.',
          );
        }
        return d;
      case 'fsrsMaxStability':
        final double d = (value as num).toDouble();
        if (d < 10.0 || d > 50.0) {
          throw SettingsValidationError(
            'Invalid max stability: $d. Must be within 10.0..50.0.',
          );
        }
        return d;
      case 'audioAutoplay':
        return (value as bool) ? 1 : 0;
      case 'audioRecordingBitrate':
        final int v = (value as num).toInt();
        if (!_validBitrates.contains(v)) {
          throw SettingsValidationError(
            'Invalid bitrate: $v. Must be one of 32, 64, 96, 128.',
          );
        }
        return v;
      case 'audioWaveformDisplay':
        return (value as bool) ? 1 : 0;
      case 'showTranslation':
        return (value as bool) ? 1 : 0;
      case 'smoothCenterScroll':
        return (value as bool) ? 1 : 0;
      case 'hideArabicFontControls':
        return (value as bool) ? 1 : 0;
      case 'hideSecondaryShortcuts':
        return (value as bool) ? 1 : 0;
      case 'calmMushafMode':
        return (value as bool) ? 1 : 0;
      case 'arabicFontSize':
        final double size = (value as num).toDouble();
        if (size < SettingsModel.defaultArabicFontSizeMin ||
            size > SettingsModel.defaultArabicFontSizeMax) {
          throw SettingsValidationError(
            'Invalid Arabic font size: $size. Must be within '
            '${SettingsModel.defaultArabicFontSizeMin.round()}..'
            '${SettingsModel.defaultArabicFontSizeMax.round()}.',
          );
        }
        return size;
      case 'qariId':
        final String raw = (value as String).trim();
        if (!_validQariIds.contains(raw)) {
          throw SettingsValidationError(
            'Invalid qari: "$raw". Must be one of '
            '${_validQariIds.join(', ')}.',
          );
        }
        return raw;
      case 'model6ThemeMode':
        final String raw = (value as String).trim();
        if (!_validModel6Themes.contains(raw)) {
          throw SettingsValidationError(
            'Invalid Model 6 theme: "$raw". Must be one of '
            '${_validModel6Themes.join(', ')}.',
          );
        }
        return raw;
      case 'tajwidLawToggles':
        // Divalidasi & ditulis multi-kolom oleh cabang khusus di
        // [updateSetting]; di sini cukup loloskan nilainya.
        return _coerceLawToggles(value);
      case 'translationFontSize':
        final double size = (value as num).toDouble();
        if (size < 12 || size > 20) {
          throw SettingsValidationError(
            'Invalid translation font size: $size. Must be within 12..20.',
          );
        }
        return size;
      default:
        throw SettingsValidationError('Unknown settings key: $key');
    }
  }
}
