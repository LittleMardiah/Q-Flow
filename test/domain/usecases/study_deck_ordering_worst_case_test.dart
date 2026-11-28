import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/study_repository_impl.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../widget/db_test_utils.dart';

const int _unix = 1764300000;

Future<void> _insertDeck(
  Database db, {
  required String id,
  required String verseId,
  int unix = _unix,
  String? createdAt,
  String name = 'Deck uji',
}) async {
  await db.insert('study_decks', <String, Object?>{
    'id': id,
    'user_id': 'default-user',
    'name': name,
    'verse_id': verseId,
    'created_at':
        createdAt ??
        DateTime.fromMillisecondsSinceEpoch(unix * 1000).toIso8601String(),
    'created_at_unix': unix,
  });
}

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

  test('empty deck table returns an empty list', () async {
    expect(await repo.getDecks(), isEmpty);
  });

  test('decks created in the same second keep rowid-desc order', () async {
    await _insertDeck(db, id: 'deck-a', verseId: '1:1');
    await _insertDeck(db, id: 'deck-b', verseId: '1:2');
    await _insertDeck(db, id: 'deck-c', verseId: '1:3');

    final List<String> first = (await repo.getDecks())
        .map((StudyDeckEntry deck) => deck.id)
        .toList();
    final List<String> second = (await repo.getDecks())
        .map((StudyDeckEntry deck) => deck.id)
        .toList();

    expect(first, <String>['deck-c', 'deck-b', 'deck-a']);
    expect(second, first, reason: 'urutan tidak boleh berubah antar query');

    // Deck terbaru pada detik yang sama selalu di depan.
    await _insertDeck(db, id: 'deck-d', verseId: '1:4');
    expect((await repo.getDecks()).first.id, 'deck-d');
  });

  test('malformed created_at falls back to created_at_unix', () async {
    await _insertDeck(
      db,
      id: 'deck-bad-date',
      verseId: '2:3',
      unix: 1700000123,
      createdAt: 'bukan-tanggal-iso',
    );

    final List<StudyDeckEntry> decks = await repo.getDecks();

    expect(decks, hasLength(1));
    expect(
      decks.single.createdAt,
      DateTime.fromMillisecondsSinceEpoch(1700000123 * 1000),
    );
    expect(decks.single.verseId, '2:3');
  });

  test('rows without id or verse id are skipped, not fatal', () async {
    await _insertDeck(db, id: '', verseId: '3:1');
    await _insertDeck(db, id: 'deck-no-verse', verseId: '');
    await _insertDeck(db, id: 'deck-ok', verseId: '3:2');

    final List<StudyDeckEntry> decks = await repo.getDecks();

    expect(decks.map((StudyDeckEntry deck) => deck.id), <String>['deck-ok']);
  });

  test('blank deck name gets a deterministic fallback label', () async {
    await _insertDeck(db, id: 'deck-blank', verseId: '4:1', name: '   ');

    final StudyDeckEntry deck = (await repo.getDecks()).single;

    expect(deck.name, 'Murojaah 4:1');
  });

  test('addVerseAsDeck reuses a malformed existing row safely', () async {
    await _insertDeck(
      db,
      id: 'deck-existing',
      verseId: '5:1',
      unix: 1700000999,
      createdAt: 'rusak',
      name: '',
    );
    const QuranVerse verse = QuranVerse(
      id: '5:1',
      juz: 6,
      surah: 'Al-Ma’idah',
      ayah: 1,
      arabic: 'يَا أَيُّهَا',
      translation: 'Wahai orang-orang yang beriman.',
    );

    final StudyDeckEntry deck = await repo.addVerseAsDeck(verse);

    expect(deck.id, 'deck-existing');
    expect(deck.verseId, '5:1');
    expect(deck.name, 'Murojaah 5:1');
    expect(
      deck.createdAt,
      DateTime.fromMillisecondsSinceEpoch(1700000999 * 1000),
    );
    expect(await repo.getDecks(), hasLength(1), reason: 'tidak boleh duplikat');
  });
}
