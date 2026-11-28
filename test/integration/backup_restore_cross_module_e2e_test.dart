import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/backup_repository_impl.dart';
import 'package:q_flow/data/repositories/quran_memorization_store.dart';
import 'package:q_flow/data/repositories/study_repository_impl.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../widget/db_test_utils.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Database db;
  late BackupRepositoryImpl backup;
  late StudyRepositoryImpl sessions;
  late QuranMemorizationStore memory;

  setUp(() async {
    db = await openTestDatabase();
    backup = BackupRepositoryImpl(db);
    sessions = StudyRepositoryImpl(db);
    memory = QuranMemorizationStore(db);
  });

  tearDown(() async {
    await db.close();
  });

  Future<String> seedBackupA() async {
    await insertDeck(db, id: 'deck-a', name: 'Deck A', totalCards: 0);
    await sessions.recordSession(
      kind: 'quran',
      contentKey: '1:1',
      title: 'A · Al-Fatihah : 1',
      score: 3,
    );
    await memory.setNote('1:1', 'catatan A');
    await memory.setFocused('1:1', true);
    return backup.exportBackupJson();
  }

  Future<String> seedBackupB() async {
    for (final String table in <String>[
      'decks',
      'study_sessions',
      'quran_memorization',
      'quran_verse_notes',
      'quran_focus_verses',
    ]) {
      await db.delete(table);
    }
    await insertDeck(db, id: 'deck-b', name: 'Deck B', totalCards: 0);
    await sessions.recordSession(
      kind: 'tajwid',
      contentKey: 'tajwid:1:1',
      title: 'B · Ghunnah',
      score: 1,
    );
    await sessions.recordSession(
      kind: 'vocabulary',
      contentKey: 'vocab-b',
      title: 'B · Belajar',
      score: 2,
    );
    await memory.setNote('1:2', 'catatan B');
    await memory.setFocused('1:2', true);
    return backup.exportBackupJson();
  }

  test('alternating rapid restores never mix cross-module state', () async {
    final String backupA = await seedBackupA();
    final String backupB = await seedBackupB();

    for (int cycle = 0; cycle < 8; cycle++) {
      final String target = cycle.isEven ? backupA : backupB;
      final bool expectA = cycle.isEven;
      await backup.restoreFromJson(target);

      expect((await db.query('decks')).map((r) => r['id']), <String>[
        expectA ? 'deck-a' : 'deck-b',
      ]);
      final List<StudySessionEntry> history = await sessions
          .getSessionHistory();
      expect(history, hasLength(expectA ? 1 : 2));
      expect(
        history.every((e) => e.title.startsWith(expectA ? 'A ·' : 'B ·')),
        isTrue,
      );
      expect(await memory.allNoteVerseIds(), <String>[expectA ? '1:1' : '1:2']);
      expect(await memory.allFocusVerseIds(), <String>[
        expectA ? '1:1' : '1:2',
      ]);
      final StudyProgressStats stats = await sessions.getStats();
      expect(stats.totalSessions, expectA ? 1 : 2);
      expect(stats.recentSessions, hasLength(expectA ? 1 : 2));
      expect(
        await sessions.getSessionHistory(kind: 'tajwid'),
        hasLength(expectA ? 0 : 1),
      );
    }
  });

  test('concurrent restore/export yields one atomic snapshot', () async {
    final String backupA = await seedBackupA();
    final String backupB = await seedBackupB();
    await backup.restoreFromJson(backupA);

    final List<Object?> results = await Future.wait<Object?>(<Future<Object?>>[
      backup.restoreFromJson(backupA),
      backup.restoreFromJson(backupB),
      backup.exportBackupJson(),
    ]);
    final String exported = results.last! as String;
    final Map<String, dynamic> payload =
        jsonDecode(exported) as Map<String, dynamic>;
    final Map<String, dynamic> data = payload['data'] as Map<String, dynamic>;
    final List<dynamic> exportedSessions =
        data['study_sessions'] as List<dynamic>;
    final List<dynamic> exportedDecks = data['decks'] as List<dynamic>;

    // Snapshot harus salah satu backup utuh, bukan campuran A/B.
    final bool snapshotA =
        exportedDecks.length == 1 &&
        (exportedDecks.single as Map<String, dynamic>)['id'] == 'deck-a';
    final bool snapshotB =
        exportedDecks.length == 1 &&
        (exportedDecks.single as Map<String, dynamic>)['id'] == 'deck-b';
    expect(snapshotA || snapshotB, isTrue);
    expect(exportedSessions, hasLength(snapshotA ? 1 : 2));
    expect(
      (data['quran_verse_notes'] as List<dynamic>).single,
      containsPair('verse_id', snapshotA ? '1:1' : '1:2'),
    );

    final List<StudySessionEntry> live = await sessions.getSessionHistory();
    expect(live.map((e) => e.id).toSet(), hasLength(exportedSessions.length));
    expect(
      live.every((e) => e.title.startsWith(snapshotA ? 'A ·' : 'B ·')),
      isTrue,
    );
    expect(
      (await db.query('decks')).single['id'],
      snapshotA ? 'deck-a' : 'deck-b',
    );
  });
}
