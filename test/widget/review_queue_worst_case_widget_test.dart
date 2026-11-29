import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/presentation/pages/review_screen.dart';
import 'package:sqflite/sqflite.dart';

import 'db_test_utils.dart';

/// Putaran 60 — ReviewScreen pada antrean besar dan baris kartu rusak.
void main() {
  const String deckId = 'deck-queue';
  const String deckName = 'Antrean Uji';

  Future<void> pumpReview(WidgetTester tester, Database db) async {
    await pumpRealAsync(
      tester,
      MaterialApp(
        home: ReviewScreen(db: db, deckId: deckId, deckName: deckName),
      ),
    );
  }

  Future<void> tapAsync(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pump(const Duration(milliseconds: 400));
  }

  Future<void> insertQueueCard(
    Database db, {
    required String id,
    required int dueUnix,
  }) async {
    final int now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    await db.insert('cards', <String, Object?>{
      'id': id,
      'deck_id': deckId,
      'user_id': 'default-user',
      'front_text': 'Depan $id',
      'back_text': 'Belakang $id',
      'fsrs_stability_days': 1.0,
      'fsrs_difficulty': 0.5,
      'fsrs_retention_prob': 0.95,
      'fsrs_reps': 1,
      'next_review_at_unix': dueUnix,
      'is_new': 0,
      'created_at': DateTime.now().toIso8601String(),
      'updated_at': DateTime.now().toIso8601String(),
      'created_at_unix': now,
      'updated_at_unix': now,
    });
  }

  testWidgets('antrean 200 kartu berjadwal sama tampil berurutan per id', (
    tester,
  ) async {
    final int due = DateTime.now().millisecondsSinceEpoch ~/ 1000 - 3600;
    final Database db = await openTestDbAsync(tester);
    await realAsync(tester, () async {
      await insertDeck(db, id: deckId, name: deckName, totalCards: 200);
      final Batch batch = db.batch();
      for (int i = 0; i < 200; i++) {
        batch.insert('cards', <String, Object?>{
          'id': 'q-${i.toString().padLeft(3, '0')}',
          'deck_id': deckId,
          'user_id': 'default-user',
          'front_text': 'Depan q-${i.toString().padLeft(3, '0')}',
          'back_text': 'Belakang q-$i',
          'fsrs_stability_days': 1.0,
          'fsrs_difficulty': 0.5,
          'fsrs_retention_prob': 0.95,
          'fsrs_reps': 1,
          'next_review_at_unix': due,
          'is_new': 0,
          'created_at': DateTime.now().toIso8601String(),
          'updated_at': DateTime.now().toIso8601String(),
          'created_at_unix': due,
          'updated_at_unix': due,
        });
      }
      await batch.commit(noResult: true);
    });

    await pumpReview(tester, db);
    expect(find.text('Depan q-000'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tapAsync(tester, find.text('Reveal Answer'));
    await tapAsync(tester, find.text('4'));

    expect(find.text('Depan q-001'), findsOneWidget);
    expect(
      find.textContaining('Next review in '),
      findsOneWidget,
      reason: 'kartu pertama tersimpan lalu antrean maju satu langkah',
    );
    expect(tester.takeException(), isNull);

    await realAsync(tester, db.close);
  });

  testWidgets('baris kartu tanpa id dilewati, kartu valid tetap direview', (
    tester,
  ) async {
    final int now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final Database db = await openTestDbAsync(tester);
    await realAsync(tester, () async {
      await insertDeck(db, id: deckId, name: deckName, totalCards: 2);
      await insertQueueCard(db, id: 'kartu-valid', dueUnix: now - 60);
      await insertQueueCard(db, id: '   ', dueUnix: now - 3600);
    });

    await pumpReview(tester, db);

    expect(find.text('Depan kartu-valid'), findsOneWidget);
    expect(find.text('Reveal Answer'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tapAsync(tester, find.text('Reveal Answer'));
    await tapAsync(tester, find.text('3'));

    expect(find.text('No cards are due right now. Great job!'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await realAsync(tester, db.close);
  });
}
