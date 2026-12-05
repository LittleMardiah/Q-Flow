import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/presentation/pages/stats_screen.dart';
import 'package:sqflite/sqflite.dart';

import 'db_test_utils.dart';

/// StatsScreen harus tahan terhadap riwayat kosong, ribuan entri, tanggal
/// rusak, layar sempit 320 px, dan ketukan ulang pada tombol retry.
void main() {
  Future<void> pumpStats(WidgetTester tester, Database? db) async {
    await pumpRealAsync(tester, MaterialApp(home: StatsScreen(db: db)));
  }

  /// Pada lebar 320 px TabBar bersifat scrollable sehingga tab kanan berada
  /// di luar layar. Pindah lewat TabController agar tidak bergantung gesture.
  Future<void> switchTab(WidgetTester tester, String label) async {
    final TabBar bar = tester.widget<TabBar>(find.byType(TabBar));
    final int index = bar.tabs.indexWhere(
      (Widget tab) => tab is Tab && tab.text == label,
    );
    expect(index, greaterThanOrEqualTo(0), reason: 'tab $label tidak ada');
    bar.controller!.animateTo(index);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 350)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
  }

  void useNarrowSurface(WidgetTester tester) {
    tester.view.physicalSize = const Size(320, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  }

  String dateKey(DateTime day) {
    final DateTime utc = day.toUtc();
    return '${utc.year.toString().padLeft(4, '0')}-'
        '${utc.month.toString().padLeft(2, '0')}-'
        '${utc.day.toString().padLeft(2, '0')}';
  }

  /// Tanggal lokal (konvensi `review_date`), dinormalisasi ke UTC-date-only.
  DateTime today() {
    final DateTime now = DateTime.now();
    return DateTime.utc(now.year, now.month, now.day);
  }

  testWidgets('layar 320 px bertahan dengan ribuan review dan angka ekstrem', (
    tester,
  ) async {
    useNarrowSurface(tester);
    final Database db = await openTestDbAsync(tester);
    await realAsync(tester, () async {
      await insertDeck(db, id: 'deck-narrow', name: 'Narrow', totalCards: 1);
      await insertCard(
        db,
        id: 'narrow-001',
        deckId: 'deck-narrow',
        frontText: 'الفجر',
        backText: 'dawn',
      );
      final DateTime end = today();
      final Batch batch = db.batch();
      for (int i = 0; i < 2400; i++) {
        final DateTime day = end.subtract(Duration(days: i % 40));
        batch.insert('reviews', <String, Object?>{
          'id': 'narrow-review-$i',
          'card_id': 'narrow-001',
          'deck_id': 'deck-narrow',
          'user_id': 'default-user',
          'review_date': dateKey(day),
          'review_datetime': day.toIso8601String(),
          'review_datetime_unix': day.millisecondsSinceEpoch ~/ 1000,
          'score': i % 6,
          'score_label': 'test',
          'time_taken_ms': 500,
          'review_type': 'normal',
          'harakat_stripped_match': 0,
          'fsrs_stability_before': 1.0,
          'fsrs_difficulty_before': 0.5,
          'fsrs_stability_after': 2.0,
          'fsrs_difficulty_after': 0.4,
          'fsrs_next_interval_days': 1.0,
          'id_sync_status': 'local',
          'created_at': day.toIso8601String(),
          'updated_at': day.toIso8601String(),
          'created_at_unix': day.millisecondsSinceEpoch ~/ 1000,
          'updated_at_unix': day.millisecondsSinceEpoch ~/ 1000,
          'is_deleted': 0,
        });
      }
      await batch.commit(noResult: true);
    });

    await pumpStats(tester, db);
    expect(tester.takeException(), isNull);
    expect(find.textContaining('NaN'), findsNothing);

    for (final String tab in <String>[
      'Belajar',
      'Retensi',
      'Faktor Kemudahan',
      'Rentetan',
      'Ringkasan',
    ]) {
      await switchTab(tester, tab);
      expect(tester.takeException(), isNull, reason: 'tab $tab overflow/error');
    }

    expect(find.text('Tingkat Retensi (30 hari)'), findsOneWidget);
    expect(find.textContaining('NaN'), findsNothing);
    await realAsync(tester, db.close);
  });

  testWidgets('tanggal review rusak tidak membuat tab Streak gagal', (
    tester,
  ) async {
    useNarrowSurface(tester);
    final Database db = await openTestDbAsync(tester);
    final String day = dateKey(today());
    await realAsync(tester, () async {
      await insertDeck(db, id: 'deck-bad-date', name: 'Bad Date');
      await insertCard(
        db,
        id: 'bad-date-001',
        deckId: 'deck-bad-date',
        frontText: 'الصبر',
        backText: 'patience',
      );
      for (final (String id, String value) in <(String, String)>[
        ('bad-date-1', ''),
        ('bad-date-2', 'not-a-date'),
        ('bad-date-3', '2026-02-30'),
        ('bad-date-4', '2026-13-45'),
        ('bad-date-5', '9999-12-31'),
      ]) {
        await db.insert('reviews', <String, Object?>{
          'id': id,
          'card_id': 'bad-date-001',
          'deck_id': 'deck-bad-date',
          'user_id': 'default-user',
          'review_date': value,
          'review_datetime': DateTime.now().toIso8601String(),
          'review_datetime_unix': 0,
          'score': 4,
          'score_label': 'test',
          'review_type': 'normal',
          'harakat_stripped_match': 0,
          'id_sync_status': 'local',
          'created_at': DateTime.now().toIso8601String(),
          'updated_at': DateTime.now().toIso8601String(),
          'created_at_unix': 0,
          'updated_at_unix': 0,
          'is_deleted': 0,
        });
      }
      await insertReview(
        db,
        id: 'bad-date-valid',
        cardId: 'bad-date-001',
        deckId: 'deck-bad-date',
        score: 5,
        reviewDate: day,
      );
    });

    await pumpStats(tester, db);
    await switchTab(tester, 'Rentetan');

    expect(find.text('Rentetan Saat Ini'), findsOneWidget);
    expect(find.text('Rentetan Terpanjang'), findsOneWidget);
    expect(find.text('1 hari'), findsNWidgets(2));
    expect(tester.takeException(), isNull);

    await realAsync(tester, db.close);
  });

  testWidgets('riwayat kosong menampilkan panduan di semua tab tanpa NaN', (
    tester,
  ) async {
    useNarrowSurface(tester);
    final Database db = await openTestDbAsync(tester);

    await pumpStats(tester, db);
    expect(
      find.text(
        'Belum ada data ulasan. Mulai belajar untuk melihat progres Anda.',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('NaN'), findsNothing);

    for (final String tab in <String>[
      'Belajar',
      'Retensi',
      'Faktor Kemudahan',
      'Rentetan',
    ]) {
      await switchTab(tester, tab);
      expect(tester.takeException(), isNull, reason: 'tab $tab');
      expect(find.textContaining('NaN'), findsNothing);
    }

    await realAsync(tester, db.close);
  });

  testWidgets('ketukan ganda Try again tidak menumpuk permintaan', (
    tester,
  ) async {
    useNarrowSurface(tester);
    await pumpStats(tester, null);

    expect(
      find.text('Gagal memuat statistik. Silakan coba lagi.'),
      findsOneWidget,
    );

    final Finder retry = find.text('Coba lagi');
    await tester.tap(retry);
    await tester.tap(retry);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(
      find.text('Gagal memuat statistik. Silakan coba lagi.'),
      findsOneWidget,
    );
    expect(retry, findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
