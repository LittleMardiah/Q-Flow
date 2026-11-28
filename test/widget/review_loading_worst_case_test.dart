import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/presentation/pages/review_screen.dart';
import 'package:sqflite/sqflite.dart';

import 'db_test_utils.dart';

/// ReviewScreen: pemuatan kartu yang tumpang tindih, ketukan ganda pada skor
/// dan pemilih Qari, serta meninggalkan layar saat kartu masih dimuat.
void main() {
  const String deckId = 'deck-review-worst';
  const String deckName = 'Review Worst';

  int overdueUnix() => DateTime.now().millisecondsSinceEpoch ~/ 1000 - 3600;

  Future<void> pumpReview(WidgetTester tester, Database db) async {
    await pumpRealAsync(
      tester,
      MaterialApp(
        home: ReviewScreen(db: db, deckId: deckId, deckName: deckName),
      ),
    );
  }

  Future<int> reviewCount(Database db) async {
    final List<Map<String, Object?>> rows = await db.rawQuery(
      'SELECT COUNT(*) AS cnt FROM reviews',
    );
    return Sqflite.firstIntValue(rows) ?? 0;
  }

  testWidgets('ketukan ganda tombol skor hanya menyimpan satu review', (
    tester,
  ) async {
    final Database db = await openTestDbAsync(tester);
    await realAsync(tester, () async {
      await insertDeck(db, id: deckId, name: deckName, totalCards: 1);
      await insertCard(
        db,
        id: 'rv-double',
        deckId: deckId,
        frontText: 'بركة',
        backText: 'blessing',
        nextReviewUnix: overdueUnix(),
      );
    });

    await pumpReview(tester, db);
    await tester.tap(find.text('Reveal Answer'));
    await tester.pump();

    // Dua ketukan pada frame yang sama (tombol belum sempat disabled).
    await tester.tap(find.text('3'));
    await tester.tap(find.text('3'));
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 700)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(await realAsync(tester, () => reviewCount(db)), 1);
    expect(find.text('No cards are due right now. Great job!'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await realAsync(tester, db.close);
  });

  testWidgets('meninggalkan layar saat kartu dimuat tidak memicu setState', (
    tester,
  ) async {
    final Database db = await openTestDbAsync(tester);
    addTearDown(db.close);
    await realAsync(tester, () async {
      await insertDeck(db, id: deckId, name: deckName, totalCards: 1);
      await insertCard(
        db,
        id: 'rv-dispose',
        deckId: deckId,
        frontText: 'الرحمن',
        backText: 'The Most Merciful',
        nextReviewUnix: overdueUnix(),
      );
    });

    await tester.pumpWidget(
      MaterialApp(
        home: ReviewScreen(db: db, deckId: deckId, deckName: deckName),
      ),
    );
    await tester.pump();

    // Layar dibuang sebelum query kartu selesai.
    await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 500)),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
  });

  testWidgets('ketukan ganda ikon Qari tidak membuka dua sheet', (
    tester,
  ) async {
    final Database db = await openTestDbAsync(tester);
    await realAsync(tester, () async {
      await insertDeck(db, id: deckId, name: deckName, totalCards: 1);
      await insertCard(
        db,
        id: 'rv-qari',
        deckId: deckId,
        frontText: 'مفتاح',
        backText: 'key',
        nextReviewUnix: overdueUnix(),
      );
    });

    await pumpReview(tester, db);
    final Finder qariButton = find.byIcon(Icons.person_search);
    expect(qariButton, findsOneWidget);

    await tester.tap(qariButton);
    // Tap kedua sesudah route sheet ter-push (barrier aktif); guard layar tetap
    // mencegah pemanggilan kedua jika keduanya sampai ke handler.
    await tester.tap(qariButton, warnIfMissed: false);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Select Qari'), findsOneWidget);
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(tester.takeException(), isNull);

    await realAsync(tester, db.close);
  });

  testWidgets('Force Review cepat berulang tidak menumpuk pemuatan', (
    tester,
  ) async {
    final Database db = await openTestDbAsync(tester);
    await realAsync(tester, () async {
      await insertDeck(db, id: deckId, name: deckName, totalCards: 1);
      await insertCard(
        db,
        id: 'rv-frozen',
        deckId: deckId,
        frontText: 'الصبر',
        backText: 'patience',
        nextReviewUnix: DateTime.now().millisecondsSinceEpoch ~/ 1000 + 3600,
        frozenUntilUnix: DateTime.now().millisecondsSinceEpoch ~/ 1000 + 3600,
      );
    });

    await pumpReview(tester, db);
    expect(
      find.text('1 card(s) are frozen until the backlog interval expires.'),
      findsOneWidget,
    );

    final Finder force = find.text('Force Review');
    await tester.tap(force);
    await tester.tap(force);
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 600)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('الصبر'), findsOneWidget);
    expect(find.text('Reveal Answer'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(tester.takeException(), isNull);

    await realAsync(tester, db.close);
  });
}
