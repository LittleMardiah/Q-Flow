import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:q_flow/data/datasources/local/database_init.dart';
import 'package:sqflite/sqflite.dart' show Sqflite;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Ketahanan siklus hidup SQLite (putaran 59).
///
/// Skenario yang dikunci di sini:
///   * pembukaan database dipicu bersamaan dari beberapa jalur -> satu koneksi,
///     satu kali seeding, tanpa race/deadlock;
///   * pembukaan gagal tidak menyimpan koneksi setengah jadi dan bisa diulang;
///   * close/reopen (termasuk `withDatabase` setelah koneksi tertutup) tidak
///     memunculkan error `database_closed` ke pemanggil;
///   * PRAGMA produksi tetap aktif setelah dibuka ulang.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory dir;
  late String dbPath;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('qflow-db-lifecycle-');
    dbPath = p.join(dir.path, 'q_flow_test.db');
  });

  tearDown(() async {
    await DatabaseInit.closeDatabase();
    if (dir.existsSync()) {
      dir.deleteSync(recursive: true);
    }
  });

  Future<int> countRows(Database db, String table) async {
    final List<Map<String, Object?>> rows = await db.rawQuery(
      'SELECT COUNT(*) AS c FROM $table',
    );
    return (rows.first['c'] as num?)?.toInt() ?? 0;
  }

  group('inisialisasi bersamaan', () {
    test('lima pemanggil bersamaan memakai satu koneksi yang sama', () async {
      final List<Database> opened = await Future.wait(<Future<Database>>[
        for (int i = 0; i < 5; i++)
          DatabaseInit.initDatabase(databasePath: dbPath),
      ]);

      expect(opened, hasLength(5));
      for (final Database db in opened) {
        expect(identical(db, opened.first), isTrue);
      }
      expect(DatabaseInit.isOpen, isTrue);
      expect(identical(DatabaseInit.current, opened.first), isTrue);
      expect(DatabaseInit.lastOpenError, isNull);

      // Seeding default user/settings/sample deck hanya sekali walau lima
      // jalur membuka bersamaan.
      expect(await countRows(opened.first, 'users'), 1);
      expect(await countRows(opened.first, 'settings'), 1);
      expect(await countRows(opened.first, 'decks'), 1);
      expect(
        await countRows(opened.first, 'cards'),
        5,
        reason: 'sample deck tidak boleh terduplikasi',
      );

      // Pemanggilan setelah selesai memakai koneksi yang sama, bukan membuka
      // koneksi kedua.
      final Database again = await DatabaseInit.initDatabase(
        databasePath: dbPath,
      );
      expect(identical(again, opened.first), isTrue);
      expect(await countRows(again, 'users'), 1);
    });
  });

  group('pembukaan gagal', () {
    test('tidak meninggalkan koneksi setengah jadi dan bisa diulang', () async {
      // Path yang berupa direktori tidak bisa dibuka sebagai database.
      final String brokenPath = dir.path;

      await expectLater(
        DatabaseInit.initDatabase(databasePath: brokenPath),
        throwsA(anything),
      );

      expect(DatabaseInit.isOpen, isFalse);
      expect(DatabaseInit.current, isNull);
      expect(DatabaseInit.lastOpenError, isNotNull);

      // Percobaan berikutnya pada path yang valid harus benar-benar fresh.
      final Database db = await DatabaseInit.initDatabase(databasePath: dbPath);
      expect(db.isOpen, isTrue);
      expect(DatabaseInit.isOpen, isTrue);
      expect(DatabaseInit.lastOpenError, isNull);
      expect(await countRows(db, 'users'), 1);
    });
  });

  group('close / reopen', () {
    test(
      'close menutup koneksi, reopen mempertahankan data tanpa duplikasi',
      () async {
        final Database first = await DatabaseInit.initDatabase(
          databasePath: dbPath,
        );
        final int usersBefore = await countRows(first, 'users');
        final int decksBefore = await countRows(first, 'decks');

        await DatabaseInit.closeDatabase();
        expect(DatabaseInit.isOpen, isFalse);
        expect(first.isOpen, isFalse);
        expect(DatabaseInit.current, isNull);

        final Database second = await DatabaseInit.initDatabase(
          databasePath: dbPath,
        );
        expect(identical(second, first), isFalse);
        expect(second.isOpen, isTrue);
        expect(await countRows(second, 'users'), usersBefore);
        expect(await countRows(second, 'decks'), decksBefore);
        expect(await countRows(second, 'settings'), 1);
      },
    );

    test('closeDatabase idempotent dan aman saat pembukaan berjalan', () async {
      final Future<Database> opening = DatabaseInit.initDatabase(
        databasePath: dbPath,
      );
      // Close diantrekan setelah pembukaan, bukan menutup di tengah seeding.
      final Future<void> closing = DatabaseInit.closeDatabase();

      await opening;
      await closing;
      expect(DatabaseInit.isOpen, isFalse);

      await DatabaseInit.closeDatabase();
      await DatabaseInit.closeDatabase();
      expect(DatabaseInit.isOpen, isFalse);

      final Database reopened = await DatabaseInit.initDatabase(
        databasePath: dbPath,
      );
      expect(reopened.isOpen, isTrue);
      expect(await countRows(reopened, 'users'), 1);
    });

    test(
      'reopenDatabase menutup instance lama dan menerapkan PRAGMA lagi',
      () async {
        final Database before = await DatabaseInit.initDatabase(
          databasePath: dbPath,
        );

        final Database after = await DatabaseInit.reopenDatabase(
          databasePath: dbPath,
        );
        expect(identical(after, before), isFalse);
        expect(before.isOpen, isFalse);
        expect(identical(DatabaseInit.current, after), isTrue);

        final List<Map<String, Object?>> journal = await after.rawQuery(
          'PRAGMA journal_mode',
        );
        expect(journal.first.values.first, 'wal');
        final List<Map<String, Object?>> foreignKeys = await after.rawQuery(
          'PRAGMA foreign_keys',
        );
        expect(Sqflite.firstIntValue(foreignKeys), 1);
        final List<Map<String, Object?>> busy = await after.rawQuery(
          'PRAGMA busy_timeout',
        );
        expect(Sqflite.firstIntValue(busy), 5000);
      },
    );
  });

  group('repository pada koneksi batas', () {
    test('withDatabase membuka ulang saat koneksi sudah tertutup', () async {
      final Database live = await DatabaseInit.initDatabase(
        databasePath: dbPath,
      );
      // Meniru sqflite yang menutup koneksi sendiri setelah error fatal:
      // pemanggil masih memegang instance lama yang sudah tidak terbuka.
      await live.close();
      expect(live.isOpen, isFalse);
      expect(DatabaseInit.isOpen, isFalse);

      final int users = await DatabaseInit.withDatabase((Database db) async {
        expect(db.isOpen, isTrue);
        return countRows(db, 'users');
      }, databasePath: dbPath);

      expect(users, 1);
      expect(DatabaseInit.isOpen, isTrue);
      expect(identical(DatabaseInit.current, live), isFalse);
    });

    test(
      'withDatabase mengulang sekali saat query kena database_closed',
      () async {
        await DatabaseInit.initDatabase(databasePath: dbPath);
        int attempts = 0;

        final int value = await DatabaseInit.withDatabase((Database db) async {
          attempts++;
          if (attempts == 1) {
            // Koneksi ditutup di tengah aksi: query berikutnya melempar
            // DatabaseException(database_closed).
            await db.close();
          }
          final List<Map<String, Object?>> rows = await db.rawQuery(
            'SELECT 42 AS v',
          );
          return (rows.first['v'] as num).toInt();
        }, databasePath: dbPath);

        expect(value, 42);
        expect(attempts, 2, reason: 'harus diulang tepat satu kali');
        expect(DatabaseInit.isOpen, isTrue);
      },
    );

    test('withDatabase meneruskan error non-koneksi tanpa mengulang', () async {
      await DatabaseInit.initDatabase(databasePath: dbPath);
      int attempts = 0;

      await expectLater(
        DatabaseInit.withDatabase((Database db) async {
          attempts++;
          await db.rawQuery('SELECT * FROM tabel_tidak_ada');
          return 0;
        }, databasePath: dbPath),
        throwsA(isA<DatabaseException>()),
      );

      expect(attempts, 1, reason: 'error SQL biasa tidak boleh diulang');
      expect(DatabaseInit.isOpen, isTrue);
    });
  });
}
