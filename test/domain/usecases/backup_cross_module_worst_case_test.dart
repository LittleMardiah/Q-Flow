import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/backup_repository_impl.dart';
import 'package:q_flow/data/repositories/quran_memorization_store.dart';
import 'package:q_flow/data/repositories/study_repository_impl.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../widget/db_test_utils.dart';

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
    await insertDeck(db, id: 'deck-live', name: 'Live Deck', totalCards: 0);
    await sessions.recordSession(
      kind: 'quran',
      contentKey: '1:1',
      title: 'Al-Fatihah : 1',
      score: 3,
    );
    await sessions.recordSession(
      kind: 'tajwid',
      contentKey: 'tajwid:1:1',
      title: 'Al-Fatihah : 1 · Ghunnah',
      score: 1,
    );
    await sessions.recordSession(
      kind: 'vocabulary',
      contentKey: 'vocab-belajar',
      title: 'Belajar',
      score: 2,
    );
    await memory.setStatus('1:1', QuranMemoryStatus.memorized);
    await memory.setNote('1:1', 'catatan asli');
    await memory.setFocused('1:1', true);
  });

  tearDown(() async {
    await db.close();
  });

  Future<Map<String, dynamic>> payloadOf(String json) async {
    return jsonDecode(json) as Map<String, dynamic>;
  }

  String encode(Map<String, dynamic> payload) => jsonEncode(payload);

  Future<void> expectRejectedPreservingActive(String json) async {
    await expectLater(
      backup.restoreFromJson(json),
      throwsA(isA<BackupValidationException>()),
    );
    expect(await sessions.getSessionHistory(), hasLength(3));
    expect(await memory.notesFor(<String>['1:1']), <String, String>{
      '1:1': 'catatan asli',
    });
    expect(await memory.memorizedVerseIds(), <String>['1:1']);
    expect(await memory.allFocusVerseIds(), <String>['1:1']);
    expect((await db.query('decks')).single['id'], 'deck-live');
  }

  test(
    'repeated restore keeps the last backup and cross-module state consistent',
    () async {
      final String first = await backup.exportBackupJson();
      final List<String> firstOrder = (await sessions.getSessionHistory())
          .map((StudySessionEntry e) => e.id)
          .toList();

      await sessions.recordSession(
        kind: 'quran',
        contentKey: '1:2',
        title: 'Al-Fatihah : 2',
        score: 1,
      );
      await memory.setNote('1:1', 'catatan berubah');
      await memory.setFocused('1:1', false);
      final String second = await backup.exportBackupJson();

      for (int cycle = 0; cycle < 3; cycle++) {
        await backup.restoreFromJson(first);
        expect(await sessions.getSessionHistory(), hasLength(3));
        expect(await memory.notesFor(<String>['1:1']), <String, String>{
          '1:1': 'catatan asli',
        });
        expect(await memory.allFocusVerseIds(), <String>['1:1']);

        await backup.restoreFromJson(second);
        expect(await sessions.getSessionHistory(), hasLength(4));
        expect(await memory.notesFor(<String>['1:1']), <String, String>{
          '1:1': 'catatan berubah',
        });
        expect(await memory.allFocusVerseIds(), isEmpty);
      }

      // Restore pertama lagi: urutan sesi, deck, dan memori harus kembali utuh.
      await backup.restoreFromJson(first);
      final List<StudySessionEntry> history = await sessions
          .getSessionHistory();
      expect(history.map((StudySessionEntry e) => e.id), firstOrder);
      expect(history.map((StudySessionEntry e) => e.kind), <String>[
        'vocabulary',
        'tajwid',
        'quran',
      ]);
      expect((await sessions.getStats()).totalSessions, 3);
      expect(
        (await sessions.getStats()).weakItems.single.contentKey,
        'tajwid:1:1',
      );
      expect((await db.query('decks')).single['id'], 'deck-live');

      final Map<String, dynamic> roundTrip = await payloadOf(
        await backup.exportBackupJson(),
      );
      final Map<String, dynamic> data =
          roundTrip['data'] as Map<String, dynamic>;
      expect(
        (data['study_sessions'] as List<dynamic>).map(
          (dynamic row) => (row as Map<String, dynamic>)['id'],
        ),
        firstOrder.reversed.toList(),
        reason: 'file backup menyimpan sesi kronologis lama->baru',
      );
      expect((data['quran_verse_notes'] as List<dynamic>), hasLength(1));
      expect((data['quran_focus_verses'] as List<dynamic>), hasLength(1));
    },
  );

  test('invalid kind and boundary text are rejected before mutation', () async {
    final Map<String, dynamic> base = await payloadOf(
      await backup.exportBackupJson(),
    );

    String mutated(void Function(Map<String, dynamic> data) change) {
      final Map<String, dynamic> payload = Map<String, dynamic>.from(base);
      payload['data'] = Map<String, dynamic>.from(
        base['data'] as Map<String, dynamic>,
      );
      change(payload['data'] as Map<String, dynamic>);
      return encode(payload);
    }

    await expectRejectedPreservingActive(
      mutated((Map<String, dynamic> data) {
        final List<dynamic> rows = List<dynamic>.from(
          data['study_sessions'] as List<dynamic>,
        );
        final Map<String, dynamic> row = Map<String, dynamic>.from(
          rows.first as Map<String, dynamic>,
        );
        row['kind'] = 'reading';
        rows[0] = row;
        data['study_sessions'] = rows;
      }),
    );

    await expectRejectedPreservingActive(
      mutated((Map<String, dynamic> data) {
        final List<dynamic> rows = List<dynamic>.from(
          data['study_sessions'] as List<dynamic>,
        );
        final Map<String, dynamic> row = Map<String, dynamic>.from(
          rows.first as Map<String, dynamic>,
        );
        row['content_key'] = '   ';
        rows[0] = row;
        data['study_sessions'] = rows;
      }),
    );

    await expectRejectedPreservingActive(
      mutated((Map<String, dynamic> data) {
        final List<dynamic> rows = List<dynamic>.from(
          data['study_sessions'] as List<dynamic>,
        );
        final Map<String, dynamic> row = Map<String, dynamic>.from(
          rows.first as Map<String, dynamic>,
        );
        row['title'] = 'x' * (StudyRepositoryImpl.maxTitleLength + 1);
        rows[0] = row;
        data['study_sessions'] = rows;
      }),
    );

    await expectRejectedPreservingActive(
      mutated((Map<String, dynamic> data) {
        final List<dynamic> rows = List<dynamic>.from(
          data['study_sessions'] as List<dynamic>,
        );
        final Map<String, dynamic> row = Map<String, dynamic>.from(
          rows.first as Map<String, dynamic>,
        );
        row['juz'] = 31;
        rows[0] = row;
        data['study_sessions'] = rows;
      }),
    );

    await expectRejectedPreservingActive(
      mutated((Map<String, dynamic> data) {
        final List<dynamic> rows = List<dynamic>.from(
          data['quran_verse_notes'] as List<dynamic>,
        );
        final Map<String, dynamic> row = Map<String, dynamic>.from(
          rows.first as Map<String, dynamic>,
        );
        row['note'] = 'n' * 2001;
        rows[0] = row;
        data['quran_verse_notes'] = rows;
      }),
    );
  });

  test('present-empty optional table clears; absent memory key preserves local data', () async {
    final Map<String, dynamic> base = await payloadOf(
      await backup.exportBackupJson(),
    );

    Map<String, dynamic> dataCopy() =>
        Map<String, dynamic>.from(base['data'] as Map<String, dynamic>);

    final Map<String, dynamic> cleared = dataCopy();
    cleared['quran_verse_notes'] = <dynamic>[];
    final Map<String, dynamic> clearPayload = Map<String, dynamic>.from(base);
    clearPayload['data'] = cleared;
    await backup.restoreFromJson(encode(clearPayload));
    expect(await memory.allNoteVerseIds(), isEmpty);
    expect(await memory.allFocusVerseIds(), <String>['1:1']);
    expect(await sessions.getSessionHistory(), hasLength(3));

    final Map<String, dynamic> older = dataCopy();
    older.remove('quran_focus_verses');
    await memory.setFocused('1:2', true);
    final Map<String, dynamic> olderPayload = Map<String, dynamic>.from(base);
    olderPayload['data'] = older;
    await backup.restoreFromJson(encode(olderPayload));
    expect(await memory.allFocusVerseIds(), <String>[
      '1:1',
      '1:2',
    ], reason: 'file lama tanpa kunci fokus tidak boleh menghapus data lokal');
  });
}
