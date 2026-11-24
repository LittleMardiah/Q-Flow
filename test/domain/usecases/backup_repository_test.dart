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

  setUp(() async {
    db = await openTestDatabase();
    backup = BackupRepositoryImpl(db);
  });

  tearDown(() async {
    await db.close();
  });

  test('export -> mutate -> restore replaces data with the backup', () async {
    await insertDeck(db, id: 'deck-a', name: 'Deck A', totalCards: 1);
    await insertCard(
      db,
      id: 'card-a',
      deckId: 'deck-a',
      frontText: 'الْحَمْدُ لِلَّهِ',
      backText: 'Segala puji bagi Allah',
    );
    await StudyRepositoryImpl(db).recordSession(
      kind: 'quran',
      contentKey: 'fatihah-2',
      title: 'Al-Fatihah : 2',
      score: 3,
      surah: 'Al-Fatihah',
      ayah: 2,
    );

    final String json = await backup.exportBackupJson();
    final Map<String, dynamic> payload =
        jsonDecode(json) as Map<String, dynamic>;
    expect(payload['app'], 'Q-Flow');
    expect(payload['format'], 'qflow-backup');
    expect(payload['version'], 2);

    await insertDeck(db, id: 'deck-extra', name: 'Extra', totalCards: 0);

    final BackupRestoreResult result = await backup.restoreFromJson(json);
    expect(result.decks, 1);
    expect(result.cards, 1);
    expect(result.studySessions, 1);

    final decks = await db.query('decks');
    expect(decks, hasLength(1));
    expect(decks.single['id'], 'deck-a');
    final sessions = await db.query('study_sessions');
    expect(sessions, hasLength(1));
  });

  test('unsupported version is rejected and old data is untouched', () async {
    await insertDeck(db, id: 'deck-keep', name: 'Keep', totalCards: 0);
    final String json = await backup.exportBackupJson();
    final Map<String, dynamic> payload =
        jsonDecode(json) as Map<String, dynamic>;
    payload['version'] = 99;

    await expectLater(
      backup.restoreFromJson(jsonEncode(payload)),
      throwsA(isA<BackupValidationException>()),
    );

    final decks = await db.query('decks');
    expect(decks, hasLength(1));
    expect(decks.single['id'], 'deck-keep');
  });

  test('broken card relation is rejected before transaction', () async {
    await insertDeck(db, id: 'deck-keep', name: 'Keep', totalCards: 1);
    final String json = await backup.exportBackupJson();
    final Map<String, dynamic> payload =
        jsonDecode(json) as Map<String, dynamic>;
    final Map<String, dynamic> data = payload['data'] as Map<String, dynamic>;
    data['cards'] = <Map<String, dynamic>>[
      <String, dynamic>{
        'id': 'orphan',
        'deck_id': 'missing-deck',
        'user_id': 'default-user',
        'front_text': 'x',
        'back_text': 'y',
      },
    ];

    await expectLater(
      backup.restoreFromJson(jsonEncode(payload)),
      throwsA(isA<BackupValidationException>()),
    );

    final decks = await db.query('decks');
    expect(decks, hasLength(1));
    final cards = await db.query('cards');
    expect(cards, isEmpty);
  });

  test('corrupt JSON is rejected without deleting data', () async {
    await insertDeck(db, id: 'deck-keep', name: 'Keep', totalCards: 0);
    await expectLater(
      backup.restoreFromJson('{bukan json'),
      throwsA(isA<BackupValidationException>()),
    );
    expect(await db.query('decks'), hasLength(1));
  });

  test(
    'optional table with wrong type is rejected before deleting data',
    () async {
      await StudyRepositoryImpl(db).recordSession(
        kind: 'quran',
        contentKey: '1:1',
        title: 'Al-Fatihah : 1',
        score: 3,
      );
      final String json = await backup.exportBackupJson();
      final Map<String, dynamic> payload =
          jsonDecode(json) as Map<String, dynamic>;
      final Map<String, dynamic> data = payload['data'] as Map<String, dynamic>;
      data['study_sessions'] = 'bukan-array';

      await expectLater(
        backup.restoreFromJson(jsonEncode(payload)),
        throwsA(isA<BackupValidationException>()),
      );

      expect(await db.query('study_sessions'), hasLength(1));
    },
  );

  test('duplicate card ids are rejected and old data stays intact', () async {
    await insertDeck(db, id: 'deck-a', name: 'Deck A', totalCards: 1);
    await insertCard(
      db,
      id: 'card-a',
      deckId: 'deck-a',
      frontText: 'front',
      backText: 'back',
    );
    final String json = await backup.exportBackupJson();
    final Map<String, dynamic> payload =
        jsonDecode(json) as Map<String, dynamic>;
    final Map<String, dynamic> data = payload['data'] as Map<String, dynamic>;
    final List<dynamic> cards = data['cards'] as List<dynamic>;
    data['cards'] = <dynamic>[
      cards.single,
      Map<String, dynamic>.from(cards.single as Map<String, dynamic>),
    ];

    await expectLater(
      backup.restoreFromJson(jsonEncode(payload)),
      throwsA(isA<BackupValidationException>()),
    );

    final List<Map<String, Object?>> oldCards = await db.query('cards');
    expect(oldCards, hasLength(1));
    expect(oldCards.single['id'], 'card-a');
  });

  test(
    'card text and user relations are validated before transaction',
    () async {
      await insertDeck(db, id: 'deck-a', name: 'Deck A', totalCards: 1);
      await insertCard(
        db,
        id: 'card-a',
        deckId: 'deck-a',
        frontText: 'front',
        backText: 'back',
      );
      final String json = await backup.exportBackupJson();
      final Map<String, dynamic> payload =
          jsonDecode(json) as Map<String, dynamic>;
      final Map<String, dynamic> data = payload['data'] as Map<String, dynamic>;
      final List<dynamic> cards = data['cards'] as List<dynamic>;
      final Map<String, dynamic> card = Map<String, dynamic>.from(
        cards.single as Map<String, dynamic>,
      );
      card['back_text'] = '';
      data['cards'] = <dynamic>[card];

      await expectLater(
        backup.restoreFromJson(jsonEncode(payload)),
        throwsA(isA<BackupValidationException>()),
      );
      expect(await db.query('cards'), hasLength(1));
    },
  );

  test(
    'memorization marks and verse notes survive export and restore',
    () async {
      final QuranMemorizationStore store = QuranMemorizationStore(db);
      await store.setStatus('1:1', QuranMemoryStatus.memorized);
      await store.setStatus('1:2', QuranMemoryStatus.needsReview);
      await store.setNote('1:1', 'perlu latihan mad');
      await store.setFocused('1:2', true);

      final String json = await backup.exportBackupJson();
      final Map<String, dynamic> data =
          (jsonDecode(json) as Map<String, dynamic>)['data']
              as Map<String, dynamic>;
      expect(data['quran_memorization'], hasLength(2));
      expect(data['quran_verse_notes'], hasLength(1));
      expect(data['quran_focus_verses'], hasLength(1));

      await store.setStatus('1:1', QuranMemoryStatus.needsReview);
      await store.setNote('1:1', 'catatan berubah');
      await store.setFocused('1:2', false);

      final BackupRestoreResult result = await backup.restoreFromJson(json);
      expect(result.memoryMarks, 2);
      expect(result.verseNotes, 1);
      expect(result.focusVerses, 1);
      expect(await store.statusesFor(<String>['1:1', '1:2']), <String, Object>{
        '1:1': QuranMemoryStatus.memorized,
        '1:2': QuranMemoryStatus.needsReview,
      });
      expect(await store.notesFor(<String>['1:1']), <String, String>{
        '1:1': 'perlu latihan mad',
      });
      expect(await store.focusVerseIds(<String>['1:2']), <String>{'1:2'});
    },
  );

  test('older backup without hafalan keys keeps local memorization', () async {
    final QuranMemorizationStore store = QuranMemorizationStore(db);
    await store.setStatus('1:1', QuranMemoryStatus.memorized);
    await store.setNote('1:1', 'jangan hilang');
    await store.setFocused('1:1', true);
    final String json = await backup.exportBackupJson();
    final Map<String, dynamic> payload =
        jsonDecode(json) as Map<String, dynamic>;
    final Map<String, dynamic> data = payload['data'] as Map<String, dynamic>;
    data.remove('quran_memorization');
    data.remove('quran_verse_notes');
    data.remove('quran_focus_verses');

    await backup.restoreFromJson(jsonEncode(payload));

    expect(await store.statusesFor(<String>['1:1']), <String, Object>{
      '1:1': QuranMemoryStatus.memorized,
    });
    expect(await store.notesFor(<String>['1:1']), <String, String>{
      '1:1': 'jangan hilang',
    });
    expect(await store.focusVerseIds(<String>['1:1']), <String>{'1:1'});
  });

  test(
    'invalid memorization status is rejected before changing data',
    () async {
      final QuranMemorizationStore store = QuranMemorizationStore(db);
      await store.setStatus('1:1', QuranMemoryStatus.memorized);
      final String json = await backup.exportBackupJson();
      final Map<String, dynamic> payload =
          jsonDecode(json) as Map<String, dynamic>;
      final Map<String, dynamic> data = payload['data'] as Map<String, dynamic>;
      final List<dynamic> marks = data['quran_memorization'] as List<dynamic>;
      (marks.single as Map<String, dynamic>)['status'] = 9;

      await expectLater(
        backup.restoreFromJson(jsonEncode(payload)),
        throwsA(isA<BackupValidationException>()),
      );
      expect(await store.statusesFor(<String>['1:1']), <String, Object>{
        '1:1': QuranMemoryStatus.memorized,
      });
    },
  );
}
