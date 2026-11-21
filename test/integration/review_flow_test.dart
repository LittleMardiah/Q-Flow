import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/datasources/local/database_init.dart';
import 'package:q_flow/data/repositories/audio_repository_impl.dart';
import 'package:q_flow/data/repositories/review_repository_impl.dart';
import 'package:q_flow/domain/entities/card.dart';
import 'package:q_flow/domain/usecases/amortisation_service.dart';
import 'package:q_flow/domain/usecases/review_service.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../fixtures/test_data.dart';

/// E2E Integration Test Phase 2 (Roadmap Day 15).
///
/// Menjalankan alur review lengkap terhadap database in-memory yang di-seed
/// dengan fixture kanonik (3 decks, 225 cards) milik SeedDatabase.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Database db;
  late ReviewService reviewService;

  setUp(() async {
    db = await _openSeededDatabase();
    reviewService = ReviewService(db);
  });

  tearDown(() async {
    await db.close();
  });

  group('Review Workflow E2E', () {
    test('Full review flow: seed data -> fetch due -> review 5 cards '
        '-> verify FSRS update', () async {
      final int nowBefore = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      final String deckId = SeedDatabase.deckQuranId;

      final List<Card> dueBefore = await reviewService.getDueCards(deckId);
      expect(dueBefore.length, greaterThanOrEqualTo(5));

      final List<Card> five = dueBefore.take(5).toList();
      expect(five.length, 5);

      final ReviewRepositoryImpl repo = ReviewRepositoryImpl(db: db);
      const List<int> scores = <int>[3, 4, 5, 2, 1];

      for (int i = 0; i < five.length; i++) {
        final Card card = five[i];
        final int? oldNextReview = card.dueDate == null
            ? null
            : (card.dueDate!.millisecondsSinceEpoch ~/ 1000);

        final review = await repo.submitReview(
          cardId: card.id,
          userScore: scores[i],
          textMatchResult: null,
        );

        expect(review.cardId, card.id);
        expect(review.fsrsResult.newStability, greaterThan(0));
        expect(review.fsrsResult.newInterval, greaterThanOrEqualTo(1));

        final List<Map<String, Object?>> rows = await db.query(
          'cards',
          where: 'id = ?',
          whereArgs: <Object?>[card.id],
        );
        expect(rows, hasLength(1));

        final int newNextReview = rows.first['next_review_at_unix']! as int;
        expect(
          newNextReview,
          greaterThan(nowBefore),
          reason:
              'card ${card.id} next_review_at_unix harus bergerak '
              'ke masa depan setelah di-review',
        );

        if (oldNextReview != null) {
          expect(
            newNextReview,
            greaterThan(oldNextReview),
            reason:
                'card ${card.id} next_review_at_unix harus bertambah '
                'dari nilai lama',
          );
        }
      }

      final List<Map<String, Object?>> deckRows = await db.query(
        'decks',
        where: 'id = ?',
        whereArgs: <Object?>[deckId],
      );
      expect(deckRows, hasLength(1));
      expect(deckRows.first['total_cards'], SeedDatabase.quranDeckCards);
      expect(
        deckRows.first['due_cards'],
        isNotNull,
        reason: 'deck.due_cards tercatat setelah review',
      );
      expect(
        (deckRows.first['cards_reviewed_today']! as int),
        5,
        reason:
            'deck.cards_reviewed_today harus berisi review HARI INI '
            '(5), bukan total historis seluruh deck',
      );

      final int reviewCount = Sqflite.firstIntValue(
        await db.rawQuery(
          'SELECT COUNT(*) FROM reviews WHERE deck_id = ?',
          <Object?>[deckId],
        ),
      )!;
      expect(
        reviewCount,
        greaterThanOrEqualTo(5),
        reason: 'reviews table harus bertambah minimal 5 row',
      );
    });

    test('Amortisation triggers when overdue > 50', () async {
      final String deckId = SeedDatabase.deckScienceId;

      final int nowUnix = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      final int overdueUnix = nowUnix - 30 * 86400;

      final Batch batch = db.batch();
      for (int i = 0; i < 60; i++) {
        batch.update(
          'cards',
          <String, Object?>{
            'next_review_at_unix': overdueUnix,
            'next_review_at': DateTime.fromMillisecondsSinceEpoch(
              overdueUnix * 1000,
            ).toIso8601String(),
            'is_new': 0,
          },
          where: 'id = ? AND deck_id = ?',
          whereArgs: <Object?>[
            'card-${(151 + i).toString().padLeft(3, '0')}',
            deckId,
          ],
        );
      }
      await batch.commit(noResult: true);

      final int backlogCount = Sqflite.firstIntValue(
        await db.rawQuery(
          'SELECT COUNT(*) FROM cards WHERE deck_id = ? '
          'AND next_review_at_unix IS NOT NULL AND next_review_at_unix <= ? '
          'AND is_deleted = 0',
          <Object?>[deckId, nowUnix],
        ),
      )!;
      expect(backlogCount, greaterThan(50));

      final ReviewRepositoryImpl repo = ReviewRepositoryImpl(db: db);
      final review = await repo.submitReview(
        cardId: 'card-151',
        userScore: 3,
        textMatchResult: null,
      );

      expect(
        review.frozenUntilUnix,
        isNotNull,
        reason: 'overdue > 50 harus memicu amortisation (frozen_until terisi)',
      );
      expect(review.frozenUntilUnix, greaterThan(0));

      final List<Map<String, Object?>> rows = await db.query(
        'cards',
        where: 'id = ?',
        whereArgs: <Object?>['card-151'],
      );
      expect(rows.first['frozen_until_unix'], isNotNull);
      expect(rows.first['frozen_reason'], 'backlog_amortisation');

      final int expected = nowUnix + ((backlogCount / 20).ceil() * 86400);
      expect(
        review.frozenUntilUnix,
        closeTo(expected, 5),
        reason: 'frozen_until_unix harus = nowUnix + ceil(overdue/20)*86400',
      );

      final DateTime ref = DateTime.now();
      expect(
        AmortisationService.calculateFrozenUntil(backlogCount, ref),
        greaterThan(0),
      );
    });

    test('getNextCard returns correct order (oldest first)', () async {
      final String deckId = SeedDatabase.deckEnglishId;

      final int now = DateTime.now().millisecondsSinceEpoch ~/ 1000;

      await db.update(
        'cards',
        <String, Object?>{
          'next_review_at_unix': now + 86400 * 365,
          'next_review_at': DateTime.fromMillisecondsSinceEpoch(
            (now + 86400 * 365) * 1000,
          ).toIso8601String(),
        },
        where: 'deck_id = ?',
        whereArgs: <Object?>[deckId],
      );

      final List<int> offsets = <int>[-86400 * 20, -86400 * 3, -86400 * 1];
      for (int i = 0; i < offsets.length; i++) {
        final int target = now + offsets[i];
        await db.update(
          'cards',
          <String, Object?>{
            'next_review_at_unix': target,
            'next_review_at': DateTime.fromMillisecondsSinceEpoch(target * 1000)
                .toIso8601String(),
            'is_new': 0,
          },
          where: 'id = ?',
          whereArgs: <Object?>['card-${(51 + i).toString().padLeft(3, '0')}'],
        );
      }

      final Card? first = await reviewService.getNextCard(deckId);

      expect(first, isNotNull, reason: 'deck harus punya card due');
      final int firstUnix = first!.dueDate!.millisecondsSinceEpoch ~/ 1000;
      expect(
        firstUnix,
        closeTo(now + offsets[0], 5),
        reason: 'card paling overdue (tertua) harus dikembalikan duluan',
      );

      await db.update(
        'cards',
        <String, Object?>{
          'next_review_at_unix': now + 86400 * 365,
          'next_review_at': DateTime.fromMillisecondsSinceEpoch(
            (now + 86400 * 365) * 1000,
          ).toIso8601String(),
        },
        where: 'id = ?',
        whereArgs: <Object?>['card-051'],
      );

      final Card? second = await reviewService.getNextCard(deckId);
      expect(second, isNotNull);
      expect(
        second!.dueDate!.millisecondsSinceEpoch ~/ 1000,
        closeTo(now + offsets[1], 5),
        reason:
            'setelah card-051 dijadwalkan jauh ke depan, yang tertua berikutnya'
            ' harus muncul',
      );
    });
  });

  group('Audio recording integration (data layer)', () {
    test(
      'saveRecording stores metadata row linked to its card '
      '(Phase 5 Week 7: recording E2E, tanpa asset audio riil di host)',
      () async {
        final AudioRepositoryImpl audioRepo = AudioRepositoryImpl(db: db);

        await audioRepo.saveRecording(
          filePath: '/audio/default-user/card-001/rec1.aac',
          cardId: 'card-001',
          durationMs: 2500,
          fileSizeBytes: 20480,
        );

        final List<Map<String, Object?>> rows = await db.query(
          'audio_files',
          where: 'card_id = ?',
          whereArgs: <Object?>['card-001'],
        );
        expect(rows, hasLength(1));

        final Map<String, Object?> row = rows.first;
        expect(row['file_path'], '/audio/default-user/card-001/rec1.aac');
        expect(row['file_size_bytes'], 20480);
        expect(row['duration_ms'], 2500);
        expect(row['audio_format'], 'AAC');
        expect(row['sample_rate_hz'], 44100);
        expect(row['bitrate_kbps'], 64);
        expect(row['is_deleted'], 0);

        final int linked = Sqflite.firstIntValue(
          await db.rawQuery(
            'SELECT COUNT(*) FROM audio_files af '
            'JOIN cards c ON c.id = af.card_id '
            'WHERE af.card_id = ? AND c.user_id = ?',
            <Object?>['card-001', SeedDatabase.defaultUserId],
          ),
        )!;
        expect(
          linked,
          1,
          reason: 'audio_files harus terkait ke card via card_id',
        );

        final int orphan = Sqflite.firstIntValue(
          await db.rawQuery(
            'SELECT COUNT(*) FROM audio_files af '
            'LEFT JOIN cards c ON c.id = af.card_id '
            'WHERE c.id IS NULL',
          ),
        )!;
        expect(orphan, 0, reason: 'tidak boleh ada audio_files yatim');
      },
    );

    test(
      'saveRecording rejects unknown card and duplicate file path',
      () async {
        final AudioRepositoryImpl audioRepo = AudioRepositoryImpl(db: db);

        await expectLater(
          audioRepo.saveRecording(
            filePath: '/audio/default-user/does-not-exist/a.aac',
            cardId: 'card-999',
            durationMs: 1000,
            fileSizeBytes: 100,
          ),
          throwsA(isA<StateError>()),
          reason: 'card tidak dikenal harus ditolak (integritas referensial)',
        );

        const String path = '/audio/default-user/card-002/rec1.aac';
        await audioRepo.saveRecording(
          filePath: path,
          cardId: 'card-002',
          durationMs: 1200,
          fileSizeBytes: 4096,
        );

        await expectLater(
          audioRepo.saveRecording(
            filePath: path,
            cardId: 'card-002',
            durationMs: 1300,
            fileSizeBytes: 4096,
          ),
          throwsA(isA<Exception>()),
          reason: 'file_path UNIQUE harus menolak duplikasi recording',
        );

        final int count = Sqflite.firstIntValue(
          await db.rawQuery(
            'SELECT COUNT(*) FROM audio_files WHERE file_path = ?',
            <Object?>[path],
          ),
        )!;
        expect(count, 1);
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
