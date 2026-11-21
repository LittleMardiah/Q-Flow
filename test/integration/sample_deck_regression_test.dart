import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/datasources/local/database_init.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Regression test untuk perbaikan audit 2026-11-20:
/// deck sample "Vocabulary" tidak boleh dibuat ulang setelah user
/// menghapusnya (soft delete).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Database db;

  setUp(() async {
    db = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(singleInstance: false),
    );
    final String schema = await rootBundle.loadString(
      'migrations/V001_initial_schema.sql',
    );
    await db.execute(schema);
    await db.execute('PRAGMA foreign_keys = ON');
    await DatabaseInit.createDefaultUser(db, 'T1');
  });

  tearDown(() async {
    await db.close();
  });

  Future<int> activeSampleDeckCount() async {
    final List<Map<String, Object?>> rows = await db.query(
      'decks',
      columns: const <String>['id'],
      where: 'name = ? AND is_deleted = 0',
      whereArgs: <Object?>['Vocabulary'],
    );
    return rows.length;
  }

  group('DatabaseInit.createSampleDeck', () {
    test(
      'idempotent: dipanggil dua kali tetap 1 deck aktif + 5 cards',
      () async {
        await DatabaseInit.createSampleDeck(db);
        await DatabaseInit.createSampleDeck(db);

        expect(await activeSampleDeckCount(), 1);

        final List<Map<String, Object?>> decks = await db.query(
          'decks',
          columns: const <String>['id'],
          where: 'name = ? AND is_deleted = 0',
          whereArgs: <Object?>['Vocabulary'],
        );
        final String deckId = decks.first['id']! as String;

        final int cardCount = Sqflite.firstIntValue(
          await db.rawQuery(
            'SELECT COUNT(*) FROM cards WHERE deck_id = ? AND is_deleted = 0',
            <Object?>[deckId],
          ),
        )!;
        expect(cardCount, 5);
      },
    );

    test('tidak membuat ulang deck yang sudah di-soft-delete', () async {
      await DatabaseInit.createSampleDeck(db);

      final List<Map<String, Object?>> decks = await db.query(
        'decks',
        columns: const <String>['id'],
        where: 'name = ? AND is_deleted = 0',
        whereArgs: <Object?>['Vocabulary'],
      );
      final String deckId = decks.first['id']! as String;

      await db.update(
        'cards',
        <String, Object?>{'is_deleted': 1},
        where: 'deck_id = ?',
        whereArgs: <Object?>[deckId],
      );
      await db.update(
        'decks',
        <String, Object?>{'is_deleted': 1},
        where: 'id = ?',
        whereArgs: <Object?>[deckId],
      );

      await DatabaseInit.createSampleDeck(db);

      expect(
        await activeSampleDeckCount(),
        0,
        reason: 'deck sample yang dihapus user tidak boleh muncul kembali',
      );

      final int allRows = Sqflite.firstIntValue(
        await db.rawQuery(
          "SELECT COUNT(*) FROM decks WHERE name = 'Vocabulary'",
        ),
      )!;
      expect(allRows, 1, reason: 'tidak ada baris deck duplikat');
    });
  });
}
