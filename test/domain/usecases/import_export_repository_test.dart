import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/datasources/local/database_init.dart';
import 'package:q_flow/data/repositories/import_export_repository_impl.dart';
import 'package:q_flow/domain/usecases/import_export_usecase.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

final DateTime _now = DateTime.now();
final String _nowIso = _now.toIso8601String();
final int _nowUnix = _now.millisecondsSinceEpoch ~/ 1000;
final String _sourceDeckId = 'deck-export-source';

String get _sampleJson => jsonEncode(<String, Object?>{
      'format_version': '1.0',
      'deck_name': 'Surah Al-Fatihah',
      'deck_description': 'Bagian awal Al-Fatihah',
      'card_count': 3,
      'created_at': _nowIso,
      'cards': <Map<String, Object?>>[
        <String, Object?>{
          'front': 'بِسْمِ اللَّهِ الرَّحْمَنِ الرَّحِيمِ',
          'back': 'In the name of Allah',
          'qari_id': 'qari-001',
          'harakat_preserved': true,
        },
        <String, Object?>{
          'front': 'الْحَمْدُ لِلَّهِ',
          'back': 'All praise is due to Allah',
          'qari_id': null,
          'harakat_preserved': true,
        },
        <String, Object?>{
          'front': 'الرَّحْمَنِ',
          'back': 'The Entirely Merciful',
          'qari_id': 'qari-001',
          'harakat_preserved': false,
        },
      ],
    });

Future<Database> _openDatabase() async {
  final Database db = await databaseFactory.openDatabase(
    inMemoryDatabasePath,
    options: OpenDatabaseOptions(singleInstance: false),
  );

  final String schema = await rootBundle
      .loadString('migrations/V001_initial_schema.sql');
  await db.execute(schema);
  await db.execute('PRAGMA foreign_keys = ON');

  await DatabaseInit.createDefaultUser(db, 'T1');
  await DatabaseInit.createDefaultSettings(db);

  // Deck sumber dengan 3 cards agar bisa di-export.
  await db.insert('decks', <String, Object?>{
    'id': _sourceDeckId,
    'user_id': 'default-user',
    'name': 'Source Deck',
    'description': 'deck untuk di-export',
    'category': 'quran',
    'total_cards': 3,
    'due_cards': 0,
    'new_cards': 3,
    'cards_reviewed_today': 0,
    'daily_limit_cards': 20,
    'fsrs_request_retention': 0.9,
    'fsrs_max_increase': 1.5,
    'deck_version': 1,
    'source_format': 'json',
    'id_sync_status': 'local',
    'created_at': _nowIso,
    'updated_at': _nowIso,
    'created_at_unix': _nowUnix,
    'updated_at_unix': _nowUnix,
    'is_deleted': 0,
  });
  for (int i = 0; i < 3; i++) {
    await db.insert('cards', <String, Object?>{
      'id': 'card-src-$i',
      'deck_id': _sourceDeckId,
      'user_id': 'default-user',
      'front_text': 'front-text-$i',
      'back_text': 'back-text-$i',
      'qari_id': 'qari-001',
      'harakat_preserved': i.isEven ? 1 : 0,
      'fsrs_stability_days': 1.0,
      'fsrs_difficulty': 0.5,
      'fsrs_retention_prob': 0.95,
      'fsrs_reps': 0,
      'fsrs_lapses': 0,
      'is_new': 1,
      'is_suspended': 0,
      'is_buried': 0,
      'id_sync_status': 'local',
      'created_at': _nowIso,
      'updated_at': _nowIso,
      'created_at_unix': _nowUnix,
      'updated_at_unix': _nowUnix,
      'is_deleted': 0,
    });
  }

  return db;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  group('ImportExportRepositoryImpl.exportDeckToJson', () {
    test('menghasilkan JSON format_version 1.0 dengan cards [front, back, '
        'qari_id, harakat_preserved]', () async {
      final Database db = await _openDatabase();
      final dynamic decoded =
          jsonDecode(await ImportExportRepositoryImpl(db).exportDeckToJson(_sourceDeckId));

      expect(decoded is Map<String, dynamic>, isTrue);
      final Map<String, dynamic> payload = decoded as Map<String, dynamic>;
      expect(payload['format_version'], '1.0');
      expect(payload['deck_name'], 'Source Deck');
      expect(payload['card_count'], 3);
      expect(payload['cards'] is List, isTrue);
      expect(payload['cards'].length, 3);

      final Map<String, dynamic> first =
          (payload['cards'] as List).first as Map<String, dynamic>;
      expect(first['front'], 'front-text-0');
      expect(first['back'], 'back-text-0');
      expect(first['qari_id'], 'qari-001');
      expect(first['harakat_preserved'], isTrue);
      await db.close();
    });

    test('export deck yang tidak ada melempar StateError', () async {
      final Database db = await _openDatabase();
      await expectLater(
        ImportExportRepositoryImpl(db).exportDeckToJson('deck-gone'),
        throwsStateError,
      );
      await db.close();
    });
  });

  group('ImportExportRepositoryImpl.importDeckFromJson', () {
    test('membuat deck baru + cards dengan UUID baru, existed=false',
        () async {
      final Database db = await _openDatabase();
      final ImportExportResult result =
          await ImportExportRepositoryImpl(db).importDeckFromJson(_sampleJson, null);

      expect(result.existed, isFalse);
      expect(result.cardsInserted, 3);
      expect(result.deckName, 'Surah Al-Fatihah');
      expect(result.deckId, isNot(_sourceDeckId));

      final List<Map<String, Object?>> deck = await db.query(
        'decks',
        where: 'id = ?',
        whereArgs: <Object?>[result.deckId],
      );
      expect(deck, hasLength(1));
      expect(deck.first['name'], 'Surah Al-Fatihah');
      expect(deck.first['total_cards'], 3);

      final List<Map<String, Object?>> cards = await db.query(
        'cards',
        where: 'deck_id = ?',
        whereArgs: <Object?>[result.deckId],
        orderBy: 'created_at_unix ASC',
      );
      expect(cards, hasLength(3));
      final List<String> cardsBack = cards
          .map((Map<String, Object?> c) => c['back_text'] as String)
          .toList();
      expect(cardsBack, contains('In the name of Allah'));
      await db.close();
    });

    test('roundtrip: export -> import -> data integrity (harakat preserved)',
        () async {
      final Database db = await _openDatabase();
      final ImportExportRepositoryImpl repo = ImportExportRepositoryImpl(db);

      final String json = await repo.exportDeckToJson(_sourceDeckId);
      final ImportExportResult result = await repo.importDeckFromJson(json, 'Imported Source');

      expect(result.cardsInserted, 3);
      expect(result.existed, isFalse);

      final List<Map<String, Object?>> cards = await db.query(
        'cards',
        where: 'deck_id = ?',
        whereArgs: <Object?>[result.deckId],
        orderBy: 'created_at_unix ASC',
      );
      expect(cards, hasLength(3));
      for (int i = 0; i < 3; i++) {
        expect(cards[i]['front_text'], 'front-text-$i');
        expect(cards[i]['back_text'], 'back-text-$i');
        expect(cards[i]['qari_id'], 'qari-001');
        expect(cards[i]['harakat_preserved'], i.isEven ? 1 : 0,
            reason: 'harakat_preserved harus dipertahankan');
      }
      await db.close();
    });

    test('harakat_preserved=false dari JSON dipetakan ke 0', () async {
      final Database db = await _openDatabase();
      final ImportExportResult result =
          await ImportExportRepositoryImpl(db).importDeckFromJson(_sampleJson, null);

      final List<Map<String, Object?>> cards = await db.query(
        'cards',
        where: 'deck_id = ?',
        whereArgs: <Object?>[result.deckId],
        orderBy: 'created_at_unix ASC',
      );
      expect(cards, hasLength(3));
      expect(cards[0]['harakat_preserved'], 1);
      expect(cards[2]['harakat_preserved'], 0);
      await db.close();
    });

    test('conflict: deck_name sudah ada -> existed=true, deck tetap dibuat '
        '(placeholder merge/skip/overwrite V1.1)', () async {
      final Database db = await _openDatabase();
      final ImportExportRepositoryImpl repo = ImportExportRepositoryImpl(db);

      final ImportExportResult first =
          await repo.importDeckFromJson(_sampleJson, 'Surah Al-Fatihah');
      expect(first.existed, isFalse);

      final ImportExportResult second =
          await repo.importDeckFromJson(_sampleJson, 'Surah Al-Fatihah');
      expect(second.existed, isTrue);
      expect(second.deckId, isNot(first.deckId));

      final int deckCount = Sqflite.firstIntValue(
        await db.rawQuery(
          "SELECT COUNT(*) FROM decks WHERE name = 'Surah Al-Fatihah'",
        ),
      )!;
      expect(deckCount, 2,
          reason: 'placeholder: deck baru dibuat lagi dengan UUID baru; '
              'merge/skip/overwrite menyusul V1.1');
      await db.close();
    });

    test('deckName override dipakai, fallback ke payload deck_name bila kosong',
        () async {
      final Database db = await _openDatabase();
      final ImportExportRepositoryImpl repo = ImportExportRepositoryImpl(db);

      final ImportExportResult withName =
          await repo.importDeckFromJson(_sampleJson, 'Overridden Name');
      expect(withName.deckName, 'Overridden Name');

      final ImportExportResult withoutName =
          await repo.importDeckFromJson(_sampleJson, '');
      expect(withoutName.deckName, 'Surah Al-Fatihah');
      await db.close();
    });

    test('error handling: malformed JSON throws FormatException', () async {
      final Database db = await _openDatabase();
      await expectLater(
        ImportExportRepositoryImpl(db).importDeckFromJson('{not json', null),
        throwsFormatException,
      );
      await db.close();
    });

    test('error handling: JSON root bukan object throws FormatException',
        () async {
      final Database db = await _openDatabase();
      await expectLater(
        ImportExportRepositoryImpl(db).importDeckFromJson('[1, 2, 3]', null),
        throwsFormatException,
      );
      await db.close();
    });

    test('error handling: cards bukan array throws FormatException', () async {
      final Database db = await _openDatabase();
      final String bad = jsonEncode(<String, Object?>{'deck_name': 'X', 'cards': 'nope'});
      await expectLater(
        ImportExportRepositoryImpl(db).importDeckFromJson(bad, null),
        throwsFormatException,
      );
      await db.close();
    });
  });

  group('ImportPreview (usecase helper)', () {
    test('fromJsonString membaca deck_name + card_count', () {
      final ImportPreview preview = ImportPreview.fromJsonString(_sampleJson);
      expect(preview.deckName, 'Surah Al-Fatihah');
      expect(preview.cardCount, 3);
    });

    test('fromJsonString melempar FormatException untuk input invalid', () {
      expect(() => ImportPreview.fromJsonString('{bad'), throwsFormatException);
      expect(() => ImportPreview.fromJsonString('42'), throwsFormatException);
    });
  });

  group('ImportExportUsecase delegation', () {
    test('exportDeckToJson & importDeckFromJson bekerja via usecase', () async {
      final Database db = await _openDatabase();
      final ImportExportUsecase usecase =
          ImportExportUsecase(ImportExportRepositoryImpl(db));

      final String json = await usecase.exportDeckToJson(_sourceDeckId);

      await usecase.importDeckFromJson(json, 'Via Usecase');

      final ImportExportResult result =
          await ImportExportRepositoryImpl(db).importDeckFromJson(_sampleJson, null);
      expect(result.cardsInserted, 3);
      await db.close();
    });
  });
}