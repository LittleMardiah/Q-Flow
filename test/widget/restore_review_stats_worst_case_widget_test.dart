import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/backup_repository_impl.dart';
import 'package:q_flow/presentation/pages/review_screen.dart';
import 'package:q_flow/presentation/pages/stats_screen.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'db_test_utils.dart';

/// Widget-level: restore korup tidak boleh mengubah antrean Review yang aktif,
/// dan Stats harus tetap finite saat membaca data legacy bertipe REAL/rusak.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final int overdue = DateTime.now().millisecondsSinceEpoch ~/ 1000 - 3600;

  Future<void> pumpReview(
    WidgetTester tester,
    Database db, {
    required String deckId,
    required String deckName,
  }) async {
    await pumpRealAsync(
      tester,
      MaterialApp(
        home: ReviewScreen(db: db, deckId: deckId, deckName: deckName),
      ),
    );
  }

  testWidgets('corrupt restore leaves the active Review queue untouched', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    final Database db = await openTestDbAsync(tester);
    addTearDown(db.close);
    final BackupRepositoryImpl backup = BackupRepositoryImpl(db);

    await realAsync(tester, () async {
      await insertDeck(db, id: 'deck-a', name: 'Deck A', totalCards: 1);
      await insertCard(
        db,
        id: 'card-a',
        deckId: 'deck-a',
        frontText: 'الفجر',
        backText: 'fajar',
        nextReviewUnix: overdue,
      );
    });
    final String active = await realAsync(tester, backup.exportBackupJson);

    await realAsync(tester, () async {
      await db.delete('cards');
      await db.delete('decks');
      await insertDeck(db, id: 'deck-b', name: 'Deck B', totalCards: 1);
      await insertCard(
        db,
        id: 'card-b',
        deckId: 'deck-b',
        frontText: 'الشفع',
        backText: 'genap',
        nextReviewUnix: overdue,
      );
    });
    final Map<String, dynamic> corrupt = jsonDecode(
      await realAsync(tester, backup.exportBackupJson),
    ) as Map<String, dynamic>;
    final Map<String, dynamic> data = corrupt['data'] as Map<String, dynamic>;
    final Map<String, dynamic> card = Map<String, dynamic>.from(
      (data['cards'] as List<dynamic>).single as Map<String, dynamic>,
    );
    card['fsrs_stability_days'] = 'rusak';
    data['cards'] = <dynamic>[card];

    await realAsync(tester, () async {
      await db.delete('cards');
      await db.delete('decks');
      await insertDeck(db, id: 'deck-a', name: 'Deck A', totalCards: 1);
      await insertCard(
        db,
        id: 'card-a',
        deckId: 'deck-a',
        frontText: 'الفجر',
        backText: 'fajar',
        nextReviewUnix: overdue,
      );
    });
    await realAsync(tester, () => backup.restoreFromJson(active));

    await pumpReview(tester, db, deckId: 'deck-a', deckName: 'Deck A');
    expect(find.text('الفجر'), findsOneWidget);
    expect(find.text('الشفع'), findsNothing);

    // Payload korup ditolak; layar yang dipasang ulang tetap membaca kartu A.
    final bool rejected = await realAsync(tester, () async {
      try {
        await backup.restoreFromJson(jsonEncode(corrupt));
        return false;
      } on BackupValidationException {
        return true;
      }
    });
    expect(rejected, isTrue);
    await pumpReview(tester, db, deckId: 'deck-a', deckName: 'Deck A');
    expect(find.text('الفجر'), findsOneWidget);
    expect(find.text('الشفع'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Stats renders finite values from legacy REAL and bad dates', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 2800);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    final Database db = await openTestDbAsync(tester);
    addTearDown(db.close);
    await realAsync(tester, () async {
      await insertDeck(db, id: 'deck-stats', name: 'Stats', totalCards: 1);
      await insertCard(
        db,
        id: 'card-stats',
        deckId: 'deck-stats',
        frontText: 'الفجر',
        backText: 'fajar',
        nextReviewUnix: overdue,
      );
      final DateTime now = DateTime.now();
      final int unix = now.millisecondsSinceEpoch ~/ 1000;
      final String today =
          '${now.year.toString().padLeft(4, '0')}-'
          '${now.month.toString().padLeft(2, '0')}-'
          '${now.day.toString().padLeft(2, '0')}';
      for (final (String id, String date, Object score)
          in <(String, String, Object)>[
            ('legacy-real', today, 4.5),
            ('legacy-bad-date', 'bukan-tanggal', 2),
          ]) {
        await db.insert('reviews', <String, Object?>{
          'id': id,
          'card_id': 'card-stats',
          'deck_id': 'deck-stats',
          'user_id': 'default-user',
          'review_date': date,
          'review_datetime': now.toIso8601String(),
          'review_datetime_unix': unix,
          'score': score,
          'score_label': 'legacy',
          'time_taken_ms': 90000.5,
          'id_sync_status': 'local',
          'created_at': now.toIso8601String(),
          'updated_at': now.toIso8601String(),
          'created_at_unix': unix,
          'updated_at_unix': unix,
          'is_deleted': 0,
        });
      }
    });

    await pumpRealAsync(
      tester,
      MaterialApp(home: StatsScreen(db: db)),
      dwell: const Duration(milliseconds: 900),
    );
    await realAsync(
      tester,
      () => Future<void>.delayed(const Duration(milliseconds: 400)),
    );
    await tester.pump();

    expect(find.text('Ringkasan'), findsOneWidget);
    final List<String> texts = tester
        .widgetList<Text>(find.byType(Text))
        .map((Text t) => t.data ?? '')
        .toList();
    expect(texts.any((String t) => t.contains('NaN')), isFalse);
    expect(texts.any((String t) => t.contains('Infinity')), isFalse);
    expect(tester.takeException(), isNull);
  });
}
