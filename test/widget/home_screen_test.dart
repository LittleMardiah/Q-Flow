import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/study_repository_impl.dart';
import 'package:q_flow/presentation/pages/home_screen.dart';
import 'package:q_flow/presentation/pages/review_screen.dart';
import 'package:sqflite/sqflite.dart';

import 'db_test_utils.dart';

/// Widget tests untuk HomeScreen dengan database nyata (sqflite_common_ffi).
///
/// POLA (proven, tanpa pumpAndSettle):
///   await tester.runAsync(() async {
///     `<operasi DB ffi (open/insert/query)>`
///     await tester.pumpWidget(...);
///     await `Future<void>`.delayed(Duration(milliseconds: 300));
///   });
///   await tester.pump();
///
/// Helfer: [openTestDbAsync], [realAsync], [pumpRealAsync] di db_test_utils.dart.
void main() {
  testWidgets('renders deck list from DB', (tester) async {
    final Database db = await openTestDbAsync(tester);

    await realAsync(tester, () async {
      await insertDeck(
        db,
        id: 'deck-1',
        name: 'Alpha Deck',
        totalCards: 2,
        dueCards: 0,
      );
      await insertDeck(
        db,
        id: 'deck-2',
        name: 'Beta Deck',
        totalCards: 5,
        dueCards: 0,
      );
    });

    await pumpRealAsync(tester, MaterialApp(home: HomeScreen(db: db)));

    await revealOnHome(tester, find.text('Alpha Deck'));
    expect(find.text('Alpha Deck'), findsOneWidget);
    expect(find.text('Beta Deck'), findsOneWidget);
    expect(find.text('2 kartu'), findsOneWidget);
    expect(find.text('5 kartu'), findsOneWidget);

    await realAsync(tester, db.close);
  });

  testWidgets('shows "All caught up" chip when no card is due', (tester) async {
    final Database db = await openTestDbAsync(tester);
    final int future =
        DateTime.now().millisecondsSinceEpoch ~/ 1000 + 86400 * 30;

    await realAsync(tester, () async {
      await insertDeck(
        db,
        id: 'deck-nodue',
        name: 'No Due Deck',
        totalCards: 1,
      );
      await insertCard(
        db,
        id: 'nd-001',
        deckId: 'deck-nodue',
        frontText: 'فوائد',
        backText: 'benefits',
        nextReviewUnix: future,
      );
    });

    await pumpRealAsync(tester, MaterialApp(home: HomeScreen(db: db)));

    await revealOnHome(tester, find.text('No Due Deck'));
    expect(find.text('No Due Deck'), findsOneWidget);
    expect(find.text('Semua tuntas'), findsOneWidget);

    await realAsync(tester, db.close);
  });

  testWidgets('shows "N due" chip when cards are overdue', (tester) async {
    final Database db = await openTestDbAsync(tester);
    final int overdue = DateTime.now().millisecondsSinceEpoch ~/ 1000 - 86400;

    await realAsync(tester, () async {
      await insertDeck(db, id: 'deck-due', name: 'Due Deck', totalCards: 2);
      await insertCard(
        db,
        id: 'due-001',
        deckId: 'deck-due',
        frontText: 'khairan',
        backText: 'good',
        nextReviewUnix: overdue,
      );
      await insertCard(
        db,
        id: 'due-002',
        deckId: 'deck-due',
        frontText: 'sabr',
        backText: 'patience',
        nextReviewUnix: overdue,
      );
    });

    await pumpRealAsync(tester, MaterialApp(home: HomeScreen(db: db)));

    await revealOnHome(tester, find.text('Due Deck'));
    expect(find.text('Due Deck'), findsOneWidget);
    // Chip total di header dan chip deck sama-sama memakai istilah `id`
    // yang sudah dilokalisasi.
    expect(find.text('2 jatuh tempo'), findsNWidgets(2));
    expect(find.text('Semua tuntas'), findsNothing);

    await realAsync(tester, db.close);
  });

  testWidgets('FAB opens the real create-deck form', (tester) async {
    final Database db = await openTestDbAsync(tester);

    await pumpRealAsync(tester, MaterialApp(home: HomeScreen(db: db)));

    await tester.tap(find.text('Buat Dek Baru'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.widgetWithText(AlertDialog, 'Buat Dek Baru'), findsOneWidget);
    expect(find.text('Nama dek'), findsOneWidget);
    expect(find.text('Kategori'), findsOneWidget);
    expect(find.text('Buat'), findsOneWidget);

    await realAsync(tester, db.close);
  });

  testWidgets('tapping recent history reports its exact session', (
    tester,
  ) async {
    final Database db = await openTestDbAsync(tester);
    await realAsync(tester, () async {
      final StudyRepositoryImpl repo = StudyRepositoryImpl(db);
      await repo.ensureSchema();
      await repo.recordSession(
        kind: 'quran',
        contentKey: '1:2',
        title: 'Al-Fatihah : 2',
        score: 3,
        surah: 'Al-Fatihah',
        ayah: 2,
      );
    });

    StudySessionEntry? opened;
    await pumpRealAsync(
      tester,
      MaterialApp(
        home: HomeScreen(db: db, onOpenSession: (session) => opened = session),
      ),
    );

    final Finder recent = find.byKey(const ValueKey<String>('home-recent-1:2'));
    await tester.scrollUntilVisible(recent, 200);
    await tester.tap(recent);
    await tester.pump();

    expect(opened?.contentKey, '1:2');
    expect(opened?.title, 'Al-Fatihah : 2');
    expect(opened?.kind, 'quran');

    await realAsync(tester, db.close);
  });

  testWidgets('history sheet filters sessions and opens an older target', (
    tester,
  ) async {
    final Database db = await openTestDbAsync(tester);
    final List<StudySessionEntry> seeded = await realAsync(tester, () async {
      final StudyRepositoryImpl repo = StudyRepositoryImpl(db);
      await repo.ensureSchema();
      return <StudySessionEntry>[
        await repo.recordSession(
          kind: 'quran',
          contentKey: '1:1',
          title: 'Al-Fatihah : 1',
          score: 3,
        ),
        await repo.recordSession(
          kind: 'vocabulary',
          contentKey: 'vocab-belajar',
          title: 'Belajar',
          score: 1,
        ),
        await repo.recordSession(
          kind: 'quran',
          contentKey: '1:2',
          title: 'Al-Fatihah : 2',
          score: 2,
        ),
        await repo.recordSession(
          kind: 'vocabulary',
          contentKey: 'vocab-masjid',
          title: 'Masjid',
          score: 3,
        ),
      ];
    });

    StudySessionEntry? opened;
    await pumpRealAsync(
      tester,
      MaterialApp(
        home: HomeScreen(db: db, onOpenSession: (session) => opened = session),
      ),
    );

    final Finder open = find.byKey(const ValueKey<String>('home-history-open'));
    await tester.scrollUntilVisible(open, 200);
    await tester.tap(open);
    await tester.pump();
    await realAsync(
      tester,
      () => Future<void>.delayed(const Duration(milliseconds: 350)),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Riwayat Belajar'), findsOneWidget);

    await tester.tap(
      find.byKey(const ValueKey<String>('history-filter-vocabulary')),
    );
    await tester.pump();
    await realAsync(
      tester,
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pump(const Duration(milliseconds: 250));

    final Finder older = find.byKey(
      ValueKey<String>('history-session-${seeded[1].id}'),
    );
    expect(older, findsOneWidget);
    expect(
      find.byKey(ValueKey<String>('history-session-${seeded[2].id}')),
      findsNothing,
    );

    await tester.tap(older);
    await tester.pump();
    await realAsync(
      tester,
      () => Future<void>.delayed(const Duration(milliseconds: 350)),
    );
    await tester.pump(const Duration(milliseconds: 300));

    expect(opened?.id, seeded[1].id);
    expect(opened?.contentKey, 'vocab-belajar');

    await realAsync(tester, db.close);
  });

  testWidgets('tapping a deck navigates to ReviewScreen', (tester) async {
    final Database db = await openTestDbAsync(tester);
    final int overdue = DateTime.now().millisecondsSinceEpoch ~/ 1000 - 86400;

    await realAsync(tester, () async {
      await insertDeck(
        db,
        id: 'deck-nav',
        name: 'Navigate Deck',
        totalCards: 1,
      );
      await insertCard(
        db,
        id: 'nav-001',
        deckId: 'deck-nav',
        frontText: 'الوضوح',
        backText: 'clarity',
        nextReviewUnix: overdue,
      );
    });

    int reviewCompleted = 0;
    await pumpRealAsync(
      tester,
      MaterialApp(
        home: HomeScreen(db: db, onReviewCompleted: () => reviewCompleted++),
      ),
    );

    await revealOnHome(tester, find.text('Navigate Deck'));
    await tester.tap(find.text('Navigate Deck'));
    await tester.pump();
    await realAsync(
      tester,
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(ReviewScreen), findsOneWidget);
    expect(find.text('Review — Navigate Deck'), findsOneWidget);
    expect(find.text('الوضوح'), findsOneWidget);

    await tester.pageBack();
    await tester.pump();
    await realAsync(
      tester,
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pump(const Duration(milliseconds: 400));

    expect(reviewCompleted, 1);
    expect(find.text('Navigate Deck'), findsOneWidget);

    await realAsync(tester, db.close);
  });
}
