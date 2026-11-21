import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/settings_repository_impl.dart';
import 'package:q_flow/domain/entities/settings_model.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Database db;
  late SettingsRepositoryImpl repo;

  setUp(() async {
    db = await databaseFactoryFfi.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(version: 1),
    );

    await db.execute('''
      CREATE TABLE settings (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL UNIQUE,
        language_code TEXT DEFAULT 'id',
        theme_mode TEXT DEFAULT 'light',
        fsrs_target_retention REAL DEFAULT 0.9,
        autoplay_qari_audio INTEGER DEFAULT 1,
        first_run_completed INTEGER DEFAULT 0,
        created_at TEXT,
        updated_at TEXT,
        created_at_unix INTEGER,
        updated_at_unix INTEGER,
        id_sync_status TEXT DEFAULT 'local',
        is_deleted INTEGER DEFAULT 0
      )
    ''');
    await db.execute('''
      CREATE TABLE users (
        id TEXT PRIMARY KEY,
        recording_bitrate_kbps INTEGER DEFAULT 64,
        waveform_display_enabled INTEGER DEFAULT 1,
        device_tier TEXT,
        created_at TEXT,
        updated_at TEXT,
        created_at_unix INTEGER,
        updated_at_unix INTEGER,
        id_sync_status TEXT DEFAULT 'local',
        is_deleted INTEGER DEFAULT 0
      )
    ''');

    await db.insert('users', {
      'id': 'default-user',
      'recording_bitrate_kbps': 64,
      'waveform_display_enabled': 1,
      'device_tier': 'T3',
    });

    repo = SettingsRepositoryImpl(db);
  });

  tearDown(() async {
    await db.close();
  });

  Future<void> insertDefaultSettingsRow() async {
    await db.insert('settings', {
      'id': 'settings-1',
      'user_id': 'default-user',
      'language_code': 'id',
      'theme_mode': 'light',
      'fsrs_target_retention': 0.9,
      'autoplay_qari_audio': 1,
      'created_at': 'now',
      'updated_at': 'now',
      'created_at_unix': 1,
      'updated_at_unix': 1,
    });
  }

  // ─── getSettings ─────────────────────────────────────────────────────────

  group('getSettings', () {
    test('returns defaults when no settings/users rows exist', () async {
      await db.delete('users');
      final SettingsModel s = await repo.getSettings('default-user');

      expect(s.languageCode, 'id');
      expect(s.themeMode, 'light');
      expect(s.fsrsTargetRetention, 0.9);
      expect(s.fsrsMaxStability, 36.0);
      expect(s.audioAutoplay, isTrue);
      expect(s.audioRecordingBitrate, 64);
      expect(s.audioWaveformDisplay, isTrue);
    });

    test('reads persisted values from settings & users tables', () async {
      await insertDefaultSettingsRow();
      await db.update('users', {
        'recording_bitrate_kbps': 128,
        'waveform_display_enabled': 0,
      });

      final SettingsModel s = await repo.getSettings('default-user');

      expect(s.languageCode, 'id');
      expect(s.themeMode, 'light');
      expect(s.fsrsTargetRetention, 0.9);
      expect(s.audioAutoplay, isTrue);
      expect(s.audioRecordingBitrate, 128);
      expect(s.audioWaveformDisplay, isFalse);
    });
  });

  // ─── updateSetting: validation ───────────────────────────────────────────

  group('updateSetting validation', () {
    test('rejects invalid language code', () async {
      await insertDefaultSettingsRow();
      expect(
        () => repo.updateSetting('default-user', 'languageCode', 'xx'),
        throwsA(isA<SettingsValidationError>()),
      );
    });

    test('rejects invalid theme mode', () async {
      await insertDefaultSettingsRow();
      expect(
        () => repo.updateSetting('default-user', 'themeMode', 'neon'),
        throwsA(isA<SettingsValidationError>()),
      );
    });

    test('rejects target retention outside 0.6..0.99', () async {
      await insertDefaultSettingsRow();
      expect(
        () => repo.updateSetting('default-user', 'fsrsTargetRetention', 0.5),
        throwsA(isA<SettingsValidationError>()),
      );
      expect(
        () => repo.updateSetting('default-user', 'fsrsTargetRetention', 1.0),
        throwsA(isA<SettingsValidationError>()),
      );
    });

    test('rejects max stability outside 10..50 and unknown key', () async {
      await insertDefaultSettingsRow();
      expect(
        () => repo.updateSetting('default-user', 'fsrsMaxStability', 9.0),
        throwsA(isA<SettingsValidationError>()),
      );
      expect(
        () => repo.updateSetting('default-user', 'fsrsMaxStability', 60.0),
        throwsA(isA<SettingsValidationError>()),
      );
      expect(
        () => repo.updateSetting('default-user', 'nonexistentKey', 1),
        throwsA(isA<SettingsValidationError>()),
      );
    });

    test('rejects recording bitrate outside predefined values', () async {
      await insertDefaultSettingsRow();
      expect(
        () => repo.updateSetting('default-user', 'audioRecordingBitrate', 48),
        throwsA(isA<SettingsValidationError>()),
      );
    });
  });

  // ─── updateSetting: persistence ──────────────────────────────────────────

  group('updateSetting persistence', () {
    test('persists languageCode to settings table', () async {
      await insertDefaultSettingsRow();
      await repo.updateSetting('default-user', 'languageCode', 'en');

      final List<Map<String, Object?>> rows = await db.query(
        'settings',
        where: 'user_id = ?',
        whereArgs: <Object?>['default-user'],
      );
      expect(rows.first['language_code'], 'en');
    });

    test('persists theme mode and reads it back', () async {
      await insertDefaultSettingsRow();
      await repo.updateSetting('default-user', 'themeMode', 'dark');

      final SettingsModel s = await repo.getSettings('default-user');
      expect(s.themeMode, 'dark');
    });

    test('persists target retention valid value', () async {
      await insertDefaultSettingsRow();
      await repo.updateSetting('default-user', 'fsrsTargetRetention', 0.8);

      final SettingsModel s = await repo.getSettings('default-user');
      expect(s.fsrsTargetRetention, 0.8);
    });

    test('persists audioAutoplay toggle', () async {
      await insertDefaultSettingsRow();
      await repo.updateSetting('default-user', 'audioAutoplay', false);

      final SettingsModel s = await repo.getSettings('default-user');
      expect(s.audioAutoplay, isFalse);
    });

    test('persists audioRecordingBitrate to users table', () async {
      await insertDefaultSettingsRow();
      await repo.updateSetting('default-user', 'audioRecordingBitrate', 96);

      final SettingsModel s = await repo.getSettings('default-user');
      expect(s.audioRecordingBitrate, 96);
    });

    test('persists audioWaveformDisplay and reads it back', () async {
      await insertDefaultSettingsRow();
      await repo.updateSetting('default-user', 'audioWaveformDisplay', false);

      final SettingsModel s = await repo.getSettings('default-user');
      expect(s.audioWaveformDisplay, isFalse);
    });

    test(
      'fsrsMaxStability validates but is NOT persisted (schema gap)',
      () async {
        await insertDefaultSettingsRow();
        await repo.updateSetting('default-user', 'fsrsMaxStability', 48.0);

        final SettingsModel s = await repo.getSettings('default-user');
        expect(s.fsrsMaxStability, 36.0);
      },
    );

    test('throws when no settings row exists for user', () async {
      await expectLater(
        repo.updateSetting('default-user', 'languageCode', 'en'),
        throwsA(isA<SettingsValidationError>()),
      );
    });
  });

  // ─── first-run flag (F015) ──────────────────────────────────────────────

  group('first-run flag (F015)', () {
    test('getFirstRun returns true when flag is not set (default 0)', () async {
      await insertDefaultSettingsRow();
      expect(await repo.getFirstRun('default-user'), isTrue);
    });

    test('setFirstRun(true) persists and getFirstRun returns false', () async {
      await insertDefaultSettingsRow();
      await repo.setFirstRun('default-user', true);

      final List<Map<String, Object?>> rows = await db.query(
        'settings',
        columns: const <String>['first_run_completed'],
        where: 'user_id = ?',
        whereArgs: <Object?>['default-user'],
      );
      expect(rows.first['first_run_completed'], 1);
      expect(await repo.getFirstRun('default-user'), isFalse);
    });

    test('setFirstRun(false) reverts flag back to first-run', () async {
      await insertDefaultSettingsRow();
      await repo.setFirstRun('default-user', true);
      await repo.setFirstRun('default-user', false);

      expect(await repo.getFirstRun('default-user'), isTrue);
    });

    test('getFirstRun returns true when no settings row exists', () async {
      expect(await repo.getFirstRun('default-user'), isTrue);
    });

    test('setFirstRun throws when no settings row exists', () async {
      await expectLater(
        repo.setFirstRun('default-user', true),
        throwsA(isA<SettingsValidationError>()),
      );
    });
  });

  // ─── resetSettings ───────────────────────────────────────────────────────

  group('resetSettings', () {
    test('restores all defaults in settings and users tables', () async {
      await insertDefaultSettingsRow();
      await db.update('users', {
        'recording_bitrate_kbps': 128,
        'waveform_display_enabled': 0,
      });
      await repo.updateSetting('default-user', 'languageCode', 'ar');
      await repo.updateSetting('default-user', 'themeMode', 'dark');
      await repo.updateSetting('default-user', 'fsrsTargetRetention', 0.7);
      await repo.updateSetting('default-user', 'audioAutoplay', false);

      await repo.resetSettings('default-user');

      final SettingsModel s = await repo.getSettings('default-user');
      expect(s.languageCode, SettingsModel.defaultLanguageCode);
      expect(s.themeMode, SettingsModel.defaultThemeMode);
      expect(s.fsrsTargetRetention, SettingsModel.defaultFsrsTargetRetention);
      expect(s.audioAutoplay, isTrue);
      expect(
        s.audioRecordingBitrate,
        SettingsModel.defaultAudioRecordingBitrate,
      );
      expect(s.audioWaveformDisplay, isTrue);
    });
  });
}
