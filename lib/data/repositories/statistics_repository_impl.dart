import 'package:sqflite/sqflite.dart';

class RetentionRateResult {
  final int successfulReviews;
  final int totalReviews;
  final double retentionPercent;

  const RetentionRateResult({
    required this.successfulReviews,
    required this.totalReviews,
    required this.retentionPercent,
  });
}

class EaseFactorBreakdown {
  final int easy;
  final int normal;
  final int hard;

  const EaseFactorBreakdown({
    required this.easy,
    required this.normal,
    required this.hard,
  });
}

class DailyStreakResult {
  final int currentStreak;
  final int longestStreak;

  const DailyStreakResult({
    required this.currentStreak,
    required this.longestStreak,
  });
}

class DueCardsForecast {
  final int dueToday;
  final int dueIn7Days;
  final int dueIn14Days;
  final int dueIn30Days;

  const DueCardsForecast({
    required this.dueToday,
    required this.dueIn7Days,
    required this.dueIn14Days,
    required this.dueIn30Days,
  });
}

class DailyStudyMinutes {
  final String date;
  final double studyMinutes;

  const DailyStudyMinutes({
    required this.date,
    required this.studyMinutes,
  });
}

class DailyRetentionPoint {
  final String date;
  final int successfulReviews;
  final int totalReviews;
  final double retentionPercent;

  const DailyRetentionPoint({
    required this.date,
    required this.successfulReviews,
    required this.totalReviews,
    required this.retentionPercent,
  });
}

class StatisticsRepositoryImpl {
  final Database _db;

  const StatisticsRepositoryImpl(this._db);

  Future<RetentionRateResult> getRetentionRate({
    String userId = 'default-user',
    int lookbackDays = 30,
  }) async {
    final nowUnix = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final sinceUnix = nowUnix - (lookbackDays * 86400);

    final rows = await _db.rawQuery(
      '''
      SELECT
        COUNT(CASE WHEN score >= 3 THEN 1 END) AS successful_reviews,
        COUNT(*) AS total_reviews
      FROM reviews
      WHERE user_id = ? AND review_datetime_unix >= ?
      ''',
      [userId, sinceUnix],
    );

    if (rows.isEmpty) {
      return const RetentionRateResult(
        successfulReviews: 0,
        totalReviews: 0,
        retentionPercent: 0.0,
      );
    }

    final total = rows.first['total_reviews'] as int? ?? 0;
    final successful = rows.first['successful_reviews'] as int? ?? 0;
    final percent = total > 0 ? (successful * 100.0) / total : 0.0;

    return RetentionRateResult(
      successfulReviews: successful,
      totalReviews: total,
      retentionPercent: double.parse(percent.toStringAsFixed(1)),
    );
  }

  Future<EaseFactorBreakdown> getEaseFactorBreakdown({
    String userId = 'default-user',
    int lookbackDays = 30,
  }) async {
    final nowUnix = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final sinceUnix = nowUnix - (lookbackDays * 86400);

    final rows = await _db.rawQuery(
      '''
      SELECT score FROM reviews
      WHERE user_id = ? AND review_datetime_unix >= ?
      ''',
      [userId, sinceUnix],
    );

    int easy = 0;
    int normal = 0;
    int hard = 0;

    for (final row in rows) {
      final score = row['score'] as int? ?? 0;
      if (score >= 4) {
        easy++;
      } else if (score == 3) {
        normal++;
      } else {
        hard++;
      }
    }

    return EaseFactorBreakdown(easy: easy, normal: normal, hard: hard);
  }

  Future<DailyStreakResult> getDailyStreak({
    String userId = 'default-user',
  }) async {
    final rows = await _db.rawQuery(
      '''
      SELECT DISTINCT review_date
      FROM reviews
      WHERE user_id = ?
      ORDER BY review_date DESC
      ''',
      [userId],
    );

    if (rows.isEmpty) {
      return const DailyStreakResult(currentStreak: 0, longestStreak: 0);
    }

    final dates = rows.map((r) => r['review_date'] as String).toList();

    int currentStreak = _calculateConsecutiveStreak(dates);

    final allRows = await _db.rawQuery(
      '''
      SELECT DISTINCT review_date
      FROM reviews
      WHERE user_id = ?
      ORDER BY review_date ASC
      ''',
      [userId],
    );
    final allDates = allRows.map((r) => r['review_date'] as String).toList();
    int longestStreak = _calculateLongestStreak(allDates);

    if (longestStreak < currentStreak) {
      longestStreak = currentStreak;
    }

    return DailyStreakResult(
      currentStreak: currentStreak,
      longestStreak: longestStreak,
    );
  }

  Future<DueCardsForecast> getDueCardsForecast({
    String userId = 'default-user',
  }) async {
    final nowUnix = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final in7 = nowUnix + (7 * 86400);
    final in14 = nowUnix + (14 * 86400);
    final in30 = nowUnix + (30 * 86400);

    final dueToday = await _countDueCards(userId, nowUnix);
    final dueIn7Days = await _countDueCards(userId, in7);
    final dueIn14Days = await _countDueCards(userId, in14);
    final dueIn30Days = await _countDueCards(userId, in30);

    return DueCardsForecast(
      dueToday: dueToday,
      dueIn7Days: dueIn7Days,
      dueIn14Days: dueIn14Days,
      dueIn30Days: dueIn30Days,
    );
  }

  Future<List<DailyStudyMinutes>> getDailyStudyMinutesTrend({
    String userId = 'default-user',
    int lookbackDays = 30,
  }) async {
    final nowUnix = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final sinceUnix = nowUnix - (lookbackDays * 86400);

    final rows = await _db.rawQuery(
      '''
      SELECT
        review_date,
        SUM(COALESCE(time_taken_ms, 0)) AS total_ms
      FROM reviews
      WHERE user_id = ? AND review_datetime_unix >= ?
      GROUP BY review_date
      ORDER BY review_date ASC
      ''',
      [userId, sinceUnix],
    );

    return rows.map((row) {
      final totalMs = row['total_ms'] as int? ?? 0;
      final minutes = totalMs / 60000.0;
      return DailyStudyMinutes(
        date: row['review_date'] as String,
        studyMinutes: double.parse(minutes.toStringAsFixed(1)),
      );
    }).toList();
  }

  Future<List<DailyRetentionPoint>> getRetentionTrend({
    String userId = 'default-user',
    int lookbackDays = 30,
  }) async {
    final nowUnix = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final sinceUnix = nowUnix - (lookbackDays * 86400);

    final rows = await _db.rawQuery(
      '''
      SELECT
        review_date,
        COUNT(CASE WHEN score >= 3 THEN 1 END) AS successful_reviews,
        COUNT(*) AS total_reviews
      FROM reviews
      WHERE user_id = ? AND review_datetime_unix >= ?
      GROUP BY review_date
      ORDER BY review_date ASC
      ''',
      [userId, sinceUnix],
    );

    return rows.map((row) {
      final total = row['total_reviews'] as int? ?? 0;
      final successful = row['successful_reviews'] as int? ?? 0;
      final percent = total > 0 ? (successful * 100.0) / total : 0.0;
      return DailyRetentionPoint(
        date: row['review_date'] as String,
        successfulReviews: successful,
        totalReviews: total,
        retentionPercent: double.parse(percent.toStringAsFixed(1)),
      );
    }).toList();
  }

  Future<int> _countDueCards(String userId, int untilUnix) async {
    final rows = await _db.rawQuery(
      '''
      SELECT COUNT(*) AS cnt FROM cards c
      JOIN decks d ON c.deck_id = d.id
      WHERE d.user_id = ?
        AND d.is_deleted = 0
        AND c.is_deleted = 0
        AND c.is_suspended = 0
        AND c.is_buried = 0
        AND c.next_review_at_unix IS NOT NULL
        AND c.next_review_at_unix <= ?
        AND (c.frozen_until_unix IS NULL OR c.frozen_until_unix <= ?)
      ''',
      [userId, untilUnix, untilUnix],
    );
    return rows.isNotEmpty ? (rows.first['cnt'] as int? ?? 0) : 0;
  }

  int _calculateConsecutiveStreak(List<String> datesDesc) {
    if (datesDesc.isEmpty) return 0;

    final today = _todayString();
    if (datesDesc.first != today) {
      final yesterday = _dateString(
        DateTime.now().subtract(const Duration(days: 1)),
      );
      if (datesDesc.first != yesterday) return 0;
    }

    int streak = 1;
    DateTime? prev = _parseDate(datesDesc.first);

    for (int i = 1; i < datesDesc.length; i++) {
      final next = _parseDate(datesDesc[i]);
      if (prev == null || next == null) break;

      final diff = prev.difference(next).inDays;
      if (diff == 1) {
        streak++;
        prev = next;
      } else {
        break;
      }
    }

    return streak;
  }

  int _calculateLongestStreak(List<String> datesAsc) {
    if (datesAsc.isEmpty) return 0;

    int longest = 1;
    int current = 1;
    DateTime? prev = _parseDate(datesAsc.first);

    for (int i = 1; i < datesAsc.length; i++) {
      final currentDate = _parseDate(datesAsc[i]);
      if (prev == null || currentDate == null) {
        prev = currentDate;
        current = 1;
        continue;
      }

      final diff = currentDate.difference(prev).inDays;
      if (diff == 1) {
        current++;
      } else if (diff > 1) {
        if (current > longest) longest = current;
        current = 1;
      }
      prev = currentDate;
    }

    if (current > longest) longest = current;
    return longest;
  }

  String _todayString() => _dateString(DateTime.now());

  String _dateString(DateTime dt) {
    return '${dt.year.toString().padLeft(4, '0')}-'
        '${dt.month.toString().padLeft(2, '0')}-'
        '${dt.day.toString().padLeft(2, '0')}';
  }

  DateTime? _parseDate(String dateStr) {
    try {
      return DateTime.parse(dateStr);
    } catch (_) {
      return null;
    }
  }
}
