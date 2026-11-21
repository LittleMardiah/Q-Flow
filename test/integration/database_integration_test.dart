import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/datasources/local/database_client.dart';
import 'package:q_flow/data/datasources/local/database_init.dart';
import 'package:q_flow/data/repositories/fsrs_isolate.dart';
import 'package:q_flow/domain/entities/card.dart';
import 'package:q_flow/domain/entities/fsrs_result.dart';
import 'package:q_flow/domain/usecases/fsrs_calculator.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../fixtures/test_data.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Database db;

  setUpAll(() async {
    db = await DatabaseInit.initDatabase();
    await SeedDatabase.seedTestData(db);
  });

  group('Database init (Day 1-5)', () {
    test('schema menghasilkan 11 tabel', () async {
      final List<Map<String, Object?>> tables = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type='table' "
        "AND name NOT LIKE 'sqlite_%' ORDER BY name",
      );
      expect(tables.length, 11);
    });

    test('minimal 9 index (per device tier optimization)', () async {
      final List<Map<String, Object?>> indexes = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type='index' "
        "AND name NOT LIKE 'sqlite_%' ORDER BY name",
      );
      expect(indexes.length, greaterThanOrEqualTo(9));
    });

    test('PRAGMA integrity_check mengembalikan ok', () async {
      final List<Map<String, Object?>> result = await db.rawQuery(
        'PRAGMA integrity_check',
      );
      expect(result.first.values.first, 'ok');
    });

    test('PRAGMA foreign_keys aktif setelah init', () async {
      final List<Map<String, Object?>> fk = await db.rawQuery(
        'PRAGMA foreign_keys',
      );
      expect(Sqflite.firstIntValue(fk), 1);
    });

    test(
      'initDatabase menerapkan PRAGMA produksi (WAL + foreign_keys)',
      () async {
        // Audit 2026-11-20: initDatabase() sebelumnya TIDAK memanggil
        // DatabaseClient sama sekali. Test ini mengunci jalur produksi nyata
        // (bukan memanggil applyPragma manual seperti sebelumnya).
        final List<Map<String, Object?>> jm = await db.rawQuery(
          'PRAGMA journal_mode',
        );
        expect(jm.first.values.first, 'wal');

        final List<Map<String, Object?>> fk = await db.rawQuery(
          'PRAGMA foreign_keys',
        );
        expect(Sqflite.firstIntValue(fk), 1);

        final List<Map<String, Object?>> busy = await db.rawQuery(
          'PRAGMA busy_timeout',
        );
        expect(Sqflite.firstIntValue(busy), 5000);

        final List<Map<String, Object?>> integrity = await db.rawQuery(
          'PRAGMA integrity_check',
        );
        expect(integrity.first.values.first, 'ok');
      },
    );

    test('default user dan settings dibuat tepat satu baris', () async {
      final int userCount = Sqflite.firstIntValue(
        await db.rawQuery('SELECT COUNT(*) FROM users'),
      )!;
      expect(userCount, 1);

      final int settingsCount = Sqflite.firstIntValue(
        await db.rawQuery('SELECT COUNT(*) FROM settings'),
      )!;
      expect(settingsCount, 1);
    });

    test('device_tier default user adalah T1/T2/T3', () async {
      final List<Map<String, Object?>> rows = await db.query(
        'users',
        columns: <String>['device_tier'],
        limit: 1,
      );
      final String tier = rows.first['device_tier']! as String;
      expect(<String>{'T1', 'T2', 'T3'}, contains(tier));
    });

    test('DatabaseClient.createIndexes idempotent', () async {
      final DatabaseClient client = DatabaseClient(db);
      await client.createIndexes();
      await client.createIndexes();
    });
  });

  group('Fixtures & Integration (Day 9)', () {
    test('seed menghasilkan 3 decks, 225 cards, 5 qaris', () async {
      final int deckCount = Sqflite.firstIntValue(
        await db.rawQuery('SELECT COUNT(*) FROM decks'),
      )!;
      expect(deckCount, fixtureDeckCount);

      final int cardCount = Sqflite.firstIntValue(
        await db.rawQuery('SELECT COUNT(*) FROM cards'),
      )!;
      expect(cardCount, fixtureCardCount);

      final int qariCount = Sqflite.firstIntValue(
        await db.rawQuery('SELECT COUNT(*) FROM qaris'),
      )!;
      expect(qariCount, fixtureQariCount);
    });

    test(
      'deck stats denormalized (total/due/new) sinkron dengan cards',
      () async {
        final List<Map<String, Object?>> decks = await db.query('decks');
        for (final Map<String, Object?> deck in decks) {
          final String deckId = deck['id']! as String;

          final List<Map<String, Object?>> cards = await db.query(
            'cards',
            columns: <String>['is_new', 'next_review_at_unix'],
            where: 'deck_id = ?',
            whereArgs: <Object?>[deckId],
          );

          final int expectedTotal = cards.length;
          final int expectedNew = cards
              .where((Map<String, Object?> c) => c['is_new'] == 1)
              .length;
          final int nowUnix = DateTime.now().millisecondsSinceEpoch ~/ 1000;
          final int expectedDue = cards
              .where(
                (Map<String, Object?> c) =>
                    c['is_new'] == 0 &&
                    c['next_review_at_unix'] != null &&
                    (c['next_review_at_unix']! as int) <= nowUnix,
              )
              .length;

          expect(
            deck['total_cards'],
            expectedTotal,
            reason: 'total_cards $deckId',
          );
          expect(deck['new_cards'], expectedNew, reason: 'new_cards $deckId');
          expect(deck['due_cards'], expectedDue, reason: 'due_cards $deckId');
        }
      },
    );

    test(
      'variasi FSRS: ada new, learning (S 1-7), dan mature (S > 30)',
      () async {
        final int newCount = Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM cards WHERE is_new = 1'),
        )!;
        final int learningCount = Sqflite.firstIntValue(
          await db.rawQuery(
            'SELECT COUNT(*) FROM cards WHERE is_new = 0 AND fsrs_stability_days <= 7.0',
          ),
        )!;
        final int matureCount = Sqflite.firstIntValue(
          await db.rawQuery(
            'SELECT COUNT(*) FROM cards WHERE is_new = 0 AND fsrs_stability_days > 30.0',
          ),
        )!;

        expect(newCount, greaterThan(0));
        expect(learningCount, greaterThan(0));
        expect(matureCount, greaterThan(0));
        expect(newCount + learningCount + matureCount, fixtureCardCount);
      },
    );

    test('difficulty spread 3 nilai (0.1, 0.5, 0.9)', () async {
      final List<Map<String, Object?>> rows = await db.rawQuery(
        'SELECT DISTINCT fsrs_difficulty FROM cards ORDER BY fsrs_difficulty ASC',
      );
      expect(rows.length, 3);
    });

    test('campuran harakat: ada harakat_preserved = 1 dan = 0', () async {
      final int withHarakat = Sqflite.firstIntValue(
        await db.rawQuery(
          'SELECT COUNT(*) FROM cards WHERE harakat_preserved = 1',
        ),
      )!;
      final int withoutHarakat = Sqflite.firstIntValue(
        await db.rawQuery(
          'SELECT COUNT(*) FROM cards WHERE harakat_preserved = 0',
        ),
      )!;
      expect(withHarakat, greaterThan(0));
      expect(withoutHarakat, greaterThan(0));
    });

    test(
      'qari tambahan dari fixture tersedia (Al-Husary, Al-Shatri)',
      () async {
        final List<Map<String, Object?>> rows = await db.query(
          'qaris',
          where: 'id IN (?, ?)',
          whereArgs: <Object?>[
            SeedDatabase.qarianHusaryId,
            SeedDatabase.qarianShatriId,
          ],
        );
        expect(rows.length, 2);
      },
    );

    test(
      'seeding idempotent (seed ulang tanpa reset tidak mengubah jumlah)',
      () async {
        await SeedDatabase.seedTestData(db, reset: false);

        final int deckCount = Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM decks'),
        )!;
        final int cardCount = Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM cards'),
        )!;
        final int qariCount = Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM qaris'),
        )!;

        expect(deckCount, fixtureDeckCount);
        expect(cardCount, fixtureCardCount);
        expect(qariCount, fixtureQariCount);
      },
    );

    test(
      'query due cards (idx_cards_next_review) mengembalikan hasil',
      () async {
        final int nowUnix = DateTime.now().millisecondsSinceEpoch ~/ 1000;
        final int dueCount = Sqflite.firstIntValue(
          await db.rawQuery(
            'SELECT COUNT(*) FROM cards '
            'WHERE is_deleted = 0 AND is_new = 0 AND is_suspended = 0 '
            'AND next_review_at_unix IS NOT NULL AND next_review_at_unix <= ?',
            <Object?>[nowUnix],
          ),
        )!;
        expect(dueCount, greaterThan(0));
      },
    );

    test('query search cards (LIKE front_text) mengembalikan hasil', () async {
      final List<Map<String, Object?>> rows = await db.rawQuery(
        'SELECT COUNT(*) AS c FROM cards WHERE is_deleted = 0 AND front_text LIKE ?',
        <Object?>['%a%'],
      );
      expect((rows.first['c']! as int), greaterThan(0));
    });
  });

  group('FSRS Integration (Day 6-8)', () {
    test('mature card dari fixture menghasilkan interval realistis', () async {
      final List<Map<String, Object?>> rows = await db.query(
        'cards',
        columns: <String>[
          'id',
          'fsrs_stability_days',
          'fsrs_difficulty',
          'fsrs_retention_prob',
          'fsrs_reps',
          'next_review_at_unix',
        ],
        where: 'is_new = 0',
        orderBy: 'fsrs_stability_days DESC',
        limit: 1,
      );
      expect(rows, isNotEmpty);

      final Card card = cardFromFixtureRow(rows.first);
      expect(card.stability, greaterThan(30.0));

      final double newStability = FSRSCalculator.calculateStability(
        card.stability,
        5,
        card.difficulty,
        card.retention,
      );
      expect(newStability, greaterThanOrEqualTo(1.0));
      expect(newStability, lessThanOrEqualTo(36500.0));
      expect(newStability, greaterThan(card.stability));

      final int interval = FSRSCalculator.calculateInterval(5, newStability);
      expect(interval, greaterThanOrEqualTo(1));
      expect(interval, greaterThanOrEqualTo(newStability.round()));
    });

    test('cacah ulang is_new card mengecil ke S=1... style clamp', () async {
      final List<Map<String, Object?>> rows = await db.query(
        'cards',
        columns: <String>[
          'id',
          'fsrs_stability_days',
          'fsrs_difficulty',
          'fsrs_retention_prob',
          'fsrs_reps',
        ],
        where: 'is_new = 0',
        orderBy: 'fsrs_stability_days DESC',
        limit: 1,
      );
      final Card card = cardFromFixtureRow(rows.first);
      final double afterAgain = FSRSCalculator.calculateStability(
        card.stability,
        0,
        card.difficulty,
        card.retention,
      );
      // S=120 (max mature) * 0.1 (q=0) = 12; pastikan ikut mengecil drastis
      // dan selalu tertahan di batas bawah >= 1.0.
      expect(afterAgain, lessThan(card.stability));
      expect(afterAgain, lessThanOrEqualTo(15.0));
      expect(afterAgain, greaterThanOrEqualTo(1.0));
    });

    test('FSRS Isolate wrapper menghitung tanpa error', () async {
      final List<Map<String, Object?>> rows = await db.query(
        'cards',
        columns: <String>[
          'id',
          'fsrs_stability_days',
          'fsrs_difficulty',
          'fsrs_retention_prob',
          'fsrs_reps',
        ],
        limit: 1,
      );
      final Card card = cardFromFixtureRow(rows.first);

      final FSRSUpdateResult result = await FSRSIsolate.calculateSchedule(
        card,
        3,
      );
      expect(result.cardId, card.id);
      expect(result.newStability, greaterThan(0));
      expect(result.newInterval, greaterThanOrEqualTo(1));
      expect(result.nextDueDate, isNotNull);
    });
  });
}
