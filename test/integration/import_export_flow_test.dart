import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/datasources/local/database_init.dart';
import 'package:q_flow/data/repositories/import_export_repository_impl.dart';
import 'package:q_flow/data/repositories/review_repository_impl.dart';
import 'package:q_flow/domain/usecases/review_service.dart';
import 'package:q_flow/seeds/seed_database.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// E2E Integration Test Phase 5 Week 7 (import/export workflow).
///
/// Scenario: export deck -> (soft) delete deck -> import -> verify data
/// integrity. Berlaku terhadap fixture kanonik (3 decks, 225 cards) dari
/// [SeedDatabase] agar skenario berjalan pada volume data real (bukan toy data).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Database db;
  late ImportExportRepositoryImpl repo;

  setUp(() async {
    db = await _openSeededDatabase();
    repo = ImportExportRepositoryImpl(db);
  });

  tearDown(() async {
    await db.close();
  });

  group('Import/Export workflow E2E', () {
    test('export deck -> delete deck -> import -> data integrity verified', () async {
      final String deckId = SeedDatabase.deckEnglishId;
      final int expectedCards = SeedDatabase.englishDeckCards;

      // 1) EXPORT seluruh deck ke JSON.
      final String json = await repo.exportDeckToJson(deckId);
      final dynamic decoded = jsonDecode(json);
      expect(decoded, isA<Map<String, dynamic>>());
      final Map<String, dynamic> payload = decoded as Map<String, dynamic>;
      expect(payload['format_version'], '1.0');
      expect(payload['deck_name'], 'English Vocabulary');
      expect(payload['card_count'], expectedCards);
      final List<dynamic> exportedCards = payload['cards'] as List<dynamic>;
      expect(exportedCards, hasLength(expectedCards));

      // Snapshot konten tiap card yang diekspor (id urut via created_at_unix).
      final List<String> exportedFronts = exportedCards
          .map((dynamic c) => (c as Map<String, dynamic>)['front'] as String)
          .toList();

      // 2) DELETE deck (soft-delete: decks + cards is_deleted = 1).
      await db.transaction((Transaction txn) async {
        await txn.update(
          'cards',
          <String, Object?>{'is_deleted': 1},
          where: 'deck_id = ?',
          whereArgs: <Object?>[deckId],
        );
        await txn.update(
          'decks',
          <String, Object?>{'is_deleted': 1},
          where: 'id = ?',
          whereArgs: <Object?>[deckId],
        );
      });

      final int activeCount = Sqflite.firstIntValue(
        await db.rawQuery('SELECT COUNT(*) FROM decks WHERE is_deleted = 0'),
      )!;
      expect(
        activeCount,
        2,
        reason: 'setelah soft-delete, hanya 2 deck aktif tersisa',
      );

      await expectLater(
        repo.exportDeckToJson(deckId),
        throwsStateError,
        reason: 'deck yang di-soft-delete tidak boleh bisa di-export lagi',
      );

      // 3) IMPORT kembali JSON yang tadi di-export.
      final ImportExportResult result = await repo.importDeckFromJson(
        json,
        'English Vocabulary',
      );

      expect(result.existed, isFalse);
      expect(result.cardsInserted, expectedCards);
      expect(result.deckId, isNot(deckId));
      expect(result.deckName, 'English Vocabulary');

      final int activeAfterImport = Sqflite.firstIntValue(
        await db.rawQuery('SELECT COUNT(*) FROM decks WHERE is_deleted = 0'),
      )!;
      expect(
        activeAfterImport,
        3,
        reason: 'deck hasil import menjadi deck aktif ke-3',
      );

      // 4) VERIFY integritas: jumlah card & konten identik dengan eksport.
      final int importedCount = Sqflite.firstIntValue(
        await db.rawQuery(
          'SELECT COUNT(*) FROM cards '
          'WHERE deck_id = ? AND is_deleted = 0',
          <Object?>[result.deckId],
        ),
      )!;
      expect(importedCount, expectedCards);

      final List<Map<String, Object?>> importedCards = await db.query(
        'cards',
        columns: const <String>[
          'front_text',
          'back_text',
          'qari_id',
          'harakat_preserved',
        ],
        where: 'deck_id = ? AND is_deleted = 0',
        whereArgs: <Object?>[result.deckId],
      );

      final Set<String> importedFronts = importedCards
          .map((Map<String, Object?> c) => c['front_text'] as String)
          .toSet();
      final Set<String> exportedFrontSet = exportedFronts.toSet();
      expect(
        importedFronts,
        exportedFrontSet,
        reason:
            'setiap front_text yang di-export harus ada di deck hasil import',
      );
    });

    test('roundtrip kedua: export ulang deck hasil import menghasilkan JSON '
        'yang setara kontennya', () async {
      final String deckId = SeedDatabase.deckScienceId;
      final String originalJson = await repo.exportDeckToJson(deckId);

      final ImportExportResult result = await repo.importDeckFromJson(
        originalJson,
        'Islamic Science',
      );

      final String reExportedJson = await repo.exportDeckToJson(result.deckId);
      final Map<String, dynamic> reExported =
          jsonDecode(reExportedJson) as Map<String, dynamic>;
      final Map<String, dynamic> original =
          jsonDecode(originalJson) as Map<String, dynamic>;

      expect(reExported['card_count'], original['card_count']);
      expect(reExported['deck_name'], original['deck_name']);

      final List<dynamic> origCards = original['cards'] as List<dynamic>;
      final List<dynamic> reCards = reExported['cards'] as List<dynamic>;
      expect(reCards, hasLength(origCards.length));

      final Set<String> origSet = origCards
          .map(
            (dynamic c) =>
                '${(c as Map<String, dynamic>)['front']}|${c['back']}|${c['qari_id']}|${c['harakat_preserved']}',
          )
          .toSet();
      final Set<String> reSet = reCards
          .map(
            (dynamic c) =>
                '${(c as Map<String, dynamic>)['front']}|${c['back']}|${c['qari_id']}|${c['harakat_preserved']}',
          )
          .toSet();
      expect(
        reSet,
        origSet,
        reason: 'roundtrip export->import->export harus setara konten card',
      );
    });

    test('import JSON dengan deck baru (non-fixture) tercatat di decks aktif '
        'dan bisa direview', () async {
      final String json = jsonEncode(<String, Object?>{
        'format_version': '1.0',
        'deck_name': 'Surah Ad-Duha',
        'deck_description': 'Deck hasil import manual',
        'card_count': 1,
        'cards': <Map<String, Object?>>[
          <String, Object?>{
            'front': 'وَالضُّحَىٰ',
            'back': 'Demi waktu duha',
            'qari_id': 'qari-001',
            'harakat_preserved': true,
          },
        ],
      });

      final ImportExportResult result = await repo.importDeckFromJson(
        json,
        'Surah Ad-Duha',
      );
      expect(result.cardsInserted, 1);

      final List<Map<String, Object?>> deckRows = await db.query(
        'decks',
        where: 'id = ? AND is_deleted = 0',
        whereArgs: <Object?>[result.deckId],
      );
      expect(deckRows, hasLength(1));
      expect(deckRows.first['total_cards'], 1);
      expect(deckRows.first['new_cards'], 1);

      final List<Map<String, Object?>> cardRows = await db.query(
        'cards',
        where: 'deck_id = ? AND is_deleted = 0',
        whereArgs: <Object?>[result.deckId],
      );
      expect(cardRows, hasLength(1));
      expect(cardRows.first['front_text'], 'وَالضُّحَىٰ');
      expect(cardRows.first['back_text'], 'Demi waktu duha');
      expect(cardRows.first['is_new'], 1);

      // Audit 2026-11-20: card hasil import harus langsung dijadwalkan due,
      // bukan next_review_at_unix NULL yang membuatnya tidak pernah muncul
      // di alur review.
      expect(cardRows.first['next_review_at_unix'], isNotNull);
      expect(deckRows.first['new_cards'], 1);
      expect(
        deckRows.first['due_cards'],
        0,
        reason: 'konvensi schema: kartu baru masuk new_cards, bukan due_cards',
      );

      final ReviewService reviewService = ReviewService(db);
      expect(await reviewService.getCardsDueCount(result.deckId), 1);
      final due = await reviewService.getDueCards(result.deckId);
      expect(due, hasLength(1));
      expect(due.first.id, cardRows.first['id']);

      // Buktikan end-to-end: import -> due -> submitReview -> terjadwal ulang.
      final review = await ReviewRepositoryImpl(
        db: db,
      ).submitReview(cardId: due.first.id, userScore: 4, textMatchResult: null);
      expect(review.fsrsResult.newInterval, greaterThanOrEqualTo(1));

      final Map<String, Object?> reviewedCard = (await db.query(
        'cards',
        where: 'id = ?',
        whereArgs: <Object?>[due.first.id],
      )).first;
      expect(reviewedCard['is_new'], 0);
      expect(
        reviewedCard['next_review_at_unix']! as int,
        greaterThan(DateTime.now().millisecondsSinceEpoch ~/ 1000),
      );

      final Map<String, Object?> deckAfterReview = (await db.query(
        'decks',
        where: 'id = ?',
        whereArgs: <Object?>[result.deckId],
      )).first;
      expect(deckAfterReview['cards_reviewed_today'], 1);
    });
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
