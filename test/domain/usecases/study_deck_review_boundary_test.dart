import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/deck_repository_impl.dart';
import 'package:q_flow/data/repositories/study_repository_impl.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../widget/db_test_utils.dart';

/// Putaran 60 — aksi deck/kartu pada kondisi batas: pembuatan deck berbarengan
/// untuk ayat yang sama, baris deck rusak, nama deck tak terlihat, serta baris
/// statistik lemah yang korup.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Database db;
  late StudyRepositoryImpl repo;

  setUp(() async {
    db = await openTestDatabase();
    repo = StudyRepositoryImpl(db);
    await repo.ensureSchema();
  });

  tearDown(() async {
    await db.close();
  });

  QuranVerse verse(String id) {
    return QuranVerse(
      id: id,
      juz: 1,
      surah: 'Al-Fatihah',
      ayah: 1,
      arabic: 'بِسْمِ اللَّهِ',
      translation: 'Dengan nama Allah.',
    );
  }

  group('addVerseAsDeck batas', () {
    test('sebelas permintaan paralel untuk ayat yang sama menghasilkan '
        'tepat satu deck', () async {
      final List<StudyDeckEntry> results = await Future.wait(
        <Future<StudyDeckEntry>>[
          for (int i = 0; i < 11; i++) repo.addVerseAsDeck(verse('1:1')),
        ],
      );

      expect(
        results.map((StudyDeckEntry deck) => deck.id).toSet(),
        hasLength(1),
        reason: 'semua pemanggil menerima deck yang sama',
      );
      expect(await repo.getDecks(), hasLength(1));
      expect((await repo.getDecks()).single.verseId, '1:1');
    });

    test('ayat dengan id kosong ditolak tanpa menulis baris', () async {
      await expectLater(repo.addVerseAsDeck(verse('   ')), throwsArgumentError);
      expect(await repo.getDecks(), isEmpty);
    });

    test('baris deck rusak (id kosong) diperbaiki, bukan gagal', () async {
      await db.insert('study_decks', <String, Object?>{
        'id': '',
        'user_id': 'default-user',
        'name': '',
        'verse_id': '2:2',
        'created_at': 'rusak',
        'created_at_unix': 0,
      });

      final StudyDeckEntry deck = await repo.addVerseAsDeck(verse('2:2'));

      expect(deck.id.trim(), isNotEmpty);
      expect(deck.verseId, '2:2');
      final List<StudyDeckEntry> decks = await repo.getDecks();
      expect(decks, hasLength(1));
      expect(decks.single.id, deck.id);
    });

    test('deck yang dihapus lalu ditambahkan lagi dibuat ulang', () async {
      final StudyDeckEntry first = await repo.addVerseAsDeck(verse('3:3'));
      await repo.deleteDeck(first.id);
      expect(await repo.getDecks(), isEmpty);

      final StudyDeckEntry again = await repo.addVerseAsDeck(verse('3:3'));
      expect(again.id, isNot(first.id));
      expect(await repo.getDecks(), hasLength(1));
    });
  });

  group('createDeck batas nama', () {
    late DeckRepositoryImpl decks;

    setUp(() {
      decks = DeckRepositoryImpl(db);
    });

    test('nama hanya whitespace/karakter tak terlihat ditolak', () async {
      for (final String name in <String>['   ', '\u200B\u200B', ' \u200B ']) {
        await expectLater(
          decks.createDeck(name: name, category: 'general'),
          throwsArgumentError,
        );
      }
      expect(await repo.getDecks(), isEmpty);
    });

    test('satu emoji dihitung satu karakter sehingga tetap ditolak', () async {
      await expectLater(
        decks.createDeck(name: '📚', category: 'general'),
        throwsArgumentError,
      );
    });

    test('nama 41 emoji diterima dan nama 81 karakter ditolak', () async {
      final String emojiName = List<String>.filled(41, '📚').join();
      final String id = await decks.createDeck(
        name: '  $emojiName  ',
        category: 'general',
      );
      final List<Map<String, Object?>> rows = await db.query(
        'decks',
        where: 'id = ?',
        whereArgs: <Object?>[id],
      );
      expect(rows.single['name'], emojiName);

      await expectLater(
        decks.createDeck(name: 'a' * 81, category: 'general'),
        throwsArgumentError,
      );
    });
  });

  group('getStats baris lemah korup', () {
    Future<void> insertWeakRow(Map<String, Object?> row) async {
      await db.insert('study_sessions', <String, Object?>{
        'user_id': 'default-user',
        'kind': 'quran',
        'title': 'Ayat',
        'score': 1,
        'created_at': 'bukan-waktu',
        'created_at_unix': 1700000000,
        ...row,
      });
    }

    test('content_key kosong tidak menyatukan item lemah palsu', () async {
      await insertWeakRow(<String, Object?>{
        'id': 'weak-blank',
        'content_key': '   ',
      });
      await insertWeakRow(<String, Object?>{
        'id': 'weak-ok',
        'content_key': '4:1',
      });

      final StudyProgressStats stats = await repo.getStats();
      expect(stats.totalSessions, 2);
      expect(stats.weakItems, hasLength(1));
      expect(stats.weakItems.single.contentKey, '4:1');
      expect(
        stats.weakItems.single.lastReviewedAt.millisecondsSinceEpoch,
        1700000000 * 1000,
        reason: 'timestamp rusak jatuh ke created_at_unix',
      );
    });

    test('kind kosong dan nilai numerik non-int tetap terbaca', () async {
      await insertWeakRow(<String, Object?>{
        'id': 'weak-kind',
        'content_key': '5:2',
        'kind': '  ',
        'ayah': 2.0,
        'created_at': '',
      });

      final StudyProgressStats stats = await repo.getStats();
      expect(stats.weakItems, hasLength(1));
      expect(stats.weakItems.single.kind, 'quran');
      expect(stats.weakItems.single.ayah, 2);
      expect((await repo.getSessionHistory()).single.kindLabel, 'Quran');
    });
  });
}
