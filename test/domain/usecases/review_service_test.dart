import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/domain/entities/card.dart';
import 'package:q_flow/domain/usecases/review_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Database db;
  late ReviewService service;
  late int d; // Unix offset detik

  setUp(() async {
    db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    await db.execute('''
      CREATE TABLE cards (
        id TEXT PRIMARY KEY,
        deck_id TEXT,
        user_id TEXT,
        fsrs_stability_days REAL,
        fsrs_difficulty REAL,
        fsrs_retention_prob REAL,
        fsrs_reps INTEGER,
        next_review_at_unix INTEGER,
        frozen_until_unix INTEGER,
        is_suspended INTEGER DEFAULT 0,
        is_buried INTEGER DEFAULT 0,
        is_deleted INTEGER DEFAULT 0
      )
    ''');
    service = ReviewService(db);
    d = DateTime.now().millisecondsSinceEpoch ~/ 1000;
  });

  tearDown(() async {
    await db.close();
  });

  Future<void> insertCard({
    required String id,
    required String deckId,
    String userId = 'default-user',
    double stability = 10.0,
    double difficulty = 0.5,
    double retention = 0.9,
    int reps = 3,
    int? nextReviewAt,
    int? frozenUntil,
    int isSuspended = 0,
    int isBuried = 0,
    int isDeleted = 0,
  }) {
    return db.insert('cards', <String, Object?>{
      'id': id,
      'deck_id': deckId,
      'user_id': userId,
      'fsrs_stability_days': stability,
      'fsrs_difficulty': difficulty,
      'fsrs_retention_prob': retention,
      'fsrs_reps': reps,
      'next_review_at_unix': nextReviewAt,
      'frozen_until_unix': frozenUntil,
      'is_suspended': isSuspended,
      'is_buried': isBuried,
      'is_deleted': isDeleted,
    });
  }

  group('ReviewService.getDueCards', () {
    test(
      'mengembalikan kartu yang sudah jatuh tempo, diurutkan terlama dulu',
      () async {
        await insertCard(id: 'newer', deckId: 'deck-a', nextReviewAt: d - 1);
        await insertCard(id: 'older', deckId: 'deck-a', nextReviewAt: d - 100);

        final List<Card> due = await service.getDueCards('deck-a');

        expect(due.length, 2);
        expect(due.first.id, 'older');
      },
    );

    test(
      'mengecualikan kartu yang belum jatuh tempo (next_review > now)',
      () async {
        await insertCard(id: 'due', deckId: 'deck-a', nextReviewAt: d - 10);
        await insertCard(
          id: 'future',
          deckId: 'deck-a',
          nextReviewAt: d + 86400,
        );

        final List<Card> due = await service.getDueCards('deck-a');

        expect(due.map((c) => c.id), isNot(contains('future')));
        expect(due.length, 1);
      },
    );

    test(
      'mengecualikan kartu yang masih frozen (frozen_until > now)',
      () async {
        await insertCard(id: 'due', deckId: 'deck-a', nextReviewAt: d - 10);
        await insertCard(
          id: 'frozen',
          deckId: 'deck-a',
          nextReviewAt: d - 10,
          frozenUntil: d + 86400,
        );

        final List<Card> due = await service.getDueCards('deck-a');

        expect(due.map((c) => c.id), isNot(contains('frozen')));
        expect(due.length, 1);
      },
    );

    test('menyertakan kartu yang frozen sudah lewat', () async {
      await insertCard(
        id: 'expired-frozen',
        deckId: 'deck-a',
        nextReviewAt: d - 10,
        frozenUntil: d - 100,
      );

      final List<Card> due = await service.getDueCards('deck-a');

      expect(due.map((c) => c.id), contains('expired-frozen'));
    });

    test('mengecualikan kartu soft-deleted', () async {
      await insertCard(
        id: 'deleted',
        deckId: 'deck-a',
        nextReviewAt: d - 10,
        isDeleted: 1,
      );
      await insertCard(id: 'due', deckId: 'deck-a', nextReviewAt: d - 10);

      final List<Card> due = await service.getDueCards('deck-a');

      expect(due.map((c) => c.id), isNot(contains('deleted')));
      expect(due.length, 1);
    });

    test('mengecualikan kartu suspended dan buried', () async {
      await insertCard(
        id: 'suspended',
        deckId: 'deck-a',
        nextReviewAt: d - 10,
        isSuspended: 1,
      );
      await insertCard(
        id: 'buried',
        deckId: 'deck-a',
        nextReviewAt: d - 10,
        isBuried: 1,
      );
      await insertCard(id: 'active', deckId: 'deck-a', nextReviewAt: d - 10);

      final List<Card> due = await service.getDueCards('deck-a');
      expect(due.map((c) => c.id), isNot(contains('suspended')));
      expect(due.map((c) => c.id), isNot(contains('buried')));
      expect(due.map((c) => c.id), contains('active'));

      final int count = await service.getCardsDueCount('deck-a');
      expect(count, 1);
    });

    test('hanya memproses deck yang diminta', () async {
      await insertCard(id: 'in-deck', deckId: 'deck-a', nextReviewAt: d - 10);
      await insertCard(
        id: 'other-deck',
        deckId: 'deck-b',
        nextReviewAt: d - 10,
      );

      final List<Card> due = await service.getDueCards('deck-a');

      expect(due.map((c) => c.id), contains('in-deck'));
      expect(due.map((c) => c.id), isNot(contains('other-deck')));
    });
  });

  group('ReviewService.getNextCard', () {
    test('mengembalikan kartu due pertama atau null bila kosong', () async {
      await insertCard(id: 'a', deckId: 'deck-a', nextReviewAt: d - 50);
      await insertCard(id: 'b', deckId: 'deck-a', nextReviewAt: d - 10);

      final Card? next = await service.getNextCard('deck-a');
      expect(next, isNotNull);
      expect(next!.id, 'a');

      final Card? none = await service.getNextCard('deck-empty');
      expect(none, isNull);
    });
  });

  group('ReviewService.getCardsDueCount', () {
    test('mengembalikan jumlah kartu due yang benar', () async {
      await insertCard(id: 'a', deckId: 'deck-a', nextReviewAt: d - 10);
      await insertCard(id: 'b', deckId: 'deck-a', nextReviewAt: d - 10);
      await insertCard(id: 'future', deckId: 'deck-a', nextReviewAt: d + 100);

      final int count = await service.getCardsDueCount('deck-a');

      expect(count, 2);
    });
  });
}
