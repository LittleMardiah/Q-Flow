import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/backup_repository_impl.dart';
import 'package:q_flow/data/repositories/quran_memorization_store.dart';
import 'package:q_flow/data/repositories/study_repository_impl.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../widget/db_test_utils.dart';

/// Audit round-trip Backup & Restore: preferensi, riwayat hafalan/SR,
/// bookmark, dan posisi terakhir baca harus pulih akurat; JSON rusak harus
/// ditolak tanpa mengubah data lama.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Database db;
  late BackupRepositoryImpl backup;
  late QuranMemorizationStore memory;

  setUp(() async {
    db = await openTestDatabase();
    backup = BackupRepositoryImpl(db);
    memory = QuranMemorizationStore(db);
  });

  tearDown(() async {
    await db.close();
  });

  test(
    'round-trip memulihkan preferensi, hafalan, bookmark, dan posisi',
    () async {
      await insertDeck(db, id: 'deck-a', name: 'Deck A', totalCards: 1);
      await insertCard(
        db,
        id: 'card-a',
        deckId: 'deck-a',
        frontText: 'الْحَمْدُ لِلَّهِ',
        backText: 'Segala puji bagi Allah',
        nextReviewUnix: 1893456000,
      );
      await StudyRepositoryImpl(db).recordSession(
        kind: 'quran',
        contentKey: '1:2',
        title: 'Al-Fatihah : 2',
        score: 3,
      );
      await memory.setStatus('1:2', QuranMemoryStatus.memorized);
      await memory.setNote('1:2', 'catatan murojaah');
      await memory.setFocused('1:2', true);
      await memory.setBookmarked('2:255', true);
      await memory.saveLastPosition(
        '2:255',
        label: 'Al-Baqarah : 255',
        scope: 'quran',
      );
      await db.update(
        'settings',
        <String, Object?>{'language_code': 'en', 'theme_mode': 'dark'},
        where: 'user_id = ?',
        whereArgs: <Object?>['default-user'],
      );

      final String json = await backup.exportBackupJson();
      final Map<String, dynamic> payload =
          jsonDecode(json) as Map<String, dynamic>;
      final Map<String, dynamic> data = payload['data'] as Map<String, dynamic>;
      expect(data['quran_last_positions'], hasLength(1));
      expect(data['quran_verse_bookmarks'], hasLength(1));

      // Rusak state aktif: semua data lokal diubah/dihapus.
      await db.update(
        'settings',
        <String, Object?>{'language_code': 'ar', 'theme_mode': 'light'},
        where: 'user_id = ?',
        whereArgs: <Object?>['default-user'],
      );
      await db.delete('quran_memorization');
      await db.delete('quran_verse_notes');
      await db.delete('quran_focus_verses');
      await db.delete('quran_last_positions');
      await db.delete('quran_verse_bookmarks');

      final BackupRestoreResult result = await backup.restoreFromJson(json);
      expect(result.decks, 1);
      expect(result.cards, 1);
      expect(result.studySessions, 1);
      expect(result.memoryMarks, 1);
      expect(result.verseNotes, 1);
      expect(result.focusVerses, 1);
      expect(result.lastPositions, 1);
      expect(result.bookmarks, 1);

      final Map<String, Object?> settings = (await db.query(
        'settings',
        where: 'user_id = ?',
        whereArgs: <Object?>['default-user'],
      )).single;
      expect(settings['language_code'], 'en');
      expect(settings['theme_mode'], 'dark');

      expect(
        await memory.statusesFor(<String>['1:2']),
        <String, QuranMemoryStatus>{'1:2': QuranMemoryStatus.memorized},
      );
      expect(await memory.notesFor(<String>['1:2']), <String, String>{
        '1:2': 'catatan murojaah',
      });
      expect(await memory.allFocusVerseIds(), <String>['1:2']);
      expect(await memory.allBookmarkVerseIds(), <String>['2:255']);
      final QuranLastPosition? position = await memory.lastPosition();
      expect(position?.verseId, '2:255');
      expect(position?.label, 'Al-Baqarah : 255');

      final Map<String, Object?> card = (await db.query('cards')).single;
      expect(card['next_review_at_unix'], 1893456000);
    },
  );

  test(
    'JSON rusak pada tabel bookmark/posisi ditolak tanpa menghapus data',
    () async {
      await insertDeck(db, id: 'deck-keep', name: 'Keep', totalCards: 0);
      await memory.setBookmarked('1:1', true);
      await memory.saveLastPosition('1:1', label: 'Al-Fatihah : 1');
      final String json = await backup.exportBackupJson();

      for (final (String table, Map<String, dynamic> row)
          in <(String, Map<String, dynamic>)>[
            (
              'quran_last_positions',
              <String, dynamic>{
                'scope': 'quran',
                'verse_id': '',
                'label': '',
                'updated_at_unix': 1,
              },
            ),
            (
              'quran_verse_bookmarks',
              <String, dynamic>{'verse_id': '', 'updated_at_unix': 1},
            ),
          ]) {
        final Map<String, dynamic> payload =
            jsonDecode(json) as Map<String, dynamic>;
        final Map<String, dynamic> data =
            payload['data'] as Map<String, dynamic>;
        data[table] = <dynamic>[row];

        await expectLater(
          backup.restoreFromJson(jsonEncode(payload)),
          throwsA(isA<BackupValidationException>()),
          reason: table,
        );

        expect((await db.query('decks')).single['id'], 'deck-keep');
        expect(await memory.allBookmarkVerseIds(), <String>['1:1']);
        expect((await memory.lastPosition())?.verseId, '1:1');
      }

      await expectLater(
        backup.restoreFromJson('{rusak'),
        throwsA(isA<BackupValidationException>()),
      );
      expect((await db.query('decks')).single['id'], 'deck-keep');
    },
  );
}
