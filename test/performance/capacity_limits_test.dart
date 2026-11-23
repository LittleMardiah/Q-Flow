import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/quran_corpus_repository.dart';
import 'package:q_flow/data/repositories/study_repository_impl.dart';
import 'package:sqflite/sqflite.dart';

import '../widget/db_test_utils.dart';

double _p95(List<double> samples) {
  samples.sort();
  return samples[(0.95 * (samples.length - 1)).floor()];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('20.000 study sessions stay under the all-time stats budget', () async {
    final Database db = await openTestDatabase();
    final StudyRepositoryImpl repo = StudyRepositoryImpl(db);
    await repo.ensureSchema();

    const int totalRows = 20000;
    final DateTime now = DateTime.now();
    final Batch batch = db.batch();
    for (int i = 0; i < totalRows; i++) {
      final DateTime created = now.subtract(Duration(minutes: i));
      batch.insert('study_sessions', <String, Object?>{
        'id': 'capacity-$i',
        'user_id': 'default-user',
        'kind': i.isEven ? 'vocabulary' : 'quran',
        'content_key': 'capacity-item-${i % 400}',
        'title': 'Item ${i % 400}',
        'score': (i % 3) + 1,
        'surah': i.isEven ? null : 'Al-Fatihah',
        'ayah': i.isEven ? null : 1,
        'created_at': created.toIso8601String(),
        'created_at_unix': created.millisecondsSinceEpoch ~/ 1000,
      });
    }
    await batch.commit(noResult: true);

    final List<double> samples = <double>[];
    late StudyProgressStats stats;
    for (int i = 0; i < 7; i++) {
      final Stopwatch watch = Stopwatch()..start();
      stats = await repo.getStats();
      watch.stop();
      samples.add(watch.elapsedMicroseconds / 1000);
    }
    final double p95 = _p95(samples);

    final List<double> homeSamples = <double>[];
    late StudyProgressStats homeStats;
    for (int i = 0; i < 7; i++) {
      final Stopwatch watch = Stopwatch()..start();
      homeStats = await repo.getStats(recentLimit: 3, includeWeakItems: false);
      watch.stop();
      homeSamples.add(watch.elapsedMicroseconds / 1000);
    }
    final double homeP95 = _p95(homeSamples);

    final List<double> historySamples = <double>[];
    late List<StudySessionEntry> historyPage;
    for (int i = 0; i < 7; i++) {
      final Stopwatch watch = Stopwatch()..start();
      historyPage = await repo.getSessionHistory(limit: 31);
      watch.stop();
      historySamples.add(watch.elapsedMicroseconds / 1000);
    }
    final double historyP95 = _p95(historySamples);

    debugPrint(
      'Capacity stats: $totalRows sessions, p95=${p95.toStringAsFixed(2)}ms, '
      'chart=${stats.recentSessions.length}, weak=${stats.weakItems.length}; '
      'home p95=${homeP95.toStringAsFixed(2)}ms, '
      'history31 p95=${historyP95.toStringAsFixed(2)}ms',
    );

    expect(stats.totalSessions, totalRows);
    expect(stats.recentSessions, hasLength(500));
    expect(stats.weakItems.length, lessThanOrEqualTo(400));
    expect(p95, lessThan(500));

    expect(homeStats.totalSessions, totalRows);
    expect(homeStats.recentSessions, hasLength(3));
    expect(homeStats.weakItems, isEmpty);
    expect(homeP95, lessThan(500));
    expect(historyPage, hasLength(31));
    expect(historyPage.first.id, 'capacity-0');
    expect(historyP95, lessThan(100));

    await db.close();
  });

  test('full-corpus search budget holds on 6.236 verses', () async {
    final Database db = await openTestDatabase();
    final QuranCorpusRepository corpus = QuranCorpusRepository(db: db);
    await corpus.initialize();
    expect(await corpus.totalVerses(), 6236);

    await corpus.searchPage('Allah', pageSize: 6);
    final List<double> samples = <double>[];
    late QuranSearchPage page;
    for (int i = 0; i < 7; i++) {
      final Stopwatch watch = Stopwatch()..start();
      page = await corpus.searchPage('Allah', pageSize: 6);
      watch.stop();
      samples.add(watch.elapsedMicroseconds / 1000);
    }
    final double p95 = _p95(samples);
    debugPrint(
      'Capacity search: 6236 verses, p95=${p95.toStringAsFixed(2)}ms, '
      'total=${page.total}',
    );

    expect(page.total, greaterThan(0));
    expect(page.verses, hasLength(6));
    expect(p95, lessThan(200));

    await db.close();
  });
}
