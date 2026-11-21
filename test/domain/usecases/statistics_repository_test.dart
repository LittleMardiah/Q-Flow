import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/statistics_repository_impl.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Database db;
  late StatisticsRepositoryImpl repo;
  int reviewSeq = 0;

  setUp(() async {
    db = await databaseFactoryFfi.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(version: 1),
    );

    await db.execute('''
      CREATE TABLE cards (
        id TEXT PRIMARY KEY,
        deck_id TEXT,
        next_review_at_unix INTEGER,
        frozen_until_unix INTEGER,
        frozen_until TEXT,
        frozen_reason TEXT,
        is_suspended INTEGER DEFAULT 0,
        is_buried INTEGER DEFAULT 0,
        is_deleted INTEGER DEFAULT 0,
        created_at TEXT,
        updated_at TEXT,
        created_at_unix INTEGER,
        updated_at_unix INTEGER,
        id_sync_status TEXT DEFAULT 'local'
      )
    ''');
    await db.execute('''
      CREATE TABLE decks (
        id TEXT PRIMARY KEY,
        user_id TEXT,
        name TEXT,
        is_deleted INTEGER DEFAULT 0,
        created_at TEXT,
        updated_at TEXT,
        created_at_unix INTEGER,
        updated_at_unix INTEGER,
        id_sync_status TEXT DEFAULT 'local'
      )
    ''');
    await db.execute('''
      CREATE TABLE reviews (
        id TEXT PRIMARY KEY,
        card_id TEXT,
        deck_id TEXT,
        user_id TEXT,
        score INTEGER,
        review_date TEXT,
        review_datetime TEXT,
        review_datetime_unix INTEGER,
        time_taken_ms INTEGER,
        created_at TEXT,
        updated_at TEXT,
        created_at_unix INTEGER,
        updated_at_unix INTEGER,
        id_sync_status TEXT DEFAULT 'local',
        is_deleted INTEGER DEFAULT 0
      )
    ''');

    await db.insert('decks', {
      'id': 'deck-1',
      'user_id': 'default-user',
      'name': 'Test Deck',
    });

    repo = StatisticsRepositoryImpl(db);
  });

  tearDown(() async {
    await db.close();
  });

  DateTime daysAgo(int days) => DateTime.now().subtract(Duration(days: days));

  int toUnix(DateTime dt) => dt.millisecondsSinceEpoch ~/ 1000;

  String dateStr(DateTime dt) =>
      '${dt.year.toString().padLeft(4, '0')}-'
      '${dt.month.toString().padLeft(2, '0')}-'
      '${dt.day.toString().padLeft(2, '0')}';

  Future<void> insertReview({
    required int score,
    required DateTime reviewDate,
    int timeTakenMs = 5000,
  }) async {
    reviewSeq++;
    await db.insert('reviews', {
      'id': 'rev-$reviewSeq',
      'card_id': 'card-1',
      'deck_id': 'deck-1',
      'user_id': 'default-user',
      'score': score,
      'review_date': dateStr(reviewDate),
      'review_datetime': reviewDate.toIso8601String(),
      'review_datetime_unix': toUnix(reviewDate),
      'time_taken_ms': timeTakenMs,
    });
  }

  // ─── retention_rate ────────────────────────────────────────────────────

  group('getRetentionRate', () {
    test('10 passing + 5 failing reviews -> 66.7%', () async {
      for (int i = 0; i < 10; i++) {
        await insertReview(score: 4, reviewDate: daysAgo(1));
      }
      for (int i = 0; i < 5; i++) {
        await insertReview(score: 2, reviewDate: daysAgo(1));
      }

      final result = await repo.getRetentionRate();
      expect(result.totalReviews, 15);
      expect(result.successfulReviews, 10);
      expect(result.retentionPercent, closeTo(66.7, 0.2));
    });

    test('empty dataset -> 0%', () async {
      final result = await repo.getRetentionRate();
      expect(result.totalReviews, 0);
      expect(result.successfulReviews, 0);
      expect(result.retentionPercent, 0.0);
    });

    test('score == 3 counts as successful (q >= 3)', () async {
      await insertReview(score: 3, reviewDate: daysAgo(1));
      await insertReview(score: 3, reviewDate: daysAgo(1));

      final result = await repo.getRetentionRate();
      expect(result.successfulReviews, 2);
      expect(result.totalReviews, 2);
      expect(result.retentionPercent, 100.0);
    });

    test('only old reviews excluded from lookback', () async {
      for (int i = 0; i < 5; i++) {
        await insertReview(score: 5, reviewDate: daysAgo(1));
      }
      await insertReview(score: 1, reviewDate: daysAgo(60));

      final result = await repo.getRetentionRate(lookbackDays: 30);
      expect(result.totalReviews, 5);
      expect(result.successfulReviews, 5);
    });
  });

  // ─── ease_factor_breakdown ─────────────────────────────────────────────

  group('getEaseFactorBreakdown', () {
    test('5 easy (q=5), 3 normal (q=3), 2 hard (q=1)', () async {
      for (int i = 0; i < 5; i++) {
        await insertReview(score: 5, reviewDate: daysAgo(1));
      }
      for (int i = 0; i < 3; i++) {
        await insertReview(score: 3, reviewDate: daysAgo(1));
      }
      for (int i = 0; i < 2; i++) {
        await insertReview(score: 1, reviewDate: daysAgo(1));
      }

      final result = await repo.getEaseFactorBreakdown();
      expect(result.easy, 5);
      expect(result.normal, 3);
      expect(result.hard, 2);
    });

    test('empty dataset -> all zero', () async {
      final result = await repo.getEaseFactorBreakdown();
      expect(result.easy, 0);
      expect(result.normal, 0);
      expect(result.hard, 0);
    });

    test('q=4 counts as easy', () async {
      await insertReview(score: 4, reviewDate: daysAgo(1));
      final result = await repo.getEaseFactorBreakdown();
      expect(result.easy, 1);
      expect(result.normal, 0);
      expect(result.hard, 0);
    });

    test('q=0 and q=2 count as hard', () async {
      await insertReview(score: 0, reviewDate: daysAgo(1));
      await insertReview(score: 2, reviewDate: daysAgo(1));
      final result = await repo.getEaseFactorBreakdown();
      expect(result.hard, 2);
    });
  });

  // ─── daily_streak ──────────────────────────────────────────────────────

  group('getDailyStreak', () {
    test('consecutive 3 days -> streak 3', () async {
      await insertReview(score: 4, reviewDate: DateTime.now());
      await insertReview(
        score: 4,
        reviewDate: DateTime.now().subtract(const Duration(days: 1)),
      );
      await insertReview(
        score: 4,
        reviewDate: DateTime.now().subtract(const Duration(days: 2)),
      );

      final result = await repo.getDailyStreak();
      expect(result.currentStreak, greaterThanOrEqualTo(3));
    });

    test('gap [day1, day2, day4, day5] -> current streak 2', () async {
      final now = DateTime.now();
      await insertReview(score: 4, reviewDate: now);
      await insertReview(
        score: 4,
        reviewDate: now.subtract(const Duration(days: 1)),
      );
      await insertReview(
        score: 4,
        reviewDate: now.subtract(const Duration(days: 3)),
      );
      await insertReview(
        score: 4,
        reviewDate: now.subtract(const Duration(days: 4)),
      );

      final result = await repo.getDailyStreak();
      expect(result.currentStreak, 2);
    });

    test('no reviews -> streak 0', () async {
      final result = await repo.getDailyStreak();
      expect(result.currentStreak, 0);
      expect(result.longestStreak, 0);
    });
  });

  // ─── due_cards_forecast ────────────────────────────────────────────────

  group('getDueCardsForecast', () {
    test('cards due today, 7d, 14d, 30d', () async {
      final nowUnix = DateTime.now().millisecondsSinceEpoch ~/ 1000;

      await db.insert('cards', {
        'id': 'c-due-today',
        'deck_id': 'deck-1',
        'next_review_at_unix': nowUnix - 100,
      });
      await db.insert('cards', {
        'id': 'c-due-7d',
        'deck_id': 'deck-1',
        'next_review_at_unix': nowUnix + (5 * 86400),
      });
      await db.insert('cards', {
        'id': 'c-due-14d',
        'deck_id': 'deck-1',
        'next_review_at_unix': nowUnix + (12 * 86400),
      });
      await db.insert('cards', {
        'id': 'c-due-30d',
        'deck_id': 'deck-1',
        'next_review_at_unix': nowUnix + (25 * 86400),
      });

      final forecast = await repo.getDueCardsForecast();
      expect(forecast.dueToday, greaterThanOrEqualTo(1));
      expect(forecast.dueIn7Days, greaterThanOrEqualTo(2));
      expect(forecast.dueIn14Days, greaterThanOrEqualTo(3));
      expect(forecast.dueIn30Days, 4);
    });

    test('frozen cards excluded from forecast', () async {
      final nowUnix = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      final futureUnix = nowUnix + (365 * 86400);

      await db.insert('cards', {
        'id': 'c-frozen',
        'deck_id': 'deck-1',
        'next_review_at_unix': nowUnix - 100,
        'frozen_until_unix': futureUnix,
      });

      final forecast = await repo.getDueCardsForecast();
      expect(forecast.dueToday, 0);
    });

    test(
      'suspended cards and soft-deleted decks excluded from forecast',
      () async {
        final nowUnix = DateTime.now().millisecondsSinceEpoch ~/ 1000;

        await db.insert('cards', {
          'id': 'c-suspended',
          'deck_id': 'deck-1',
          'next_review_at_unix': nowUnix - 100,
          'is_suspended': 1,
        });
        await db.insert('decks', {
          'id': 'deck-deleted',
          'user_id': 'default-user',
          'name': 'Deleted Deck',
          'is_deleted': 1,
        });
        await db.insert('cards', {
          'id': 'c-in-deleted-deck',
          'deck_id': 'deck-deleted',
          'next_review_at_unix': nowUnix - 100,
        });
        await db.insert('cards', {
          'id': 'c-soft-deleted',
          'deck_id': 'deck-1',
          'next_review_at_unix': nowUnix - 100,
          'is_deleted': 1,
        });

        final forecast = await repo.getDueCardsForecast();
        expect(forecast.dueToday, 0);
      },
    );
  });

  // ─── daily_study_minutes_trend ─────────────────────────────────────────

  group('getDailyStudyMinutesTrend', () {
    test('sums time_taken_ms per day', () async {
      final now = DateTime.now();
      await insertReview(score: 4, reviewDate: now, timeTakenMs: 60000);
      await insertReview(score: 3, reviewDate: now, timeTakenMs: 30000);

      final trend = await repo.getDailyStudyMinutesTrend(lookbackDays: 1);
      expect(trend.length, 1);
      expect(trend.first.studyMinutes, closeTo(1.5, 0.1));
    });

    test('empty dataset -> empty list', () async {
      final trend = await repo.getDailyStudyMinutesTrend();
      expect(trend, isEmpty);
    });
  });

  // ─── retention_trend ──────────────────────────────────────────────────

  group('getRetentionTrend', () {
    test('per-day retention computed and sorted ASC', () async {
      final now = DateTime.now();
      await insertReview(score: 4, reviewDate: now);
      await insertReview(score: 2, reviewDate: now);
      await insertReview(
        score: 5,
        reviewDate: now.subtract(const Duration(days: 1)),
      );

      final trend = await repo.getRetentionTrend(lookbackDays: 2);
      expect(trend.length, 2);
      expect(trend.first.date.compareTo(trend.last.date), lessThan(0));
      expect(trend.first.successfulReviews, 1);
      expect(trend.first.totalReviews, 1);
      expect(trend.first.retentionPercent, 100.0);
      expect(trend.last.successfulReviews, 1);
      expect(trend.last.totalReviews, 2);
      expect(trend.last.retentionPercent, closeTo(50.0, 0.2));
    });

    test('old reviews excluded from lookback', () async {
      await insertReview(score: 4, reviewDate: daysAgo(1));
      await insertReview(score: 1, reviewDate: daysAgo(60));

      final trend = await repo.getRetentionTrend(lookbackDays: 30);
      expect(trend.length, 1);
      expect(trend.first.retentionPercent, 100.0);
    });

    test('empty dataset -> empty list', () async {
      final trend = await repo.getRetentionTrend();
      expect(trend, isEmpty);
    });
  });
}
