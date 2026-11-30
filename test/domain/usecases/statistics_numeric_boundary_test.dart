import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/review_repository_impl.dart';
import 'package:q_flow/data/repositories/statistics_repository_impl.dart';
import 'package:q_flow/domain/usecases/fsrs_calculator.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../widget/db_test_utils.dart';

/// Batas numerik statistik/FSRS: data legacy bertipe REAL/teks, lookback
/// ekstrem, dan input non-finite tidak boleh menghasilkan NaN/Infinity atau
/// exception yang menjatuhkan layar Stats/Review.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Database db;
  final StatisticsRepositoryImpl Function(Database) stats =
      StatisticsRepositoryImpl.new;

  String todayKey() {
    final DateTime now = DateTime.now();
    return '${now.year.toString().padLeft(4, '0')}-'
        '${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}';
  }

  setUp(() async {
    db = await openTestDatabase();
    await insertDeck(db, id: 'deck-num', name: 'Numeric', totalCards: 1);
    await insertCard(
      db,
      id: 'card-num',
      deckId: 'deck-num',
      frontText: 'الفجر',
      backText: 'fajar',
    );
  });

  tearDown(() async {
    await db.close();
  });

  Future<void> insertRawReview({
    required String id,
    required String reviewDate,
    required Object? score,
    required Object? timeTakenMs,
  }) async {
    final int now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    await db.insert('reviews', <String, Object?>{
      'id': id,
      'card_id': 'card-num',
      'deck_id': 'deck-num',
      'user_id': 'default-user',
      'review_date': reviewDate,
      'review_datetime': DateTime.now().toIso8601String(),
      'review_datetime_unix': now,
      'score': score,
      'score_label': 'legacy',
      'time_taken_ms': timeTakenMs,
      'id_sync_status': 'local',
      'created_at': DateTime.now().toIso8601String(),
      'updated_at': DateTime.now().toIso8601String(),
      'created_at_unix': now,
      'updated_at_unix': now,
      'is_deleted': 0,
    });
  }

  test(
    'REAL duration and score never throw or produce non-finite trends',
    () async {
      await insertRawReview(
        id: 'legacy-real',
        reviewDate: todayKey(),
        score: 4.5,
        timeTakenMs: 90000.5,
      );

      final List<DailyStudyMinutes> minutes = await stats(db)
          .getDailyStudyMinutesTrend();
      expect(minutes, hasLength(1));
      expect(minutes.single.studyMinutes.isFinite, isTrue);
      expect(minutes.single.studyMinutes, closeTo(1.5, 0.001));

      final List<DailyRetentionPoint> trend = await stats(db)
          .getRetentionTrend();
      expect(trend, hasLength(1));
      expect(trend.single.totalReviews, 1);
      expect(trend.single.retentionPercent.isFinite, isTrue);

      final EaseFactorBreakdown ease = await stats(db).getEaseFactorBreakdown();
      expect(ease.easy, 1);
      expect(ease.normal, 0);
      expect(ease.hard, 0);

      final RetentionRateResult retention = await stats(db).getRetentionRate();
      expect(retention.totalReviews, 1);
      expect(retention.retentionPercent.isFinite, isTrue);
    },
  );

  test('invalid review dates are skipped by the retention trend', () async {
    await insertRawReview(
      id: 'invalid-date',
      reviewDate: 'bukan-tanggal',
      score: 4,
      timeTakenMs: 1000,
    );
    await insertRawReview(
      id: 'valid-date',
      reviewDate: todayKey(),
      score: 2,
      timeTakenMs: 1000,
    );

    final List<DailyRetentionPoint> trend = await stats(db).getRetentionTrend();
    expect(trend, hasLength(1));
    expect(trend.single.date, todayKey());
    expect(trend.single.totalReviews, 1);
  });

  test(
    'extreme lookback stays finite and never exceeds SQLite int64',
    () async {
      await insertRawReview(
        id: 'now-review',
        reviewDate: todayKey(),
        score: 3,
        timeTakenMs: 0,
      );

      for (final int lookback in <int>[1 << 62, -30, 0]) {
        final RetentionRateResult retention = await stats(db)
            .getRetentionRate(lookbackDays: lookback);
        expect(retention.retentionPercent.isFinite, isTrue);
        expect(retention.retentionPercent, inInclusiveRange(0.0, 100.0));

        final List<DailyRetentionPoint> trend = await stats(db)
            .getRetentionTrend(lookbackDays: lookback);
        for (final DailyRetentionPoint point in trend) {
          expect(point.retentionPercent.isFinite, isTrue);
        }
        final List<DailyStudyMinutes> minutes = await stats(db)
            .getDailyStudyMinutesTrend(lookbackDays: lookback);
        for (final DailyStudyMinutes point in minutes) {
          expect(point.studyMinutes.isFinite, isTrue);
        }
      }
    },
  );

  test('FSRS sanitizes NaN and Infinity inputs', () async {
    double stability = FSRSCalculator.calculateStability(
      double.nan,
      5,
      double.infinity,
      double.nan,
    );
    expect(stability.isFinite, isTrue);
    expect(stability, inInclusiveRange(1.0, 36500.0));

    stability = FSRSCalculator.calculateStability(
      double.infinity,
      3,
      double.nan,
      double.nan,
    );
    expect(stability.isFinite, isTrue);

    final double difficulty = FSRSCalculator.calculateDifficulty(double.nan, 4);
    expect(difficulty.isFinite, isTrue);
    expect(difficulty, inInclusiveRange(0.0, 1.0));

    final double retention = FSRSCalculator.calculateRetention(
      double.nan,
      double.infinity,
      double.nan,
    );
    expect(retention.isFinite, isTrue);
    expect(retention, inInclusiveRange(0.0, 1.0));

    final int interval = FSRSCalculator.calculateInterval(5, double.infinity);
    expect(interval, 1);
    final int nanInterval = FSRSCalculator.calculateInterval(5, double.nan);
    expect(nanInterval, 1);
  });

  test('submitReview survives legacy text FSRS columns', () async {
    await db.update(
      'cards',
      <String, Object?>{
        'fsrs_stability_days': 'rusak',
        'fsrs_difficulty': 'rusak',
        'fsrs_retention_prob': 'rusak',
        'fsrs_reps': 'rusak',
      },
      where: 'id = ?',
      whereArgs: <Object?>['card-num'],
    );

    final ReviewRepositoryImpl reviews = ReviewRepositoryImpl(db: db);
    final ReviewUpdateResult result = await reviews.submitReview(
      cardId: 'card-num',
      userScore: 4,
      textMatchResult: null,
    );

    expect(result.fsrsResult.newStability.isFinite, isTrue);
    expect(result.fsrsResult.newDifficulty.isFinite, isTrue);
    expect(result.fsrsResult.newRetention.isFinite, isTrue);
    expect(result.fsrsResult.newInterval, greaterThanOrEqualTo(1));

    final Map<String, Object?> card = (await db.query(
      'cards',
      where: 'id = ?',
      whereArgs: <Object?>['card-num'],
    )).single;
    expect((card['fsrs_stability_days'] as num).toDouble().isFinite, isTrue);
    expect((card['fsrs_difficulty'] as num).toDouble().isFinite, isTrue);

    final List<Map<String, Object?>> written = await db.query(
      'reviews',
      where: 'card_id = ?',
      whereArgs: <Object?>['card-num'],
    );
    expect(written, hasLength(1));
    expect((written.single['fsrs_stability_after'] as num).isFinite, isTrue);
  });
}
