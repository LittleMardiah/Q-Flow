import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/review_repository_impl.dart';
import 'package:q_flow/domain/entities/card.dart';
import 'package:q_flow/domain/usecases/review_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../widget/db_test_utils.dart';

/// Putaran 60 — ketahanan antrean review, kartu, dan aksi review pada kondisi
/// batas: antrean kosong/sangat besar, urutan seri, baris rusak, skor di luar
/// rentang, kartu soft-deleted, serta submit berdekatan untuk kartu yang sama.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Database db;
  late ReviewService service;
  late int nowUnix;

  setUp(() async {
    db = await openTestDatabase();
    service = ReviewService(db);
    nowUnix = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    await insertDeck(db, id: 'deck-a', name: 'Deck A');
  });

  tearDown(() async {
    await db.close();
  });

  Future<void> insertDueCards(
    List<String> ids, {
    String deckId = 'deck-a',
    int offsetSeconds = 60,
  }) async {
    final Batch batch = db.batch();
    for (final String id in ids) {
      batch.insert('cards', <String, Object?>{
        'id': id,
        'deck_id': deckId,
        'user_id': 'default-user',
        'front_text': 'Depan $id',
        'back_text': 'Belakang $id',
        'fsrs_stability_days': 1.0,
        'fsrs_difficulty': 0.5,
        'fsrs_retention_prob': 0.95,
        'fsrs_reps': 1,
        'next_review_at_unix': nowUnix - offsetSeconds,
        'is_new': 0,
        'created_at': DateTime.now().toIso8601String(),
        'updated_at': DateTime.now().toIso8601String(),
        'created_at_unix': nowUnix,
        'updated_at_unix': nowUnix,
      });
    }
    await batch.commit(noResult: true);
  }

  group('ReviewService antrean kosong & batas deck', () {
    test('deck kosong menghasilkan antrean kosong tanpa query liar', () async {
      expect(await service.getDueCards('deck-a'), isEmpty);
      expect(await service.getNextCard('deck-a'), isNull);
      expect(await service.getCardsDueCount('deck-a'), 0);
    });

    test('deck id kosong/spasi tidak membaca antrean deck lain', () async {
      await insertDueCards(<String>['card-1']);
      expect(await service.getDueCards(''), isEmpty);
      expect(await service.getDueCards('   '), isEmpty);
      expect(await service.getNextCard('\t'), isNull);
      expect(await service.getCardsDueCount('  '), 0);
      expect(await service.getDueCards(' deck-a '), hasLength(1));
    });
  });

  group('ReviewService urutan deterministik', () {
    test('jadwal seri diurutkan dengan id dan stabil antar query', () async {
      await insertDueCards(<String>['card-d', 'card-b', 'card-a', 'card-c']);

      final List<String> first = (await service.getDueCards('deck-a'))
          .map((card) => card.id)
          .toList();
      final List<String> second = (await service.getDueCards('deck-a'))
          .map((card) => card.id)
          .toList();

      expect(first, <String>['card-a', 'card-b', 'card-c', 'card-d']);
      expect(second, first);
      expect((await service.getNextCard('deck-a'))!.id, 'card-a');
    });

    test(
      'kartu paling lama jatuh tempo tetap di depan walau id lebih besar',
      () async {
        await insertDueCards(<String>['card-z'], offsetSeconds: 9000);
        await insertDueCards(<String>['card-a'], offsetSeconds: 10);

        expect((await service.getNextCard('deck-a'))!.id, 'card-z');
        expect(
          (await service.getDueCards('deck-a')).map((card) => card.id),
          <String>['card-z', 'card-a'],
        );
      },
    );
  });

  group('ReviewService antrean besar', () {
    test(
      'antrean 1200 kartu: next card hanya satu query, limit dijepit',
      () async {
        await insertDueCards(<String>[
          for (int i = 0; i < 1200; i++) 'bulk-${i.toString().padLeft(4, '0')}',
        ]);

        expect(await service.getCardsDueCount('deck-a'), 1200);
        final List<Card> limited = await service.getDueCards(
          'deck-a',
          limit: 5,
        );
        expect(limited, hasLength(5));
        expect(
          (await service.getDueCards('deck-a', limit: 0)).length,
          1,
          reason: 'limit non-positif dijepit ke satu baris',
        );
        expect((await service.getNextCard('deck-a'))!.id, 'bulk-0000');
        expect((await service.getDueCards('deck-a')).length, 1200);
      },
    );
  });

  group('ReviewService baris rusak', () {
    test('baris tanpa id dilewati, kartu valid tetap terbaca', () async {
      await insertDueCards(<String>['card-ok']);
      await db.insert('cards', <String, Object?>{
        'id': '   ',
        'deck_id': 'deck-a',
        'user_id': 'default-user',
        'front_text': 'Rusak',
        'back_text': 'Rusak',
        'next_review_at_unix': nowUnix - 100,
        'is_new': 0,
        'created_at': DateTime.now().toIso8601String(),
        'updated_at': DateTime.now().toIso8601String(),
        'created_at_unix': nowUnix,
        'updated_at_unix': nowUnix,
      });

      final List<String> ids = (await service.getDueCards('deck-a'))
          .map((card) => card.id)
          .toList();
      expect(ids, <String>['card-ok']);
    });

    test('nilai FSRS null memakai fallback aman, bukan melempar', () async {
      await db.insert('cards', <String, Object?>{
        'id': 'card-null-fsrs',
        'deck_id': 'deck-a',
        'user_id': 'default-user',
        'front_text': 'Depan',
        'back_text': 'Belakang',
        'fsrs_stability_days': null,
        'fsrs_difficulty': null,
        'fsrs_retention_prob': null,
        'fsrs_reps': null,
        'next_review_at_unix': nowUnix - 10,
        'is_new': 0,
        'created_at': DateTime.now().toIso8601String(),
        'updated_at': DateTime.now().toIso8601String(),
        'created_at_unix': nowUnix,
        'updated_at_unix': nowUnix,
      });

      final Card card = (await service.getDueCards('deck-a')).single;
      expect(card.stability, 1.0);
      expect(card.difficulty, 0.5);
      expect(card.retention, 0.95);
      expect(card.repetitions, 0);
    });
  });

  group('ReviewRepositoryImpl submitReview batas', () {
    Future<int> reviewCount() async {
      final List<Map<String, Object?>> rows = await db.rawQuery(
        'SELECT COUNT(*) AS cnt FROM reviews',
      );
      return (rows.first['cnt'] as num).toInt();
    }

    test(
      'skor di luar 0..5 dan kartu kosong ditolak sebelum menulis',
      () async {
        await insertDueCards(<String>['card-1']);
        final ReviewRepositoryImpl repo = ReviewRepositoryImpl(db: db);

        for (final int score in <int>[-1, 6, 99]) {
          await expectLater(
            repo.submitReview(
              cardId: 'card-1',
              userScore: score,
              textMatchResult: null,
            ),
            throwsA(
              isA<ReviewSubmissionError>().having(
                (e) => e.message,
                'message',
                contains('Score must be between 0 and 5'),
              ),
            ),
          );
        }
        await expectLater(
          repo.submitReview(cardId: '   ', userScore: 3, textMatchResult: null),
          throwsA(isA<ReviewSubmissionError>()),
        );

        expect(await reviewCount(), 0);
        final List<Map<String, Object?>> cardRows = await db.query(
          'cards',
          where: 'id = ?',
          whereArgs: <Object?>['card-1'],
        );
        expect(
          cardRows.first['fsrs_reps'],
          1,
          reason: 'tidak ada tulisan FSRS',
        );
      },
    );

    test(
      'kartu soft-deleted ditolak dan tidak menyisakan review yatim',
      () async {
        await insertDueCards(<String>['card-deleted']);
        await db.update(
          'cards',
          <String, Object?>{'is_deleted': 1},
          where: 'id = ?',
          whereArgs: <Object?>['card-deleted'],
        );

        await expectLater(
          ReviewRepositoryImpl(db: db).submitReview(
            cardId: 'card-deleted',
            userScore: 4,
            textMatchResult: null,
          ),
          throwsA(
            isA<ReviewSubmissionError>().having(
              (e) => e.message,
              'message',
              contains('Card not found'),
            ),
          ),
        );
        expect(await reviewCount(), 0);
      },
    );

    test('id kartu dipangkas spasi dan tetap tercatat sekali', () async {
      await insertDueCards(<String>['card-trim']);

      final ReviewUpdateResult result = await ReviewRepositoryImpl(db: db)
          .submitReview(
            cardId: '  card-trim  ',
            userScore: 3,
            textMatchResult: null,
          );

      expect(result.cardId, 'card-trim');
      expect(await reviewCount(), 1);
      final List<Map<String, Object?>> rows = await db.query(
        'reviews',
        where: 'card_id = ?',
        whereArgs: <Object?>['card-trim'],
      );
      expect(rows, hasLength(1));
    });

    test(
      'dua submit berdekatan untuk kartu yang sama tidak saling menimpa',
      () async {
        await insertDueCards(<String>['card-seq', 'card-par']);

        final ReviewRepositoryImpl repo = ReviewRepositoryImpl(db: db);
        final ReviewUpdateResult first = await repo.submitReview(
          cardId: 'card-seq',
          userScore: 5,
          textMatchResult: null,
        );
        final ReviewUpdateResult second = await repo.submitReview(
          cardId: 'card-seq',
          userScore: 5,
          textMatchResult: null,
        );

        final List<ReviewUpdateResult> parallel = await Future.wait(
          <Future<ReviewUpdateResult>>[
            repo.submitReview(
              cardId: 'card-par',
              userScore: 5,
              textMatchResult: null,
            ),
            repo.submitReview(
              cardId: 'card-par',
              userScore: 5,
              textMatchResult: null,
            ),
          ],
        );

        expect(
          second.fsrsResult.newStability,
          greaterThan(first.fsrsResult.newStability),
        );
        expect(
          parallel.last.fsrsResult.newStability,
          closeTo(second.fsrsResult.newStability, 1e-9),
          reason: 'submit paralel diterapkan berurutan, bukan lost update',
        );

        final List<Map<String, Object?>> seqRows = await db.query(
          'cards',
          where: 'id = ?',
          whereArgs: <Object?>['card-seq'],
        );
        final List<Map<String, Object?>> parRows = await db.query(
          'cards',
          where: 'id = ?',
          whereArgs: <Object?>['card-par'],
        );
        expect(
          parRows.first['fsrs_stability_days'],
          closeTo(
            (seqRows.first['fsrs_stability_days'] as num).toDouble(),
            1e-9,
          ),
        );
        // Nilai awal seed 1 repetisi, dua review sukses -> 3.
        expect(parRows.first['fsrs_reps'], 3);
        expect(seqRows.first['fsrs_reps'], 3);
        expect(await reviewCount(), 4);
      },
    );

    test('kartu dengan nilai FSRS null tetap dapat direview', () async {
      await db.insert('cards', <String, Object?>{
        'id': 'card-null-fsrs',
        'deck_id': 'deck-a',
        'user_id': 'default-user',
        'front_text': 'Depan',
        'back_text': 'Belakang',
        'fsrs_stability_days': null,
        'fsrs_difficulty': null,
        'fsrs_retention_prob': null,
        'fsrs_reps': null,
        'next_review_at_unix': nowUnix - 10,
        'is_new': 0,
        'created_at': DateTime.now().toIso8601String(),
        'updated_at': DateTime.now().toIso8601String(),
        'created_at_unix': nowUnix,
        'updated_at_unix': nowUnix,
      });

      final ReviewUpdateResult result = await ReviewRepositoryImpl(db: db)
          .submitReview(
            cardId: 'card-null-fsrs',
            userScore: 0,
            textMatchResult: null,
          );

      expect(result.fsrsResult.newInterval, greaterThanOrEqualTo(1));
      final List<Map<String, Object?>> rows = await db.query(
        'cards',
        where: 'id = ?',
        whereArgs: <Object?>['card-null-fsrs'],
      );
      expect(rows.first['fsrs_reps'], 0, reason: 'skor 0 mereset repetisi');
      expect(rows.first['next_review_at_unix'], isNotNull);
    });
  });
}
