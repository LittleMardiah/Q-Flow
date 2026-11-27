import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/corpus/qflow_corpus.dart';
import 'package:q_flow/data/repositories/deck_repository_impl.dart';
import 'package:q_flow/data/repositories/study_repository_impl.dart';
import 'package:sqflite/sqflite.dart';

import '../../widget/db_test_utils.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late dynamic db;
  late StudyRepositoryImpl repo;

  setUp(() async {
    db = await openTestDatabase();
    repo = StudyRepositoryImpl(db);
  });

  tearDown(() async {
    await db.close();
  });

  test(
    'records 3-level sessions and computes distribution/weak items',
    () async {
      await repo.recordSession(
        kind: 'quran',
        contentKey: 'fatihah-1',
        title: 'Al-Fatihah : 1',
        score: 3,
        surah: 'Al-Fatihah',
        ayah: 1,
      );
      await repo.recordSession(
        kind: 'quran',
        contentKey: 'fatihah-2',
        title: 'Al-Fatihah : 2',
        score: 2,
        surah: 'Al-Fatihah',
        ayah: 2,
      );
      await repo.recordSession(
        kind: 'quran',
        contentKey: 'fatihah-1',
        title: 'Al-Fatihah : 1',
        score: 1,
        surah: 'Al-Fatihah',
        ayah: 1,
      );
      await repo.recordSession(
        kind: 'vocabulary',
        contentKey: 'vocab-1',
        title: 'Belajar',
        score: 3,
      );

      final stats = await repo.getStats();

      expect(stats.totalSessions, 4);
      expect(stats.veryStrong, 2);
      expect(stats.fairlyStrong, 1);
      expect(stats.notRemembered, 1);
      expect(stats.activeDays, 1);
      expect(stats.percentOf(stats.veryStrong), 50);
      expect(stats.weakItems, hasLength(1));
      expect(stats.weakItems.single.title, 'Al-Fatihah : 1');
      expect(stats.weakItems.single.kind, 'quran');
      expect(stats.recentSessions.first.title, 'Belajar');
    },
  );

  test('stats keeps the full recent window for 7-day frequency', () async {
    final repo = StudyRepositoryImpl(db);
    for (int i = 0; i < 16; i++) {
      await repo.recordSession(
        kind: 'quran',
        contentKey: 'frequency-$i',
        title: 'Frequency $i',
        score: 3,
      );
    }

    final stats = await repo.getStats();
    expect(stats.totalSessions, 16);
    expect(stats.recentSessions, hasLength(16));
  });

  test(
    'lean stats decodes only the requested recent rows and skips weak items',
    () async {
      for (int i = 0; i < 5; i++) {
        await repo.recordSession(
          kind: 'quran',
          contentKey: 'lean-$i',
          title: 'Lean $i',
          score: i == 0 ? 1 : 3,
        );
      }

      final stats = await repo.getStats(
        recentLimit: 2,
        includeWeakItems: false,
      );

      expect(stats.totalSessions, 5);
      expect(stats.recentSessions, hasLength(2));
      expect(stats.recentSessions.map((session) => session.title), <String>[
        'Lean 4',
        'Lean 3',
      ]);
      expect(stats.weakItems, isEmpty);

      final full = await repo.getStats();
      expect(full.recentSessions, hasLength(5));
      expect(full.weakItems.single.contentKey, 'lean-0');
    },
  );

  test('recent limit is validated before querying', () async {
    await expectLater(repo.getStats(recentLimit: 0), throwsArgumentError);
    await expectLater(repo.getStats(recentLimit: 501), throwsArgumentError);
  });

  test('session history paginates and filters by kind', () async {
    await repo.recordSession(
      kind: 'quran',
      contentKey: '1:1',
      title: 'Al-Fatihah : 1',
      score: 3,
    );
    await repo.recordSession(
      kind: 'vocabulary',
      contentKey: 'vocab-1',
      title: 'Belajar',
      score: 1,
    );
    await repo.recordSession(
      kind: 'quran',
      contentKey: '1:2',
      title: 'Al-Fatihah : 2',
      score: 2,
    );
    await repo.recordSession(
      kind: 'vocabulary',
      contentKey: 'vocab-2',
      title: 'Masjid',
      score: 3,
    );

    final firstPage = await repo.getSessionHistory(limit: 2);
    expect(firstPage.map((session) => session.title), <String>[
      'Masjid',
      'Al-Fatihah : 2',
    ]);

    final secondPage = await repo.getSessionHistory(limit: 2, offset: 2);
    expect(secondPage.map((session) => session.title), <String>[
      'Belajar',
      'Al-Fatihah : 1',
    ]);

    final vocabulary = await repo.getSessionHistory(kind: 'vocabulary');
    expect(vocabulary, hasLength(2));
    expect(vocabulary.every((session) => session.kind == 'vocabulary'), isTrue);

    final quran = await repo.getSessionHistory(kind: 'quran', limit: 1);
    expect(quran.single.title, 'Al-Fatihah : 2');
  });

  test('session history validates limit and offset', () async {
    await expectLater(repo.getSessionHistory(limit: 0), throwsArgumentError);
    await expectLater(repo.getSessionHistory(limit: 201), throwsArgumentError);
    await expectLater(repo.getSessionHistory(offset: -1), throwsArgumentError);
  });

  test('recent sessions rejects negative and oversized limits', () async {
    await expectLater(repo.getRecentSessions(limit: 0), throwsArgumentError);
    await expectLater(repo.getRecentSessions(limit: -1), throwsArgumentError);
    await expectLater(repo.getRecentSessions(limit: 201), throwsArgumentError);
    await expectLater(repo.getRecentSessions(limit: 200), completes);
  });

  test(
    'all-time totals keep an old weak item outside the 500-row window',
    () async {
      await repo.ensureSchema();
      final Batch batch = db.batch();
      final DateTime now = DateTime.now();
      batch.insert('study_sessions', <String, Object?>{
        'id': 'old-weak',
        'user_id': 'default-user',
        'kind': 'vocabulary',
        'content_key': 'old-weak-key',
        'title': 'Kata Lama Lemah',
        'score': 1,
        'created_at': now
            .subtract(const Duration(minutes: 1000))
            .toIso8601String(),
        'created_at_unix':
            now
                .subtract(const Duration(minutes: 1000))
                .millisecondsSinceEpoch ~/
            1000,
      });
      for (int i = 0; i < 500; i++) {
        final DateTime created = now.subtract(Duration(minutes: i));
        batch.insert('study_sessions', <String, Object?>{
          'id': 'recent-$i',
          'user_id': 'default-user',
          'kind': 'quran',
          'content_key': 'recent-$i',
          'title': 'Ayat $i',
          'score': 3,
          'created_at': created.toIso8601String(),
          'created_at_unix': created.millisecondsSinceEpoch ~/ 1000,
        });
      }
      await batch.commit(noResult: true);

      final stats = await repo.getStats();

      expect(stats.totalSessions, 501);
      expect(stats.veryStrong, 500);
      expect(stats.notRemembered, 1);
      expect(stats.recentSessions, hasLength(500));
      expect(
        stats.recentSessions.any((session) => session.id == 'old-weak'),
        isFalse,
      );
      expect(stats.weakItems, hasLength(1));
      expect(stats.weakItems.single.contentKey, 'old-weak-key');
      expect(stats.weakItems.single.kind, 'vocabulary');
      expect(stats.weakItems.single.title, 'Kata Lama Lemah');
    },
  );

  test('invalid score is rejected without writing', () async {
    await expectLater(
      repo.recordSession(
        kind: 'quran',
        contentKey: 'fatihah-1',
        title: 'Al-Fatihah : 1',
        score: 0,
      ),
      throwsArgumentError,
    );
    final stats = await repo.getStats();
    expect(stats.totalSessions, 0);
  });

  test('Quran setup filters a surah by an inclusive ayah range', () {
    final verses = QFlowCorpus.versesFor(
      juz: 1,
      surah: 'Al-Fatihah',
      fromAyah: 2,
      toAyah: 4,
    );

    expect(verses.map((verse) => verse.ayah), <int>[2, 3, 4]);
  });

  test('creates an empty deck that is visible from the database', () async {
    final id = await DeckRepositoryImpl(db)
        .createDeck(name: '  Deck Baru  ', category: 'quran');

    final rows = await db.query(
      'decks',
      where: 'id = ?',
      whereArgs: <Object?>[id],
    );
    expect(rows, hasLength(1));
    expect(rows.single['name'], 'Deck Baru');
    expect(rows.single['category'], 'quran');
    expect(rows.single['total_cards'], 0);
    expect(rows.single['icon_emoji'], '📖');
  });

  test('verse-to-deck conversion is idempotent per verse', () async {
    final verse = QFlowCorpus.verseById('fatihah-1')!;
    final first = await repo.addVerseAsDeck(verse);
    final second = await repo.addVerseAsDeck(verse);

    expect(second.id, first.id);
    expect(first.name, 'Murojaah Al-Fatihah : 1');
    expect(await repo.getDecks(), hasLength(1));
  });
}
