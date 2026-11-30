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

  const DailyStudyMinutes({required this.date, required this.studyMinutes});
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

  /// Batas lookback agar perkalian/binding Unix tidak melewati rentang int64
  /// SQLite saat UI/test mengirim nilai ekstrem.
  static int _safeLookback(int lookbackDays) => lookbackDays.clamp(0, 36500);

  Future<RetentionRateResult> getRetentionRate({
    String userId = 'default-user',
    int lookbackDays = 30,
  }) async {
    final nowUnix = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final sinceUnix = nowUnix - (_safeLookback(lookbackDays) * 86400);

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

    final int total = (rows.first['total_reviews'] as num?)?.toInt() ?? 0;
    final int successful =
        (rows.first['successful_reviews'] as num?)?.toInt() ?? 0;
    final double percent = total > 0 ? (successful * 100.0) / total : 0.0;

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
    final sinceUnix = nowUnix - (_safeLookback(lookbackDays) * 86400);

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
      // Skor legacy dapat tersimpan sebagai REAL/teks; cast `as int` akan
      // melempar dan menggagalkan seluruh histogram.
      final int score = (row['score'] as num?)?.toInt() ?? 0;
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
    // Baca sekali, normalisasi di Dart. Kolom review_date bisa berisi waktu,
    // nilai non-teks, atau teks rusak (mis. sisa migrasi/manual edit); dengan
    // normalisasi + filter, agregasi tetap deterministik dan tidak melempar
    // exception untuk ribuan baris sekalipun.
    final List<Map<String, Object?>> rows = await _db.rawQuery(
      'SELECT review_date FROM reviews WHERE user_id = ?',
      <Object?>[userId],
    );

    final DateTime today = _todayUtc();
    final Set<DateTime> days = <DateTime>{};
    for (final Map<String, Object?> row in rows) {
      final DateTime? day = _parseDateKey(row['review_date']);
      if (day == null) continue;
      // Tanggal di masa depan adalah data rusak; jangan menggeser streak
      // hari ini maupun membesarkan rekor.
      if (day.isAfter(today)) continue;
      days.add(day);
    }

    if (days.isEmpty) {
      return const DailyStreakResult(currentStreak: 0, longestStreak: 0);
    }

    final List<DateTime> sorted = days.toList()..sort();
    final int currentStreak = _countCurrentStreak(sorted, today);
    int longestStreak = _countLongestStreak(sorted);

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
    final sinceUnix = nowUnix - (_safeLookback(lookbackDays) * 86400);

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
      // SUM dapat kembali REAL pada data legacy (time_taken_ms REAL) sehingga
      // cast int langsung berisiko TypeError.
      final double totalMs = (row['total_ms'] as num?)?.toDouble() ?? 0.0;
      final double minutes = totalMs.isFinite && totalMs > 0
          ? totalMs / 60000.0
          : 0.0;
      return DailyStudyMinutes(
        date: row['review_date']?.toString() ?? '',
        studyMinutes: double.parse(
          (minutes.isFinite ? minutes : 0.0).toStringAsFixed(1),
        ),
      );
    }).toList();
  }

  Future<List<DailyRetentionPoint>> getRetentionTrend({
    String userId = 'default-user',
    int lookbackDays = 30,
  }) async {
    final nowUnix = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final sinceUnix = nowUnix - (_safeLookback(lookbackDays) * 86400);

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

    return rows
        .where((Map<String, Object?> row) {
          // Baris dengan tanggal rusak tidak boleh menjadi titik grafik tanpa
          // label; streak sudah melewatinya, trend harus konsisten.
          return _parseDateKey(row['review_date']) != null;
        })
        .map((row) {
          final int total = (row['total_reviews'] as num?)?.toInt() ?? 0;
          final int successful =
              (row['successful_reviews'] as num?)?.toInt() ?? 0;
          final double percent = total > 0 ? (successful * 100.0) / total : 0.0;
          return DailyRetentionPoint(
            date: row['review_date']?.toString() ?? '',
            successfulReviews: successful,
            totalReviews: total,
            retentionPercent: double.parse(
              (percent.isFinite ? percent : 0.0).toStringAsFixed(1),
            ),
          );
        })
        .toList();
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

  /// Hari ini (tanggal lokal, sesuai konvensi `review_date`) yang dinormalisasi
  /// ke UTC-date-only supaya selisih hari tidak terpengaruh DST.
  DateTime _todayUtc() {
    final DateTime now = DateTime.now();
    return DateTime.utc(now.year, now.month, now.day);
  }

  int _countCurrentStreak(List<DateTime> daysAsc, DateTime today) {
    if (daysAsc.isEmpty) return 0;

    final DateTime last = daysAsc.last;
    final DateTime yesterday = today.subtract(const Duration(days: 1));
    if (last != today && last != yesterday) {
      return 0;
    }

    int streak = 1;
    DateTime expected = last;
    for (int i = daysAsc.length - 2; i >= 0; i--) {
      final DateTime previous = daysAsc[i];
      expected = expected.subtract(const Duration(days: 1));
      if (previous == expected) {
        streak++;
      } else {
        break;
      }
    }
    return streak;
  }

  int _countLongestStreak(List<DateTime> daysAsc) {
    if (daysAsc.isEmpty) return 0;

    int longest = 1;
    int current = 1;
    for (int i = 1; i < daysAsc.length; i++) {
      final int diff = daysAsc[i].difference(daysAsc[i - 1]).inDays;
      if (diff == 1) {
        current++;
        if (current > longest) longest = current;
      } else if (diff > 1) {
        current = 1;
      }
      // diff == 0 tidak mungkin terjadi karena himpunan sudah unik per hari.
    }
    return longest;
  }

  /// Normalisasi nilai `review_date` menjadi tanggal UTC tanpa jam.
  ///
  /// Menerima `YYYY-MM-DD`, ISO-8601 dengan jam/zona, teks dengan spasi, dan
  /// epoch detik/milidetik. Nilai kosong/rusak/kontradiktif dikembalikan
  /// `null` agar baris dilewati, bukan menggagalkan seluruh statistik.
  DateTime? _parseDateKey(Object? raw) {
    if (raw is String) {
      final String text = raw.trim();
      // Ambil presisi tanggal di awal teks: "YYYY-MM-DD", diikuti jam/zona
      // atau spasi. Format lain (DD-MM-YYYY, YYYY/MM/DD) dianggap rusak.
      final RegExpMatch? match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})')
          .firstMatch(text);
      if (match == null) return null;
      final int year = int.parse(match.group(1)!);
      final int month = int.parse(match.group(2)!);
      final int day = int.parse(match.group(3)!);
      if (year < 1 || month < 1 || month > 12 || day < 1 || day > 31) {
        return null;
      }
      final DateTime parsed = DateTime.utc(year, month, day);
      // Tolak tanggal yang meluap (mis. 2026-02-30 -> 2 Maret).
      if (parsed.year != year || parsed.month != month || parsed.day != day) {
        return null;
      }
      return parsed;
    }
    if (raw is num) {
      final int value = raw.toInt();
      if (value <= 0) return null;
      // Heuristik satuan: nilai >= 1e11 dianggap milidetik, selain itu detik.
      final DateTime parsed = DateTime.fromMillisecondsSinceEpoch(
        value >= 100000000000 ? value : value * 1000,
        isUtc: true,
      );
      if (parsed.year < 1 || parsed.year > 9999) return null;
      return DateTime.utc(parsed.year, parsed.month, parsed.day);
    }
    return null;
  }
}
