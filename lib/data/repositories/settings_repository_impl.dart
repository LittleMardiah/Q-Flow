import 'package:sqflite/sqflite.dart';

import '../../domain/entities/settings_model.dart';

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
      case 'arabicFontSize':
        table = 'settings';
        column = 'arabic_font_size';
        break;
      case 'translationFontSize':
        table = 'settings';
        column = 'translation_font_size';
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
        'arabic_font_size': SettingsModel.defaultArabicFontSize,
        'translation_font_size': SettingsModel.defaultTranslationFontSize,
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

  /// DB uji/lama bisa belum memiliki kolom tampilan Study. Tambahkan secara
  /// idempotent sebelum menulis, tanpa mengubah skema tabel lain.
  Future<void> _ensureDisplayColumns() async {
    const Map<String, String> columns = <String, String>{
      'show_translation': 'INTEGER NOT NULL DEFAULT 1',
      'arabic_font_size': 'REAL NOT NULL DEFAULT 28',
      'translation_font_size': 'REAL NOT NULL DEFAULT 14',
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
      case 'arabicFontSize':
        final double size = (value as num).toDouble();
        if (size < 22 || size > 38) {
          throw SettingsValidationError(
            'Invalid Arabic font size: $size. Must be within 22..38.',
          );
        }
        return size;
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
