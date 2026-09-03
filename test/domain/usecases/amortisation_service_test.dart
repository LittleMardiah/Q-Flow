import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/domain/usecases/amortisation_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  group('AmortisationService.calculateFrozenUntil', () {
    test('overdueCount <= 50 mengembalikan 0 (tanpa amortisation)', () {
      final DateTime now = DateTime(2026, 9, 3, 12, 0, 0);
      expect(AmortisationService.calculateFrozenUntil(0, now), 0);
      expect(AmortisationService.calculateFrozenUntil(50, now), 0);
    });

    test('overdueCount 51 menghasilkan frozenDays ceil(51/20)=3', () {
      final DateTime now = DateTime(2026, 9, 3, 12, 0, 0);
      final int nowUnix = now.millisecondsSinceEpoch ~/ 1000;
      final int result = AmortisationService.calculateFrozenUntil(51, now);
      expect(result, nowUnix + 3 * 86400);
    });

    test('frozen_until_unix = nowUnix + ceil(overdue/20)*86400', () {
      final DateTime now = DateTime(2026, 9, 3, 12, 0, 0);
      final int nowUnix = now.millisecondsSinceEpoch ~/ 1000;
      final int result = AmortisationService.calculateFrozenUntil(121, now);
      expect(result, nowUnix + 7 * 86400);
      expect(result, greaterThan(nowUnix));
    });

    test('overdue besar (1000) menghasilkan frozen far future', () {
      final DateTime now = DateTime(2026, 9, 3, 12, 0, 0);
      final int nowUnix = now.millisecondsSinceEpoch ~/ 1000;
      final int result = AmortisationService.calculateFrozenUntil(1000, now);
      expect(result, nowUnix + 50 * 86400);
    });
  });

  group('AmortisationService.unfreezeExpiredCards', () {
    late Database db;

    setUp(() async {
      db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
      await db.execute('''
        CREATE TABLE cards (
          id TEXT PRIMARY KEY,
          deck_id TEXT,
          frozen_until TEXT,
          frozen_until_unix INTEGER,
          frozen_reason TEXT,
          updated_at TEXT,
          updated_at_unix INTEGER,
          is_deleted INTEGER DEFAULT 0
        )
      ''');
    });

    tearDown(() async {
      await db.close();
    });

    Future<void> insertCard(
      String id,
      String deckId,
      int? frozenUntilUnix, {
      int isDeleted = 0,
    }) {
      return db.insert('cards', <String, Object?>{
        'id': id,
        'deck_id': deckId,
        'frozen_until': frozenUntilUnix != null
            ? DateTime.fromMillisecondsSinceEpoch(
                frozenUntilUnix * 1000,
              ).toIso8601String()
            : null,
        'frozen_until_unix': frozenUntilUnix,
        'frozen_reason':
            frozenUntilUnix != null ? 'backlog_amortisation' : null,
        'updated_at': DateTime.now().toIso8601String(),
        'updated_at_unix': DateTime.now().millisecondsSinceEpoch ~/ 1000,
        'is_deleted': isDeleted,
      });
    }

    test('menghapus freeze pada card yang frozen telah lewat', () async {
      final int now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      await insertCard('c-expired', 'deck-a', now - 100);
      await insertCard('c-kept', 'deck-a', now + 86400);

      await AmortisationService.unfreezeExpiredCards(db, 'deck-a');

      final List<Map<String, Object?>> expired = await db.query(
        'cards',
        where: 'id = ?',
        whereArgs: <Object?>['c-expired'],
      );
      expect(expired.first['frozen_until_unix'], isNull);
      expect(expired.first['frozen_reason'], isNull);

      final List<Map<String, Object?>> kept = await db.query(
        'cards',
        where: 'id = ?',
        whereArgs: <Object?>['c-kept'],
      );
      expect(kept.first['frozen_until_unix'], now + 86400);
    });

    test('tidak menyentuh card deck lain atau yang soft-deleted', () async {
      final int now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      await insertCard('c-other', 'deck-b', now - 100);
      await insertCard('c-deleted', 'deck-a', now - 100, isDeleted: 1);

      await AmortisationService.unfreezeExpiredCards(db, 'deck-a');

      final List<Map<String, Object?>> other = await db.query(
        'cards',
        where: 'id = ?',
        whereArgs: <Object?>['c-other'],
      );
      expect(other.first['frozen_until_unix'], now - 100);

      final List<Map<String, Object?>> deleted = await db.query(
        'cards',
        where: 'id = ?',
        whereArgs: <Object?>['c-deleted'],
      );
      expect(deleted.first['frozen_until_unix'], now - 100);
    });
  });
}
