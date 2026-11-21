import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/datasources/local/database_client.dart';
import 'package:q_flow/data/datasources/local/database_init.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../fixtures/test_data.dart';

/// Benchmark suite Phase 1 (Roadmap Hari 10).
///
/// Menjalankan 4 query kritis terhadap fixture + dataset sintetis pada
/// simulasi kontrol PRAGMA per device tier (T1/T2/T3), lalu mengukur
/// mean/p95/p99 latensi dan memastikan target roadmap terpenuhi.
///
/// Catatan: benchmark berjalan di host (bukan hardware asli), jadi latensi
/// absolut cenderung lebih rendah daripada perangkat riil. Hasil ini menjadi
/// baseline; verifikasi final di T3 eMMC tetap dilakukan manual (Day 10).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  const List<String> tiers = <String>['T1', 'T2', 'T3'];

  for (final String tier in tiers) {
    test('benchmark query latencies — tier $tier', () async {
      final Database db = await _openTierDatabase(tier);
      addTearDown(() => db.close());

      final Map<String, _BenchmarkQuery> results = await _runBenchmarks(db);

      _printReport(tier, results);

      for (final _BenchmarkQuery query in results.values) {
        expect(
          query.p95Ms,
          lessThanOrEqualTo(query.targetMs),
          reason:
              '${query.name} ($tier): p95=${query.p95Ms.toStringAsFixed(3)}ms'
              ' > target ${query.targetMs}ms',
        );
      }
    });
  }
}

/// Membuat database in-memory per tier: schema, PRAGMA per tier, index,
/// fixture seed, lalu synthetic workload (reviews, statistics, sync_queue).
Future<Database> _openTierDatabase(String tier) async {
  // singleInstance: false => setiap tier mendapat instance in-memory baru,
  // karena path ':memory:' dengan singleInstance default bisa dipakai ulang.
  final Database db = await databaseFactory.openDatabase(
    inMemoryDatabasePath,
    options: OpenDatabaseOptions(singleInstance: false),
  );

  final String schema = await rootBundle.loadString(
    'migrations/V001_initial_schema.sql',
  );
  await db.execute(schema);
  await db.execute('PRAGMA foreign_keys = ON');

  await DatabaseInit.createDefaultUser(db, tier);
  await DatabaseInit.createDefaultSettings(db);

  final DatabaseClient client = DatabaseClient(db);
  await client.createIndexes();

  try {
    await client.applyPragma(tier);
  } catch (error) {
    debugPrint(
      'Benchmark $tier: sebagian PRAGMA belum diterapkan ($error). '
      'Query tetap diukur.',
    );
  }

  await SeedDatabase.seedTestData(db);
  await _loadSyntheticWorkload(db);
  return db;
}

/// Dataset sintetis tambahan agar benchmark bermakna:
/// - 3.000 reviews tersebar di 225 cards (90 hari ke belakang)
/// - 30 baris statistics per hari (global)
/// - 200 baris sync_queue (pending/failed)
Future<void> _loadSyntheticWorkload(Database db) async {
  final int nowUnix = DateTime.now().millisecondsSinceEpoch ~/ 1000;
  final Batch batch = db.batch();

  for (int i = 0; i < 3000; i++) {
    final int globalIndex = (i % SeedDatabase.sampleCardCount) + 1;
    final String cardId = 'card-${globalIndex.toString().padLeft(3, '0')}';
    final String deckId = deckIdForCardGlobalIndex(globalIndex);

    final int reviewUnix = nowUnix - (i % 90) * 86400;
    final DateTime reviewDt = DateTime.fromMillisecondsSinceEpoch(
      reviewUnix * 1000,
    );
    final String reviewDate =
        '${reviewDt.year.toString().padLeft(4, '0')}-'
        '${reviewDt.month.toString().padLeft(2, '0')}-'
        '${reviewDt.day.toString().padLeft(2, '0')}';
    final int score = i % 6;

    batch.insert('reviews', <String, Object?>{
      'id': 'review-${(i + 1).toString().padLeft(4, '0')}',
      'card_id': cardId,
      'deck_id': deckId,
      'user_id': SeedDatabase.defaultUserId,
      'review_date': reviewDate,
      'review_datetime': reviewDt.toIso8601String(),
      'review_datetime_unix': reviewUnix,
      'score': score,
      'score_label': _scoreLabel(score),
      'review_type': 'normal',
      'time_taken_ms': 4000 + (i % 6000),
      'id_sync_status': 'local',
      'created_at': reviewDt.toIso8601String(),
      'updated_at': reviewDt.toIso8601String(),
      'created_at_unix': reviewUnix,
      'updated_at_unix': reviewUnix,
      'is_deleted': 0,
    });
  }

  for (int day = 0; day < 30; day++) {
    final int statsUnix = nowUnix - day * 86400;
    final DateTime statsDt = DateTime.fromMillisecondsSinceEpoch(
      statsUnix * 1000,
    );
    final String statsDate =
        '${statsDt.year.toString().padLeft(4, '0')}-'
        '${statsDt.month.toString().padLeft(2, '0')}-'
        '${statsDt.day.toString().padLeft(2, '0')}';

    batch.insert('statistics', <String, Object?>{
      'id': 'stat-${day.toString().padLeft(3, '0')}',
      'user_id': SeedDatabase.defaultUserId,
      'deck_id': null,
      'stats_date': statsDate,
      'stats_date_unix': statsUnix,
      'cards_reviewed': (day % 7) * 3,
      'cards_due': (day % 5) * 2,
      'cards_new': day % 9,
      'avg_score': 2.5 + (day % 4) * 0.5,
      'learning_time_seconds': day * 120,
      'retention_rate': 0.6 + (day % 4) * 0.1,
      'current_review_streak_days': day,
      'longest_review_streak_days': 15,
      'id_sync_status': 'local',
      'created_at': statsDt.toIso8601String(),
      'updated_at': statsDt.toIso8601String(),
      'created_at_unix': statsUnix,
      'updated_at_unix': statsUnix,
      'is_deleted': 0,
    });
  }

  for (int i = 0; i < 200; i++) {
    final int now = nowUnix;
    final int globalIndex = (i % SeedDatabase.sampleCardCount) + 1;
    final String cardId = 'card-${globalIndex.toString().padLeft(3, '0')}';

    batch.insert('sync_queue', <String, Object?>{
      'id': 'sync-${(i + 1).toString().padLeft(3, '0')}',
      'entity_type': 'cards',
      'entity_id': cardId,
      'operation': i % 3 == 0 ? 'create' : 'update',
      'payload': '{"entity_type":"cards","entity_id":"$cardId"}',
      'sync_status': i % 5 == 0 ? 'failed' : 'pending',
      'retry_count': i % 4,
      'created_at': DateTime.fromMillisecondsSinceEpoch(now * 1000)
          .toIso8601String(),
      'created_at_unix': now,
      'updated_at': DateTime.fromMillisecondsSinceEpoch(now * 1000)
          .toIso8601String(),
      'updated_at_unix': now,
    });
  }

  await batch.commit(noResult: true);
}

/// Menjalankan benchmark untuk 4 query roadmap terhadap [db].
Future<Map<String, _BenchmarkQuery>> _runBenchmarks(Database db) async {
  final int nowUnix = DateTime.now().millisecondsSinceEpoch ~/ 1000;

  final Map<String, _BenchmarkQuery> queries = <String, _BenchmarkQuery>{
    'dueCards': _BenchmarkQuery(
      name: 'Due cards query',
      iterations: 200,
      targetMs: 40.0,
    ),
    'statAgg': _BenchmarkQuery(
      name: 'Statistics aggregation',
      iterations: 100,
      targetMs: 100.0,
    ),
    'searchCards': _BenchmarkQuery(
      name: 'Search cards (LIKE)',
      iterations: 100,
      targetMs: 200.0,
    ),
    'syncFilter': _BenchmarkQuery(
      name: 'Sync queue filter',
      iterations: 200,
      targetMs: 5.0,
    ),
  };

  await _measure(
    queries['dueCards']!,
    () => db.rawQuery(
      'SELECT COUNT(*) FROM cards '
      'WHERE is_deleted = 0 AND is_new = 0 AND is_suspended = 0 '
      'AND next_review_at_unix IS NOT NULL AND next_review_at_unix <= ?',
      <Object?>[nowUnix],
    ),
  );

  await _measure(
    queries['statAgg']!,
    () => db.rawQuery(
      'SELECT review_date, COUNT(*) AS review_count, '
      'AVG(score) AS avg_score, '
      'SUM(CASE WHEN score >= 3 THEN 1 ELSE 0 END) * 1.0 / COUNT(*) '
      'AS retention_rate FROM reviews '
      'WHERE user_id = ? '
      'GROUP BY review_date ORDER BY review_date DESC LIMIT 30',
      <Object?>[SeedDatabase.defaultUserId],
    ),
  );

  await _measure(
    queries['searchCards']!,
    () => db.rawQuery(
      'SELECT COUNT(*) FROM cards '
      'WHERE is_deleted = 0 AND front_text LIKE ?',
      <Object?>['%a%'],
    ),
  );

  final List<Map<String, Object?>> pendingRows = await db.rawQuery(
    "SELECT COUNT(*) FROM sync_queue WHERE sync_status = 'pending'",
  );
  expect((pendingRows.first.values.first! as int), greaterThan(0));

  await _measure(
    queries['syncFilter']!,
    () => db.rawQuery(
      "SELECT COUNT(*) FROM sync_queue WHERE sync_status = 'pending'",
    ),
  );

  return queries;
}

Future<void> _measure(
  _BenchmarkQuery bench,
  Future<List<Map<String, Object?>>> Function() operation,
) async {
  await operation();

  for (int i = 0; i < bench.iterations; i++) {
    final Stopwatch stopwatch = Stopwatch()..start();
    await operation();
    stopwatch.stop();
    bench.samples.add(stopwatch.elapsedMicroseconds / 1000.0);
  }
}

void _printReport(String tier, Map<String, _BenchmarkQuery> queries) {
  final StringBuffer buffer = StringBuffer()
    ..writeln('=============================================================')
    ..writeln('Q-Flow Benchmark Report — Tier $tier (host baseline)')
    ..writeln('=============================================================')
    ..writeln(
      'Query                     |    n | target(p95) | mean(ms) | '
      'p95(ms) | p99(ms) | PASS?',
    )
    ..writeln(
      '--------------------------|------|-------------|----------|'
      '---------|---------|------',
    );

  for (final _BenchmarkQuery query in queries.values) {
    buffer.writeln(
      '${query.name.padRight(26)} | '
      '${query.iterations.toString().padLeft(4)} | '
      '${query.targetMs.toStringAsFixed(1).padLeft(9)}ms | '
      '${_number(query.meanMs)} | '
      '${_number(query.p95Ms)} | '
      '${_number(query.p99Ms)} | '
      '${query.passed ? 'PASS' : 'FAIL'}',
    );
  }

  final bool allPassed = queries.values.every((_BenchmarkQuery q) => q.passed);
  buffer.writeln(
    '---------------------------------------------'
    '-----------------------------',
  );
  buffer.writeln(
    allPassed ? 'ALL BENCHMARK TARGETS PASS [$tier]' : 'FAIL [$tier]',
  );
  buffer.writeln(
    'Catatan: latensi host (ffi SQLite) bukan simulasi eMMC/SoC riil; '
    'verifikasi T3 di perangkat tetap mandatori.',
  );

  debugPrint(buffer.toString());
}

String _number(double value) => value.toStringAsFixed(3).padLeft(8);

String _scoreLabel(int score) {
  switch (score) {
    case 5:
      return 'Easy';
    case 4:
    case 3:
      return 'Good';
    case 2:
      return 'Hard';
    case 1:
    case 0:
      return 'Again';
  }
  return 'Good';
}

/// Akumulator sampel waktu eksekusi sebuah query benchmark.
class _BenchmarkQuery {
  final String name;
  final int iterations;
  final double targetMs;
  final List<double> samples = <double>[];

  _BenchmarkQuery({
    required this.name,
    required this.iterations,
    required this.targetMs,
  });

  double get meanMs => samples.isEmpty
      ? 0.0
      : samples.reduce((double a, double b) => a + b) / samples.length;

  double get p95Ms => _percentile(0.95);
  double get p99Ms => _percentile(0.99);
  bool get passed => p95Ms <= targetMs;

  double _percentile(double p) {
    if (samples.isEmpty) {
      return 0.0;
    }
    final List<double> sorted = <double>[...samples]..sort();
    final int index = (p * (sorted.length - 1)).floor();
    return sorted[math.min(index, sorted.length - 1)];
  }
}
