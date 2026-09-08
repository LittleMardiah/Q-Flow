import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/presentation/pages/review_screen.dart';
import 'package:sqflite/sqflite.dart';

import 'db_test_utils.dart';

/// Widget tests untuk ReviewScreen dengan database nyata (sqflite_common_ffi).
///
/// POLA (proven) di db_test_utils.dart: SELURUH operasi DB + pumpWidget wajib
/// di dalam `tester.runAsync`, lalu `pump()`/`pump(duration)` untuk render.
/// Tanpa pumpAndSettle.
void main() {
  const String deckId = 'deck-review';
  const String deckName = 'Quran Review';

  Future<void> pumpReview(WidgetTester tester, Database db) async {
    await pumpRealAsync(
      tester,
      MaterialApp(
        home: ReviewScreen(db: db, deckId: deckId, deckName: deckName),
      ),
    );
  }

  Future<void> tapAsync(
    WidgetTester tester,
    Finder finder, {
    Duration dwell = const Duration(milliseconds: 300),
    Duration settle = const Duration(milliseconds: 400),
  }) async {
    await tester.tap(finder);
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(dwell),
    );
    await tester.pump(settle);
  }

  final int overdue =
      DateTime.now().millisecondsSinceEpoch ~/ 1000 - 86400;
  final int future =
      DateTime.now().millisecondsSinceEpoch ~/ 1000 + 86400 * 5;

  testWidgets('shows due card front text and Reveal button', (tester) async {
    final Database db = await openTestDbAsync(tester);
    await realAsync(tester, () async {
      await insertDeck(db, id: deckId, name: deckName, totalCards: 1);
      await insertCard(
        db,
        id: 'rv-001',
        deckId: deckId,
        frontText: 'الرحمن',
        backText: 'The Most Merciful',
        nextReviewUnix: overdue,
      );
    });

    await pumpReview(tester, db);

    expect(find.text('الرحمن'), findsOneWidget);
    expect(find.text('Reveal Answer'), findsOneWidget);
    expect(find.text('The Most Merciful'), findsNothing);

    await realAsync(tester, db.close);
  });

  testWidgets('Reveal Answer shows back text and score buttons',
      (tester) async {
    final Database db = await openTestDbAsync(tester);
    await realAsync(tester, () async {
      await insertDeck(db, id: deckId, name: deckName, totalCards: 1);
      await insertCard(
        db,
        id: 'rv-002',
        deckId: deckId,
        frontText: 'مفتاح',
        backText: 'key',
        nextReviewUnix: overdue,
      );
    });

    await pumpReview(tester, db);

    await tester.tap(find.text('Reveal Answer'));
    await tester.pump();

    expect(find.text('Answer'), findsOneWidget);
    expect(find.text('key'), findsOneWidget);
    expect(find.text('How did you do?'), findsOneWidget);
    for (int i = 0; i < 6; i++) {
      expect(find.text('$i'), findsOneWidget);
    }

    await realAsync(tester, db.close);
  });

  testWidgets('submitting a score saves review and loads next state',
      (tester) async {
    final Database db = await openTestDbAsync(tester);
    await realAsync(tester, () async {
      await insertDeck(db, id: deckId, name: deckName, totalCards: 1);
      await insertCard(
        db,
        id: 'rv-003',
        deckId: deckId,
        frontText: 'بركة',
        backText: 'blessing',
        nextReviewUnix: overdue,
      );
    });

    await pumpReview(tester, db);

    await tester.tap(find.text('Reveal Answer'));
    await tester.pump();
    await tapAsync(tester, find.text('3'));

    expect(find.textContaining('Next review in '), findsOneWidget);
    expect(find.text('No cards are due right now. Great job!'), findsOneWidget);

    await realAsync(tester, db.close);
  });

  testWidgets('shows empty state when no cards are due', (tester) async {
    final Database db = await openTestDbAsync(tester);
    await realAsync(tester, () async {
      await insertDeck(db, id: deckId, name: deckName, totalCards: 0);
    });

    await pumpReview(tester, db);

    expect(find.text('No cards are due right now. Great job!'), findsOneWidget);

    await realAsync(tester, db.close);
  });

  testWidgets('frozen card shows Force Review and can be force-reviewed',
      (tester) async {
    final Database db = await openTestDbAsync(tester);
    await realAsync(tester, () async {
      await insertDeck(db, id: deckId, name: deckName, totalCards: 1);
      await insertCard(
        db,
        id: 'rv-005',
        deckId: deckId,
        frontText: 'نور',
        backText: 'light',
        nextReviewUnix: future,
        frozenUntilUnix: future,
      );
    });

    await pumpReview(tester, db);

    expect(
      find.text('1 card(s) are frozen until the backlog interval expires.'),
      findsOneWidget,
    );
    expect(find.text('Force Review'), findsOneWidget);

    await tapAsync(tester, find.text('Force Review'));

    expect(find.text('نور'), findsOneWidget);
    expect(
      find.textContaining('Force review — this card is frozen until'),
      findsOneWidget,
    );

    await realAsync(tester, db.close);
  });
}