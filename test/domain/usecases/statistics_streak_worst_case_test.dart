import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/statistics_repository_impl.dart';
import 'package:sqflite/sqflite.dart';

import '../../widget/db_test_utils.dart';

/// Statistik (streak/retensi) harus deterministik dan bebas exception untuk
/// riwayat kosong, ribuan baris, tanggal berjam/zona, tanggal rusak, dan
/// tanggal batas (0001 / 9999).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Database db;
  final StatisticsRepositoryImpl Function(Database) repo =
      StatisticsRepositoryImpl.new;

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

  setUp(() async {
    db = await openTestDatabase();
    await insertDeck(db, id: 'deck-stats-worst', name: 'Worst Stats');
    await insertCard(
      db,
      id: 'card-stats-worst',
      deckId: 'deck-stats-worst',
      frontText: 'الفجر',
      backText: 'dawn',
    );
  });

  tearDown(() async {
    await db.close();
  });

  Future<void> insertBatch(int count, String Function(int i) reviewDate) async {
    final Batch batch = db.batch();
    for (int i = 0; i < count; i++) {
      batch.insert('reviews', <String, Object?>{
        'id': 'worst-review-$i',
        'card_id': 'card-stats-worst',
        'deck_id': 'deck-stats-worst',
        'user_id': 'default-user',
        'review_date': reviewDate(i),
        'review_datetime': DateTime.now().toIso8601String(),
        'review_datetime_unix': DateTime.now().millisecondsSinceEpoch ~/ 1000,
        'score': i.isEven ? 4 : 2,
        'score_label': 'test',
        'time_taken_ms': 1500,
        'review_type': 'normal',
        'harakat_stripped_match': 0,
        'fsrs_stability_before': 1.0,
        'fsrs_difficulty_before': 0.5,
        'fsrs_stability_after': 2.0,
        'fsrs_difficulty_after': 0.4,
        'fsrs_next_interval_days': 3.0,
        'id_sync_status': 'local',
        'created_at': DateTime.now().toIso8601String(),
        'updated_at': DateTime.now().toIso8601String(),
        'created_at_unix': DateTime.now().millisecondsSinceEpoch ~/ 1000,
        'updated_at_unix': DateTime.now().millisecondsSinceEpoch ~/ 1000,
        'is_deleted': 0,
      });
    }
    await batch.commit(noResult: true);
  }

  test(
    'ribuan review lintas 900 hari menghasilkan streak deterministik',
    () async {
      final DateTime end = today();
      // Satu review per hari selama 900 hari berturut-turut, plus 3.000 baris
      // tambahan yang tersebar di rentang yang sama.
      await insertBatch(
        900,
        (int i) => dateKey(end.subtract(Duration(days: i))),
      );
      final Batch extra = db.batch();
      for (int i = 0; i < 3000; i++) {
        final DateTime day = end.subtract(Duration(days: i % 900));
        extra.insert('reviews', <String, Object?>{
          'id': 'extra-review-$i',
          'card_id': 'card-stats-worst',
          'deck_id': 'deck-stats-worst',
          'user_id': 'default-user',
          'review_date': dateKey(day),
          'review_datetime': day.toIso8601String(),
          'review_datetime_unix': day.millisecondsSinceEpoch ~/ 1000,
          'score': 3,
          'score_label': 'test',
          'time_taken_ms': 900,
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
      await extra.commit(noResult: true);

      final DailyStreakResult first = await repo(db).getDailyStreak();
      final DailyStreakResult second = await repo(db).getDailyStreak();

      expect(first.currentStreak, 900);
      expect(first.longestStreak, 900);
      // Deterministik: query berulang memberi angka yang sama.
      expect(second.currentStreak, first.currentStreak);
      expect(second.longestStreak, first.longestStreak);
    },
  );

  test('review_date berjam/zona tetap dihitung pada hari yang benar', () async {
    final String day = dateKey(today());
    await insertReview(
      db,
      id: 'review-iso-1',
      cardId: 'card-stats-worst',
      deckId: 'deck-stats-worst',
      score: 5,
      reviewDate: '${day}T23:45:10Z',
    );
    await insertReview(
      db,
      id: 'review-iso-2',
      cardId: 'card-stats-worst',
      deckId: 'deck-stats-worst',
      score: 4,
      reviewDate: ' $day ',
    );

    final DailyStreakResult streak = await repo(db).getDailyStreak();
    expect(streak.currentStreak, 1, reason: 'dua baris di hari sama = 1 hari');
    expect(streak.longestStreak, 1);
  });

  test(
    'tanggal rusak dilewati, bukan menggagalkan seluruh statistik',
    () async {
      final String day = dateKey(today());
      for (final (String id, String value) in <(String, String)>[
        ('bad-1', ''),
        ('bad-2', 'not-a-date'),
        ('bad-3', '2026-13-45'),
        ('bad-4', '0000-00-00'),
        ('bad-5', '2026/11/29'),
        ('bad-6', '29-11-2026'),
      ]) {
        await db.insert('reviews', <String, Object?>{
          'id': id,
          'card_id': 'card-stats-worst',
          'deck_id': 'deck-stats-worst',
          'user_id': 'default-user',
          'review_date': value,
          'review_datetime': DateTime.now().toIso8601String(),
          'review_datetime_unix': 0,
          'score': 3,
          'score_label': 'test',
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
        id: 'review-valid-today',
        cardId: 'card-stats-worst',
        deckId: 'deck-stats-worst',
        score: 3,
        reviewDate: day,
      );

      final DailyStreakResult streak = await repo(db).getDailyStreak();
      expect(streak.currentStreak, 1);
      expect(streak.longestStreak, 1);
    },
  );

  test('tanggal batas 0001 dan 9999 tidak memicu overflow/exception', () async {
    final String day = dateKey(today());
    await insertReview(
      db,
      id: 'review-min',
      cardId: 'card-stats-worst',
      deckId: 'deck-stats-worst',
      score: 3,
      reviewDate: '0001-01-01',
    );
    await insertReview(
      db,
      id: 'review-max',
      cardId: 'card-stats-worst',
      deckId: 'deck-stats-worst',
      score: 3,
      reviewDate: '9999-12-31',
    );
    await insertReview(
      db,
      id: 'review-today',
      cardId: 'card-stats-worst',
      deckId: 'deck-stats-worst',
      score: 3,
      reviewDate: day,
    );

    final DailyStreakResult streak = await repo(db).getDailyStreak();
    expect(streak.currentStreak, 1);
    expect(streak.longestStreak, 1);
    expect(streak.currentStreak.isNegative, isFalse);
  });

  test('riwayat kosong tidak menghasilkan NaN atau pembagian nol', () async {
    final RetentionRateResult retention = await repo(db).getRetentionRate();
    expect(retention.totalReviews, 0);
    expect(retention.retentionPercent, 0.0);
    expect(retention.retentionPercent.isNaN, isFalse);

    final List<DailyRetentionPoint> trend = await repo(db)
        .getRetentionTrend(lookbackDays: 30);
    expect(trend, isEmpty);

    final List<DailyStudyMinutes> minutes = await repo(db)
        .getDailyStudyMinutesTrend(lookbackDays: 30);
    expect(minutes, isEmpty);

    final DueCardsForecast forecast = await repo(db).getDueCardsForecast();
    expect(forecast.dueToday, 0);
    expect(forecast.dueIn30Days, 0);

    final DailyStreakResult streak = await repo(db).getDailyStreak();
    expect(streak.currentStreak, 0);
    expect(streak.longestStreak, 0);
  });

  test('retensi dengan ribuan baris tetap dalam 0..100 tanpa NaN', () async {
    await insertBatch(2400, (int i) => dateKey(today()));

    final RetentionRateResult retention = await repo(db).getRetentionRate();
    expect(retention.totalReviews, 2400);
    expect(retention.retentionPercent, 50.0);
    expect(retention.retentionPercent.isFinite, isTrue);
    expect(retention.retentionPercent, inInclusiveRange(0.0, 100.0));

    final List<DailyRetentionPoint> trend = await repo(db)
        .getRetentionTrend(lookbackDays: 30);
    expect(trend, hasLength(1));
    expect(trend.single.retentionPercent.isNaN, isFalse);
    expect(trend.single.totalReviews, 2400);
  });
}
