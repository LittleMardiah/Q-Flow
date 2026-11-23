import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/corpus/qflow_corpus.dart';
import 'package:q_flow/data/repositories/study_repository_impl.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/domain/services/vocabulary_quiz.dart';
import 'package:sqflite/sqflite.dart';

import '../widget/db_test_utils.dart';

double _p95(List<double> samples) {
  samples.sort();
  return samples[(0.95 * (samples.length - 1)).floor()];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Study stats is all-time with a bounded 500-row chart window', () async {
    final Database db = await openTestDatabase();
    final StudyRepositoryImpl repo = StudyRepositoryImpl(db);
    await repo.ensureSchema();

    const int totalRows = 5000;
    final DateTime now = DateTime.now();
    final Batch batch = db.batch();
    for (int i = 0; i < totalRows; i++) {
      final DateTime created = now.subtract(Duration(minutes: i));
      batch.insert('study_sessions', <String, Object?>{
        'id': 'scale-$i',
        'user_id': 'default-user',
        'kind': i.isEven ? 'vocabulary' : 'quran',
        'content_key': 'item-${i % 200}',
        'title': 'Item ${i % 200}',
        'score': (i % 3) + 1,
        'juz': null,
        'surah': i.isEven ? null : 'Al-Fatihah',
        'ayah': i.isEven ? null : 1,
        'created_at': created.toIso8601String(),
        'created_at_unix': created.millisecondsSinceEpoch ~/ 1000,
      });
    }
    final Stopwatch insertWatch = Stopwatch()..start();
    await batch.commit(noResult: true);
    insertWatch.stop();

    final List<double> statsSamples = <double>[];
    late StudyProgressStats stats;
    for (int i = 0; i < 7; i++) {
      final Stopwatch watch = Stopwatch()..start();
      stats = await repo.getStats();
      watch.stop();
      statsSamples.add(watch.elapsedMicroseconds / 1000);
    }
    final double statsP95 = _p95(statsSamples);

    final List<double> recentSamples = <double>[];
    for (int i = 0; i < 7; i++) {
      final Stopwatch watch = Stopwatch()..start();
      final List<StudySessionEntry> recent = await repo.getRecentSessions(
        limit: 8,
      );
      watch.stop();
      recentSamples.add(watch.elapsedMicroseconds / 1000);
      expect(recent, hasLength(8));
    }
    final double recentP95 = _p95(recentSamples);

    final int physicalRows =
        (await db.rawQuery('SELECT COUNT(*) AS c FROM study_sessions'))
                .first['c']!
            as int;

    debugPrint(
      'Study scale: $totalRows insert=${insertWatch.elapsedMilliseconds}ms, '
      'stats p95=${statsP95.toStringAsFixed(2)}ms '
      '(all-time=${stats.totalSessions}, chart=${stats.recentSessions.length}), '
      'recent8 p95=${recentP95.toStringAsFixed(2)}ms',
    );

    expect(physicalRows, totalRows);
    expect(stats.totalSessions, totalRows);
    expect(
      stats.veryStrong + stats.fairlyStrong + stats.notRemembered,
      totalRows,
    );
    expect(stats.activeDays, greaterThan(0));
    expect(stats.recentSessions, hasLength(500));
    expect(stats.weakItems.length, lessThanOrEqualTo(200));
    expect(statsP95, lessThan(500));
    expect(recentP95, lessThan(100));

    await db.close();
  });

  test('quiz generation from 200 vocabulary stays fast and bounded', () {
    final List<VocabularyItem> pool = QFlowCorpus.vocabulary;
    expect(pool, hasLength(200));

    final List<double> samples = <double>[];
    for (int i = 0; i < 200; i++) {
      final Stopwatch watch = Stopwatch()..start();
      final VocabularyQuizSession session = VocabularyQuizSession.build(
        targets: pool,
        pool: pool,
        random: Random(i),
      );
      watch.stop();
      samples.add(watch.elapsedMicroseconds / 1000);
      expect(session.total, 8);
      for (final VocabularyQuizQuestion question in session.questions) {
        expect(question.options, hasLength(4));
        expect(
          question.options.map((VocabularyItem item) => item.id).toSet(),
          hasLength(4),
        );
      }
    }
    final double p95 = _p95(samples);
    final double max = samples.last;
    debugPrint(
      'Vocabulary quiz scale: n=200 builds, p95=${p95.toStringAsFixed(2)}ms, '
      'max=${max.toStringAsFixed(2)}ms (200-word pool, 8 questions/build)',
    );
    expect(p95, lessThan(50));
  });
}
