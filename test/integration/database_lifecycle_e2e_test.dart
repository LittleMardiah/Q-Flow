import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:q_flow/data/datasources/local/database_init.dart';
import 'package:q_flow/data/repositories/backup_repository_impl.dart';
import 'package:q_flow/data/repositories/settings_repository_impl.dart';
import 'package:q_flow/data/repositories/statistics_repository_impl.dart';
import 'package:q_flow/domain/entities/settings_model.dart';
import 'package:sqflite/sqflite.dart' show Sqflite;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// E2E siklus hidup database (putaran 59).
///
/// Membuktikan repository tetap berfungsi setelah koneksi ditutup lalu dibuka
/// kembali — termasuk setelah operasi restore — dan bahwa pembukaan bersamaan
/// tidak menggandakan data/menimbulkan deadlock.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory dir;
  late String dbPath;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('qflow-db-e2e-');
    dbPath = p.join(dir.path, 'q_flow.db');
  });

  tearDown(() async {
    await DatabaseInit.closeDatabase();
    if (dir.existsSync()) {
      dir.deleteSync(recursive: true);
    }
  });

  Future<int> count(Database db, String table) async {
    final List<Map<String, Object?>> rows = await db.rawQuery(
      'SELECT COUNT(*) AS c FROM $table',
    );
    return (rows.first['c'] as num?)?.toInt() ?? 0;
  }

  test('data dan preferensi bertahan setelah close lalu reopen', () async {
    final Database db = await DatabaseInit.initDatabase(databasePath: dbPath);
    await SettingsRepositoryImpl(db)
        .updateSetting('default-user', 'themeMode', 'dark');
    await DatabaseInit.createSampleDeck(db);
    final int decksBefore = await count(db, 'decks');
    final int cardsBefore = await count(db, 'cards');
    expect(decksBefore, 1);
    expect(cardsBefore, 5);

    await DatabaseInit.closeDatabase();
    expect(DatabaseInit.isOpen, isFalse);
    expect(db.isOpen, isFalse);

    final Database reopened = await DatabaseInit.initDatabase(
      databasePath: dbPath,
    );
    expect(identical(reopened, db), isFalse);
    expect(reopened.isOpen, isTrue);

    final SettingsModel settings = await SettingsRepositoryImpl(reopened)
        .getSettings('default-user');
    expect(settings.themeMode, 'dark');
    expect(await count(reopened, 'decks'), decksBefore);
    expect(await count(reopened, 'cards'), cardsBefore);
    expect(await count(reopened, 'users'), 1);

    // Repository statistik juga langsung bisa dipakai pada koneksi baru.
    final DailyStreakResult streak = await StatisticsRepositoryImpl(reopened)
        .getDailyStreak();
    expect(streak.currentStreak, 0);
    expect(streak.longestStreak, 0);
  });

  test('restore tetap konsisten setelah koneksi dibuka ulang', () async {
    final Database db = await DatabaseInit.initDatabase(databasePath: dbPath);
    await DatabaseInit.createSampleDeck(db);
    await SettingsRepositoryImpl(db)
        .updateSetting('default-user', 'themeMode', 'dark');
    final String backup = await BackupRepositoryImpl(db).exportBackupJson();
    expect(backup, isNotEmpty);

    await SettingsRepositoryImpl(db)
        .updateSetting('default-user', 'themeMode', 'auto');
    final BackupRestoreResult result = await BackupRepositoryImpl(db)
        .restoreFromJson(backup);
    expect(result.decks, 1);
    expect(result.cards, 5);

    await DatabaseInit.closeDatabase();
    final Database reopened = await DatabaseInit.initDatabase(
      databasePath: dbPath,
    );

    expect(await count(reopened, 'decks'), 1);
    expect(await count(reopened, 'cards'), 5);
    expect(
      (await SettingsRepositoryImpl(reopened).getSettings('default-user'))
          .themeMode,
      'dark',
      reason: 'preferensi dari backup dipulihkan',
    );

    // Restore kedua setelah reopen tidak menggandakan baris.
    await BackupRepositoryImpl(reopened).restoreFromJson(backup);
    expect(await count(reopened, 'decks'), 1);
    expect(await count(reopened, 'cards'), 5);
  });

  test('repository pada koneksi tertutup pulih lewat withDatabase', () async {
    final Database db = await DatabaseInit.initDatabase(databasePath: dbPath);
    await SettingsRepositoryImpl(db)
        .updateSetting('default-user', 'themeMode', 'auto');

    // Meniru koneksi yang ditutup sqflite sendiri (mis. setelah error fatal).
    final Database stale = DatabaseInit.current!;
    await stale.close();
    expect(stale.isOpen, isFalse);
    expect(DatabaseInit.isOpen, isFalse);

    final SettingsModel settings = await DatabaseInit.withDatabase(
      (Database live) =>
          SettingsRepositoryImpl(live).getSettings('default-user'),
      databasePath: dbPath,
    );
    expect(settings.themeMode, 'auto');
    expect(DatabaseInit.isOpen, isTrue);
    expect(identical(DatabaseInit.current, stale), isFalse);
  });

  test(
    'empat pembukaan bersamaan setelah close tidak menggandakan data',
    () async {
      await DatabaseInit.initDatabase(databasePath: dbPath);
      await DatabaseInit.closeDatabase();

      final List<Database> opened = await Future.wait(<Future<Database>>[
        for (int i = 0; i < 4; i++)
          DatabaseInit.initDatabase(databasePath: dbPath),
      ]);
      for (final Database db in opened) {
        expect(identical(db, opened.first), isTrue);
      }
      expect(await count(opened.first, 'users'), 1);
      expect(await count(opened.first, 'decks'), 1);
      expect(await count(opened.first, 'cards'), 5);
      expect(
        Sqflite.firstIntValue(
          await opened.first.rawQuery('PRAGMA foreign_keys'),
        ),
        1,
      );
    },
  );
}
