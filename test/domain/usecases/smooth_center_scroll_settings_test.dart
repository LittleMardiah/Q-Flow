import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/settings_repository_impl.dart';
import 'package:q_flow/domain/entities/settings_model.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Putaran 86 — preferensi "Smooth Center Scroll" harus tersimpan lokal,
/// toleran terhadap data lama/rusak, dan kembali ke default saat reset.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Database db;
  late SettingsRepositoryImpl repo;

  setUp(() async {
    // Skema lama sengaja TANPA kolom smooth_center_scroll: migrasi idempotent
    // `_ensureDisplayColumns` harus menambahkannya sendiri.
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
        created_at TEXT,
        updated_at TEXT,
        created_at_unix INTEGER,
        updated_at_unix INTEGER,
        id_sync_status TEXT DEFAULT 'local',
        is_deleted INTEGER DEFAULT 0
      )
    ''');
    await db.insert('users', <String, Object?>{
      'id': 'default-user',
      'recording_bitrate_kbps': 64,
      'waveform_display_enabled': 1,
    });
    await db.insert('settings', <String, Object?>{
      'id': 'settings-1',
      'user_id': 'default-user',
      'language_code': 'id',
      'theme_mode': 'light',
      'autoplay_qari_audio': 1,
      'created_at': 'now',
      'updated_at': 'now',
      'created_at_unix': 1,
      'updated_at_unix': 1,
    });
    repo = SettingsRepositoryImpl(db);
  });

  tearDown(() async {
    await db.close();
  });

  group('SettingsModel.smoothCenterScroll', () {
    test('default aktif dan map kosong memakai default', () {
      expect(const SettingsModel().smoothCenterScroll, isTrue);
      expect(
        SettingsModel.fromMap(<String, Object?>{}).smoothCenterScroll,
        SettingsModel.defaultSmoothCenterScroll,
      );
    });

    test('membaca nilai boolean legacy (0/1, true/false, string)', () {
      expect(
        SettingsModel.fromMap(<String, Object?>{'smooth_center_scroll': 0})
            .smoothCenterScroll,
        isFalse,
      );
      expect(
        SettingsModel.fromMap(<String, Object?>{'smoothCenterScroll': false})
            .smoothCenterScroll,
        isFalse,
      );
      expect(
        SettingsModel.fromMap(<String, Object?>{'smooth_center_scroll': 'true'})
            .smoothCenterScroll,
        isTrue,
      );
      // Nilai rusak kembali ke default (aktif), bukan melempar.
      expect(
        SettingsModel.fromMap(<String, Object?>{
          'smooth_center_scroll': <String>['x'],
        }).smoothCenterScroll,
        isTrue,
      );
    });

    test('copyWith dan round trip toMap/fromMap stabil', () {
      const SettingsModel original = SettingsModel(smoothCenterScroll: false);
      expect(
        original.copyWith(smoothCenterScroll: true).smoothCenterScroll,
        isTrue,
      );
      expect(original.toMap()['smoothCenterScroll'], isFalse);
      expect(
        SettingsModel.fromMap(original.toMap()).smoothCenterScroll,
        isFalse,
      );
    });
  });

  group('SettingsRepositoryImpl.smoothCenterScroll', () {
    test('menambah kolom pada DB lama lalu menyimpan nilai off', () async {
      expect(
        await repo
            .getSettings('default-user')
            .then((SettingsModel s) => s.smoothCenterScroll),
        isTrue,
      );

      await repo.updateSetting('default-user', 'smoothCenterScroll', false);

      final List<Map<String, Object?>> rows = await db.query(
        'settings',
        columns: const <String>['smooth_center_scroll'],
        where: 'user_id = ?',
        whereArgs: <Object?>['default-user'],
      );
      expect(rows.first['smooth_center_scroll'], 0);
      expect(
        (await repo.getSettings('default-user')).smoothCenterScroll,
        isFalse,
      );
    });

    test('resetSettings mengembalikan smooth scroll ke aktif', () async {
      await repo.updateSetting('default-user', 'smoothCenterScroll', false);
      await repo.resetSettings('default-user');
      expect(
        (await repo.getSettings('default-user')).smoothCenterScroll,
        SettingsModel.defaultSmoothCenterScroll,
      );
    });

    test('menolak nilai non-bool', () async {
      expect(
        () => repo.updateSetting('default-user', 'smoothCenterScroll', 'off'),
        throwsA(anything),
      );
    });
  });
}
