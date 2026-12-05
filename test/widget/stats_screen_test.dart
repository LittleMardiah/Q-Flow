import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/study_repository_impl.dart';
import 'package:q_flow/presentation/pages/stats_screen.dart';
import 'package:sqflite/sqflite.dart';

import 'db_test_utils.dart';

/// Widget tests untuk StatsScreen dengan database nyata (sqflite_common_ffi).
///
/// POLA (proven) di db_test_utils.dart: SELURUH operasi DB + pumpWidget wajib
/// di dalam `tester.runAsync`, lalu `pump()`/`pump(duration)` untuk render.
/// Tanpa pumpAndSettle.
void main() {
  Future<void> pumpStats(WidgetTester tester, Database? db) async {
    await pumpRealAsync(tester, MaterialApp(home: StatsScreen(db: db)));
  }

  Future<void> switchTab(WidgetTester tester, String label) async {
    await switchTabAsync(tester, find.text(label));
  }

  String todayDate() {
    final DateTime now = DateTime.now();
    return '${now.year.toString().padLeft(4, '0')}-'
        '${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}';
  }

  testWidgets('shows empty state when there are no reviews', (tester) async {
    final Database db = await openTestDbAsync(tester);

    await pumpStats(tester, db);

    expect(
      find.text(
        'Belum ada data ulasan. Mulai belajar untuk melihat progres Anda.',
      ),
      findsOneWidget,
    );

    await realAsync(tester, db.close);
  });

  testWidgets('shows error state with Try again button when db is null', (
    tester,
  ) async {
    await pumpStats(tester, null);

    expect(
      find.text('Gagal memuat statistik. Silakan coba lagi.'),
      findsOneWidget,
    );
    expect(find.text('Coba lagi'), findsOneWidget);
  });

  testWidgets('Overview renders retention rate, forecast and streak cards', (
    tester,
  ) async {
    final Database db = await openTestDbAsync(tester);
    final String today = todayDate();
    await realAsync(tester, () async {
      await insertDeck(db, id: 'deck-stats', name: 'Stats Deck', totalCards: 2);
      await insertCard(
        db,
        id: 'st-001',
        deckId: 'deck-stats',
        frontText: 'الفجر',
        backText: 'dawn',
      );
      await insertCard(
        db,
        id: 'st-002',
        deckId: 'deck-stats',
        frontText: 'الصبر',
        backText: 'patience',
      );
      await insertReview(
        db,
        id: 'rev-001',
        cardId: 'st-001',
        deckId: 'deck-stats',
        score: 4,
        reviewDate: today,
      );
      await insertReview(
        db,
        id: 'rev-002',
        cardId: 'st-002',
        deckId: 'deck-stats',
        score: 2,
        reviewDate: today,
      );
    });

    await pumpStats(tester, db);

    expect(find.text('Tingkat Retensi (30 hari)'), findsOneWidget);
    expect(find.text('50.0%'), findsOneWidget);
    expect(find.text('1/2 ulasan lulus'), findsOneWidget);
    expect(find.text('Perkiraan Kartu Jatuh Tempo'), findsOneWidget);
    expect(find.text('hari beruntun'), findsOneWidget);

    await realAsync(tester, db.close);
  });

  testWidgets('refreshListenable reloads statistics after data changes', (
    tester,
  ) async {
    final Database db = await openTestDbAsync(tester);
    final ValueNotifier<int> refresh = ValueNotifier<int>(0);
    addTearDown(refresh.dispose);

    await pumpRealAsync(
      tester,
      MaterialApp(
        home: StatsScreen(db: db, refreshListenable: refresh),
      ),
    );
    expect(
      find.text(
        'Belum ada data ulasan. Mulai belajar untuk melihat progres Anda.',
      ),
      findsOneWidget,
    );

    final String today = todayDate();
    await realAsync(tester, () async {
      await insertDeck(db, id: 'deck-refresh', name: 'Refresh Deck');
      await insertCard(
        db,
        id: 'refresh-001',
        deckId: 'deck-refresh',
        frontText: 'الفجر',
        backText: 'dawn',
      );
      await insertReview(
        db,
        id: 'refresh-review',
        cardId: 'refresh-001',
        deckId: 'deck-refresh',
        score: 4,
        reviewDate: today,
      );
    });

    refresh.value++;
    await tester.pump();
    await settleAsync(tester);

    expect(find.text('Tingkat Retensi (30 hari)'), findsOneWidget);
    expect(find.text('100.0%'), findsOneWidget);

    await realAsync(tester, db.close);
  });

  testWidgets('Retention tab renders daily retention chart card', (
    tester,
  ) async {
    final Database db = await openTestDbAsync(tester);
    final String today = todayDate();
    await realAsync(tester, () async {
      await insertDeck(db, id: 'deck-stats', name: 'Stats Deck', totalCards: 1);
      await insertCard(
        db,
        id: 'st-001',
        deckId: 'deck-stats',
        frontText: 'الفجر',
        backText: 'dawn',
      );
      await insertReview(
        db,
        id: 'rev-001',
        cardId: 'st-001',
        deckId: 'deck-stats',
        score: 4,
        reviewDate: today,
      );
    });

    await pumpStats(tester, db);
    await switchTab(tester, 'Retensi');

    expect(find.text('Retensi Harian (30 hari terakhir)'), findsOneWidget);

    await realAsync(tester, db.close);
  });

  testWidgets('Study tab reports all-time total and labels the 500-row chart', (
    tester,
  ) async {
    final Database db = await openTestDbAsync(tester);
    await realAsync(tester, () async {
      await StudyRepositoryImpl(db).ensureSchema();
      final Batch batch = db.batch();
      final DateTime now = DateTime.now();
      for (int i = 0; i < 501; i++) {
        final DateTime created = now.subtract(Duration(minutes: i));
        batch.insert('study_sessions', <String, Object?>{
          'id': 'stats-study-$i',
          'user_id': 'default-user',
          'kind': 'quran',
          'content_key': 'stats-item-$i',
          'title': 'Ayat $i',
          'score': i < 495 ? 3 : 1,
          'created_at': created.toIso8601String(),
          'created_at_unix': created.millisecondsSinceEpoch ~/ 1000,
        });
      }
      await batch.commit(noResult: true);
    });

    await pumpStats(tester, db);
    await switchTab(tester, 'Belajar');

    expect(find.text('Retensi Sesi Belajar'), findsOneWidget);
    expect(find.textContaining('501 sesi ·'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.textContaining('Menampilkan 500 sesi terbaru dari 501 sesi'),
      240,
      scrollable: find.byType(Scrollable).last,
    );
    expect(
      find.textContaining('Menampilkan 500 sesi terbaru dari 501 sesi'),
      findsOneWidget,
    );

    await realAsync(tester, db.close);
  });

  testWidgets('Streak tab renders current and longest streak metric cards', (
    tester,
  ) async {
    final Database db = await openTestDbAsync(tester);
    final String today = todayDate();
    await realAsync(tester, () async {
      await insertDeck(db, id: 'deck-stats', name: 'Stats Deck', totalCards: 1);
      await insertCard(
        db,
        id: 'st-001',
        deckId: 'deck-stats',
        frontText: 'الفجر',
        backText: 'dawn',
      );
      await insertReview(
        db,
        id: 'rev-001',
        cardId: 'st-001',
        deckId: 'deck-stats',
        score: 5,
        reviewDate: today,
      );
    });

    await pumpStats(tester, db);
    await switchTab(tester, 'Rentetan');

    expect(find.text('Rentetan Saat Ini'), findsOneWidget);
    expect(find.text('Rentetan Terpanjang'), findsOneWidget);
    expect(find.text('1 hari'), findsNWidgets(2));

    await realAsync(tester, db.close);
  });
}
