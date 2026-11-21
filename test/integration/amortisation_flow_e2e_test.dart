import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/datasources/local/database_init.dart';
import 'package:q_flow/data/repositories/review_repository_impl.dart';
import 'package:q_flow/domain/entities/card.dart';
import 'package:q_flow/domain/usecases/amortisation_service.dart';
import 'package:q_flow/domain/usecases/review_service.dart';
import 'package:q_flow/seeds/seed_database.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// E2E Integration Test Hardening Phase — Amortisation Flow.
///
/// Menguji threshold amortisasi (50 overdue aman, >50 memicu freeze dengan
/// frozen_until terhitung) dan pembersihan freeze yang sudah kadaluarsa,
/// terhadap fixture kanonik [SeedDatabase].
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Database db;

  setUp(() async {
    db = await _openSeededDatabase();
  });

  tearDown(() async {
    await db.close();
  });

  String deckId() => SeedDatabase.deckScienceId;

  Future<void> resetScienceDeckFuture(Database database) async {
    final int future =
        DateTime.now().millisecondsSinceEpoch ~/ 1000 + 86400 * 365;
    await database.update(
      'cards',
      <String, Object?>{
        'next_review_at_unix': future,
        'next_review_at': DateTime.fromMillisecondsSinceEpoch(future * 1000)
            .toIso8601String(),
        'is_new': 0,
      },
      where: 'deck_id = ?',
      whereArgs: <Object?>[deckId()],
    );
  }

  Future<void> makeDue(Database database, int from, int to) async {
    await resetScienceDeckFuture(database);
    final int overdue = DateTime.now().millisecondsSinceEpoch ~/ 1000 - 86400;

    final Batch batch = database.batch();
    for (int i = from; i <= to; i++) {
      final String id = 'card-${i.toString().padLeft(3, '0')}';
      batch.update(
        'cards',
        <String, Object?>{
          'next_review_at_unix': overdue,
          'next_review_at': DateTime.fromMillisecondsSinceEpoch(overdue * 1000)
              .toIso8601String(),
          'is_new': 0,
        },
        where: 'id = ? AND deck_id = ?',
        whereArgs: <Object?>[id, deckId()],
      );
    }
    await batch.commit(noResult: true);
  }

  Future<int> countOverdue() async {
    final int now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    return Sqflite.firstIntValue(
      await db.rawQuery(
        'SELECT COUNT(*) FROM cards '
        'WHERE deck_id = ? AND next_review_at_unix IS NOT NULL '
        'AND next_review_at_unix <= ? AND is_deleted = 0',
        <Object?>[deckId(), now],
      ),
    )!;
  }

  group('Amortisation threshold E2E', () {
    test('50 overdue aman; 51 overdue memicu freeze dengan frozen_until '
        'terhitung', () async {
      // Pastikan seluruh deck tidak due, lalu buat tepat 50 due.
      await makeDue(db, 151, 200);

      expect(
        await countOverdue(),
        50,
        reason: 'harus tepat 50 card due sebelum submit pertama',
      );

      final ReviewRepositoryImpl repo = ReviewRepositoryImpl(db: db);

      // Submit pada 50 due -> tidak boleh freeze.
      final review50 = await repo.submitReview(
        cardId: 'card-151',
        userScore: 3,
        textMatchResult: null,
      );
      expect(review50.backlogCount, 50);
      expect(
        review50.frozenUntilUnix,
        isNull,
        reason: 'backlog == 50 berada di bawah threshold, tidak boleh freeze',
      );

      List<Map<String, Object?>> rows = await db.query(
        'cards',
        where: 'id = ?',
        whereArgs: const <Object?>['card-151'],
      );
      expect(rows.first['frozen_until_unix'], isNull);
      expect(rows.first['frozen_reason'], isNull);

      // Tambah 2 card due baru -> 49 (sisa) + 2 = 51.
      final int overdue = DateTime.now().millisecondsSinceEpoch ~/ 1000 - 86400;
      await db.update(
        'cards',
        <String, Object?>{
          'next_review_at_unix': overdue,
          'next_review_at': DateTime.fromMillisecondsSinceEpoch(overdue * 1000)
              .toIso8601String(),
          'is_new': 0,
        },
        where: 'id IN (?, ?)',
        whereArgs: const <Object?>['card-201', 'card-202'],
      );

      expect(
        await countOverdue(),
        51,
        reason: 'backlog harus naik ke 51 setelah 2 card baru',
      );

      final int nowUnixBefore = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      final review51 = await repo.submitReview(
        cardId: 'card-201',
        userScore: 3,
        textMatchResult: null,
      );
      expect(review51.backlogCount, 51);
      expect(
        review51.frozenUntilUnix,
        isNotNull,
        reason: 'backlog 51 > 50 harus memicu amortisation',
      );

      final int expected = nowUnixBefore + (51 / 20).ceil() * 86400;
      expect(
        review51.frozenUntilUnix,
        closeTo(expected, 5),
        reason: 'frozen_until_unix = nowUnix + ceil(overdue/20)*86400',
      );

      rows = await db.query(
        'cards',
        where: 'id = ?',
        whereArgs: const <Object?>['card-201'],
      );
      expect(rows.first['frozen_until_unix'], isNotNull);
      expect(rows.first['frozen_reason'], 'backlog_amortisation');
    });
  });

  group('Frozen cards lifecycle E2E', () {
    test(
      'unfreezeExpiredCards membersihkan freeze kedaluwarsa, '
      'tetap mempertahankan freeze aktif, dan card jadi reviewable',
      () async {
        final int now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
        final int overdue = now - 86400;

        await resetScienceDeckFuture(db);
        await db.update(
          'cards',
          <String, Object?>{
            'next_review_at_unix': overdue,
            'next_review_at': DateTime.fromMillisecondsSinceEpoch(
              overdue * 1000,
            ).toIso8601String(),
            'is_new': 0,
            'frozen_until_unix': now - 100,
            'frozen_until': DateTime.fromMillisecondsSinceEpoch(
              (now - 100) * 1000,
            ).toIso8601String(),
            'frozen_reason': 'backlog_amortisation',
          },
          where: 'id = ?',
          whereArgs: const <Object?>['card-152'],
        );

        await db.update(
          'cards',
          <String, Object?>{
            'frozen_until_unix': now + 3600,
            'frozen_until': DateTime.fromMillisecondsSinceEpoch(
              (now + 3600) * 1000,
            ).toIso8601String(),
            'frozen_reason': 'backlog_amortisation',
          },
          where: 'id = ?',
          whereArgs: const <Object?>['card-153'],
        );

        List<Map<String, Object?>> expired = await db.query(
          'cards',
          where: 'id = ?',
          whereArgs: const <Object?>['card-152'],
        );
        expect(expired.first['frozen_until_unix'], isNotNull);
        expect(expired.first['frozen_reason'], 'backlog_amortisation');

        await AmortisationService.unfreezeExpiredCards(db, deckId());

        expired = await db.query(
          'cards',
          where: 'id = ?',
          whereArgs: const <Object?>['card-152'],
        );
        expect(
          expired.first['frozen_until_unix'],
          isNull,
          reason: 'freeze yang sudah lewat harus dibersihkan',
        );
        expect(expired.first['frozen_until'], isNull);
        expect(expired.first['frozen_reason'], isNull);

        final List<Map<String, Object?>> active = await db.query(
          'cards',
          where: 'id = ?',
          whereArgs: const <Object?>['card-153'],
        );
        expect(
          active.first['frozen_until_unix'],
          isNotNull,
          reason: 'freeze yang belum lewat harus tetap dipertahankan',
        );

        final Card? next = await ReviewService(db).getNextCard(deckId());
        expect(
          next,
          isNotNull,
          reason:
              'setelah unfreeze, card due (card-152) harus reviewable '
              'kembali',
        );
        expect(next!.id, 'card-152');
      },
    );
  });
}

Future<Database> _openSeededDatabase() async {
  final Database db = await databaseFactory.openDatabase(
    inMemoryDatabasePath,
    options: OpenDatabaseOptions(singleInstance: false),
  );

  final String schema = await rootBundle.loadString(
    'migrations/V001_initial_schema.sql',
  );
  await db.execute(schema);
  await db.execute('PRAGMA foreign_keys = ON');

  await DatabaseInit.createDefaultUser(db, 'T1');
  await DatabaseInit.createDefaultSettings(db);

  await SeedDatabase.seedTestData(db, reset: true);
  return db;
}
