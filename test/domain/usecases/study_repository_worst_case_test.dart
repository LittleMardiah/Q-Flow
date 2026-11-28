import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/study_repository_impl.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../widget/db_test_utils.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Database db;
  late StudyRepositoryImpl repo;

  setUp(() async {
    db = await openTestDatabase();
    repo = StudyRepositoryImpl(db);
  });

  tearDown(() async {
    await db.close();
  });

  test(
    'rejects unknown kinds and empty/oversized text before writing',
    () async {
      Future<void> rejected(Future<void> Function() action) async {
        await expectLater(action(), throwsArgumentError);
      }

      await rejected(
        () => repo.recordSession(
          kind: 'unknown',
          contentKey: '1:1',
          title: 'Al-Fatihah : 1',
          score: 3,
        ),
      );
      await rejected(
        () => repo.recordSession(
          kind: 'quran',
          contentKey: '   ',
          title: 'Al-Fatihah : 1',
          score: 3,
        ),
      );
      await rejected(
        () => repo.recordSession(
          kind: 'quran',
          contentKey: '1:1',
          title: '  ',
          score: 3,
        ),
      );
      await rejected(
        () => repo.recordSession(
          kind: 'quran',
          contentKey: 'k' * (StudyRepositoryImpl.maxContentKeyLength + 1),
          title: 'Al-Fatihah : 1',
          score: 3,
        ),
      );
      await rejected(
        () => repo.recordSession(
          kind: 'quran',
          contentKey: '1:1',
          title: 't' * (StudyRepositoryImpl.maxTitleLength + 1),
          score: 3,
        ),
      );
      await rejected(
        () => repo.recordSession(
          kind: 'quran',
          contentKey: '1:1',
          title: 'Al-Fatihah : 1',
          score: 3,
          juz: 31,
        ),
      );
      await rejected(
        () => repo.recordSession(
          kind: 'quran',
          contentKey: '1:1',
          title: 'Al-Fatihah : 1',
          score: 3,
          ayah: 0,
        ),
      );

      expect((await repo.getStats()).totalSessions, 0);
      expect(await repo.getSessionHistory(), isEmpty);
    },
  );

  test(
    'kinds, special text, and whitespace are normalized consistently',
    () async {
      final StudySessionEntry quran = await repo.recordSession(
        kind: ' quran ',
        contentKey: ' 1:1 ',
        title: ' Al-Fatihah : 1 ',
        score: 3,
        surah: ' Al-Fatihah ',
        ayah: 1,
        juz: 1,
      );
      final StudySessionEntry tajwid = await repo.recordSession(
        kind: 'tajwid',
        contentKey: 'tajwid:1:1',
        title: 'Mad Thabi’i · 1:1 — “panjang” & <dua harakat>',
        score: 1,
      );
      final StudySessionEntry vocab = await repo.recordSession(
        kind: 'vocabulary',
        contentKey: 'vocab:بِسْمِ',
        title: 'بِسْمِ اللَّهِ',
        score: 2,
      );

      expect(quran.kind, 'quran');
      expect(quran.contentKey, '1:1');
      expect(quran.title, 'Al-Fatihah : 1');
      expect(quran.surah, 'Al-Fatihah');
      expect(tajwid.kindLabel, 'Tajwid');
      expect(vocab.kindLabel, 'Vocabulary');
      expect(
        (await repo.getSessionHistory(kind: 'tajwid')).single.title,
        contains('Mad Thabi’i'),
      );
      expect(
        (await repo.getSessionHistory(kind: 'vocabulary')).single.title,
        'بِسْمِ اللَّهِ',
      );
    },
  );

  test(
    'same-second history ordering is deterministic and pages do not overlap',
    () async {
      await repo.ensureSchema();
      const int unix = 1764288000;
      for (final String id in <String>['a', 'b', 'c', 'd']) {
        await db.insert('study_sessions', <String, Object?>{
          'id': id,
          'user_id': 'default-user',
          'kind': 'quran',
          'content_key': '1:$id',
          'title': 'Ayat $id',
          'score': 3,
          'created_at': DateTime.fromMillisecondsSinceEpoch(unix * 1000)
              .toIso8601String(),
          'created_at_unix': unix,
        });
      }

      final List<String> first = (await repo.getSessionHistory(limit: 2))
          .map((StudySessionEntry entry) => entry.id)
          .toList();
      final List<String> second = (await repo.getSessionHistory(
        limit: 2,
        offset: 2,
      )).map((StudySessionEntry entry) => entry.id).toList();

      expect(first, <String>['d', 'c']);
      expect(second, <String>['b', 'a']);
      expect(first.toSet().intersection(second.toSet()), isEmpty);
      expect(
        (await repo.getRecentSessions(limit: 4)).map((e) => e.id),
        <String>['d', 'c', 'b', 'a'],
      );
    },
  );

  test('weak item at identical second uses the newest row', () async {
    await repo.ensureSchema();
    const int unix = 1764288100;
    final String created = DateTime.fromMillisecondsSinceEpoch(unix * 1000)
        .toIso8601String();
    for (final Map<String, Object?> row in <Map<String, Object?>>[
      <String, Object?>{
        'id': 'weak-old',
        'kind': 'quran',
        'content_key': '1:1',
        'title': 'Lama',
        'score': 1,
      },
      <String, Object?>{
        'id': 'strong-new',
        'kind': 'quran',
        'content_key': '1:1',
        'title': 'Baru',
        'score': 3,
      },
    ]) {
      await db.insert('study_sessions', <String, Object?>{
        ...row,
        'user_id': 'default-user',
        'created_at': created,
        'created_at_unix': unix,
      });
    }

    final StudyProgressStats stats = await repo.getStats();
    expect(stats.totalSessions, 2);
    expect(stats.weakItems, isEmpty, reason: 'evaluasi terbaru adalah skor 3');
  });

  test(
    'corrupt timestamp/score rows stay readable with a safe fallback',
    () async {
      await repo.ensureSchema();
      await db.insert('study_sessions', <String, Object?>{
        'id': 'corrupt-time',
        'user_id': 'default-user',
        'kind': 'tajwid',
        'content_key': 'tajwid:1:1',
        'title': 'Tajwid lama',
        'score': 9,
        'created_at': 'bukan-waktu',
        'created_at_unix': 1700000000,
      });

      final List<StudySessionEntry> history = await repo.getSessionHistory();
      expect(history, hasLength(1));
      expect(history.single.kindLabel, 'Tajwid');
      expect(history.single.score, 3);
      expect(
        history.single.createdAt.millisecondsSinceEpoch,
        1700000000 * 1000,
      );
      expect((await repo.getStats()).totalSessions, 1);
    },
  );

  test('rapid mixed-kind writes are all recorded once', () async {
    for (int i = 0; i < 30; i++) {
      await repo.recordSession(
        kind: <String>['quran', 'tajwid', 'vocabulary'][i % 3],
        contentKey: 'item-$i',
        title: 'Sesi $i',
        score: (i % 3) + 1,
      );
    }

    final List<StudySessionEntry> all = await repo.getSessionHistory(limit: 30);
    expect(all, hasLength(30));
    expect(
      all.map((StudySessionEntry entry) => entry.id).toSet(),
      hasLength(30),
    );
    expect(
      all.map((StudySessionEntry entry) => entry.contentKey).toSet(),
      hasLength(30),
    );
    expect((await repo.getSessionHistory(kind: 'tajwid')).length, 10);
    expect((await repo.getStats()).totalSessions, 30);
  });
}
