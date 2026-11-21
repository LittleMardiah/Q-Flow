import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/datasources/local/database_init.dart';
import 'package:q_flow/data/repositories/settings_repository_impl.dart';
import 'package:q_flow/domain/entities/settings_model.dart';
import 'package:q_flow/seeds/seed_database.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// E2E Integration Test Hardening Phase — Settings Flow.
///
/// Menguji persistensi settings lintas tabel (settings vs users) dan
/// ketahanan penyimpanan melewati "restart app" (buka-tutup-buka file DB).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  group('Settings workflow E2E', () {
    test(
      'update multi-setting mempersist ke tabel benar (settings vs users)',
      () async {
        final Database db = await _openSeededDatabase();
        final SettingsRepositoryImpl repo = SettingsRepositoryImpl(db);
        const String userId = SettingsRepositoryImpl.defaultUserId;

        await repo.updateSetting(userId, 'languageCode', 'en');
        await repo.updateSetting(userId, 'themeMode', 'dark');
        await repo.updateSetting(userId, 'fsrsTargetRetention', 0.85);
        await repo.updateSetting(userId, 'audioAutoplay', false);
        await repo.updateSetting(userId, 'audioRecordingBitrate', 128);
        await repo.updateSetting(userId, 'audioWaveformDisplay', false);

        final SettingsModel settings = await repo.getSettings(userId);
        expect(settings.languageCode, 'en');
        expect(settings.themeMode, 'dark');
        expect(settings.fsrsTargetRetention, 0.85);
        expect(settings.audioAutoplay, isFalse);
        expect(settings.audioRecordingBitrate, 128);
        expect(settings.audioWaveformDisplay, isFalse);

        final List<Map<String, Object?>> settingsRows = await db.query(
          'settings',
          columns: const <String>[
            'language_code',
            'theme_mode',
            'autoplay_qari_audio',
          ],
          where: 'user_id = ?',
          whereArgs: <Object?>[userId],
        );
        expect(settingsRows.first['language_code'], 'en');
        expect(settingsRows.first['theme_mode'], 'dark');
        expect(settingsRows.first['autoplay_qari_audio'], 0);

        final List<Map<String, Object?>> userRows = await db.query(
          'users',
          columns: const <String>[
            'recording_bitrate_kbps',
            'waveform_display_enabled',
          ],
          where: 'id = ?',
          whereArgs: <Object?>[userId],
        );
        expect(userRows.first['recording_bitrate_kbps'], 128);
        expect(userRows.first['waveform_display_enabled'], 0);

        await db.close();
      },
    );

    test('update setting audio di tabel users menggeser updated_at', () async {
      final Database db = await _openSeededDatabase();
      final SettingsRepositoryImpl repo = SettingsRepositoryImpl(db);
      const String userId = SettingsRepositoryImpl.defaultUserId;

      await db.update(
        'users',
        <String, Object?>{
          'updated_at': '2000-01-01T00:00:00.000',
          'updated_at_unix': 1,
        },
        where: 'id = ?',
        whereArgs: <Object?>[userId],
      );

      await repo.updateSetting(userId, 'audioRecordingBitrate', 96);

      final List<Map<String, Object?>> rows = await db.query(
        'users',
        columns: const <String>['recording_bitrate_kbps', 'updated_at_unix'],
        where: 'id = ?',
        whereArgs: <Object?>[userId],
      );
      expect(rows.first['recording_bitrate_kbps'], 96);
      expect(
        rows.first['updated_at_unix']! as int,
        greaterThan(1),
        reason:
            'kolom audio users harus menggeser updated_at_unix '
            '(fix audit 2026-11-20)',
      );

      await db.close();
    });

    test('settings bertahan melewati restart (file DB dibuka ulang)', () async {
      final String path =
          '${Directory.systemTemp.path}${Platform.pathSeparator}'
          'qflow_settings_e2e_${DateTime.now().millisecondsSinceEpoch}.db';

      try {
        final Database db = await _openSeededFileDatabase(path);
        final SettingsRepositoryImpl repo = SettingsRepositoryImpl(db);
        const String userId = SettingsRepositoryImpl.defaultUserId;

        await repo.updateSetting(userId, 'themeMode', 'auto');
        await repo.updateSetting(userId, 'audioRecordingBitrate', 96);
        await db.close();

        final Database reopened = await databaseFactory.openDatabase(
          path,
          options: OpenDatabaseOptions(singleInstance: false),
        );
        final SettingsRepositoryImpl reopenedRepo = SettingsRepositoryImpl(
          reopened,
        );
        final SettingsModel restored = await reopenedRepo.getSettings(userId);
        expect(
          restored.themeMode,
          'auto',
          reason: 'theme_mode harus persist setelah DB dibuka ulang',
        );
        expect(
          restored.audioRecordingBitrate,
          96,
          reason:
              'recording_bitrate_kbps (tabel users) harus persist '
              'setelah DB dibuka ulang',
        );
        expect(restored.languageCode, SettingsModel.defaultLanguageCode);
        await reopened.close();
      } finally {
        final File dbFile = File(path);
        if (await dbFile.exists()) {
          await dbFile.delete();
        }
      }
    });
  });
}

Future<Database> _openSeededDatabase() async {
  final Database db = await databaseFactory.openDatabase(
    inMemoryDatabasePath,
    options: OpenDatabaseOptions(singleInstance: false),
  );
  await _execSchemaAndSeed(db);
  return db;
}

Future<Database> _openSeededFileDatabase(String path) async {
  final Database db = await databaseFactory.openDatabase(
    path,
    options: OpenDatabaseOptions(singleInstance: false),
  );
  await _execSchemaAndSeed(db);
  return db;
}

Future<void> _execSchemaAndSeed(Database db) async {
  final String schema = await rootBundle.loadString(
    'migrations/V001_initial_schema.sql',
  );
  await db.execute(schema);
  await db.execute('PRAGMA foreign_keys = ON');
  await DatabaseInit.createDefaultUser(db, 'T1');
  await DatabaseInit.createDefaultSettings(db);
  await SeedDatabase.seedTestData(db, reset: true);
}
