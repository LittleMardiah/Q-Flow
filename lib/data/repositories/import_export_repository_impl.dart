import 'dart:convert';

import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../../security/validators.dart';

/// Hasil import sebuah deck dari JSON.
class ImportExportResult {
  final String deckId;
  final String deckName;
  final int cardsInserted;
  final bool existed;

  const ImportExportResult({
    required this.deckId,
    required this.deckName,
    required this.cardsInserted,
    required this.existed,
  });
}

class ImportExportRepositoryImpl {
  static const String formatVersion = '1.0';
  static const String defaultUserId = 'default-user';

  final Database _db;

  const ImportExportRepositoryImpl(this._db);

  /// Serialisasi sebuah deck (beserta cards active-nya) menjadi JSON string.
  ///
  /// Skema: { format_version, deck_name, deck_description, card_count,
  /// created_at, cards: [{ front, back, qari_id, harakat_preserved }] }.
  Future<String> exportDeckToJson(String deckId) async {
    final Map<String, Object?> payload = await exportDeckAsMap(deckId);
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  /// Serialisasi sebuah deck menjadi [Map] (dipakai bersama export/csv/zip).
  Future<Map<String, Object?>> exportDeckAsMap(String deckId) async {
    final List<Map<String, Object?>> deckRows = await _db.query(
      'decks',
      where: 'id = ? AND is_deleted = 0',
      whereArgs: <Object?>[deckId],
      limit: 1,
    );
    if (deckRows.isEmpty) {
      throw StateError('Deck not found: $deckId');
    }

    final Map<String, Object?> deck = deckRows.first;

    final List<Map<String, Object?>> cardRows = await _db.query(
      'cards',
      columns: const <String>[
        'front_text',
        'back_text',
        'qari_id',
        'harakat_preserved',
      ],
      where: 'deck_id = ? AND is_deleted = 0',
      whereArgs: <Object?>[deckId],
      orderBy: 'created_at_unix ASC',
    );

    return <String, Object?>{
      'format_version': formatVersion,
      'deck_name': deck['name'],
      'deck_description': deck['description'],
      'card_count': cardRows.length,
      'created_at': deck['created_at'],
      'cards': <Map<String, Object?>>[
        for (final Map<String, Object?> card in cardRows)
          <String, Object?>{
            'front': card['front_text'],
            'back': card['back_text'],
            'qari_id': card['qari_id'],
            'harakat_preserved': card['harakat_preserved'] == 1,
          },
      ],
    };
  }

  /// Cek apakah sebuah deck dengan nama [deckName] sudah ada (aktif).
  Future<bool> deckNameExists(String deckName) async {
    final List<Map<String, Object?>> rows = await _db.query(
      'decks',
      columns: const <String>['id'],
      where: 'name = ? AND is_deleted = 0',
      whereArgs: <Object?>[deckName],
      limit: 1,
    );
    return rows.isNotEmpty;
  }

  /// Import deck dari [jsonString] sebagai deck BARU (UUID baru).
  ///
  /// Conflict handling (F012): bila [deckName] sudah ada di DB, saat ini
  /// strategi yang diterapkan adalah 'new' (deck baru tetap dibuat dengan
  /// UUID baru; nama dibiarkan sama karena skema decks.name tidak UNIQUE).
  /// Tawaran merge/skip/overwrite melalui dialog konflik di-reserve untuk
  /// V1.1 (placeholder sementara).
  Future<ImportExportResult> importDeckFromJson(
    String jsonString,
    String? deckName,
  ) async {
    final Object? decoded;
    try {
      decoded = jsonDecode(jsonString);
    } on FormatException {
      throw const FormatException(
        'Invalid JSON: expected an object with "deck_name" and "cards".',
      );
    }

    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('JSON root must be an object.');
    }

    final Map<String, dynamic> payload = decoded;

    final String? payloadError = InputValidator.validateImportPayload(payload);
    if (payloadError != null) {
      throw FormatException(payloadError);
    }

    final String name = (deckName != null && deckName.trim().isNotEmpty)
        ? InputValidator.sanitizeDeckName(deckName)
        : InputValidator.sanitizeDeckName(
            payload['deck_name'] as String? ?? 'Imported Deck',
          );

    final Object? cardsValue = payload['cards'];
    if (cardsValue is! List) {
      throw const FormatException('"cards" must be an array.');
    }

    final bool existed = await deckNameExists(name);

    final DateTime now = DateTime.now();
    final String nowIso = now.toIso8601String();
    final int nowUnix = now.millisecondsSinceEpoch ~/ 1000;
    final String deckId = const Uuid().v4();

    int inserted = 0;
    await _db.transaction((Transaction txn) async {
      await txn.insert('decks', <String, Object?>{
        'id': deckId,
        'user_id': defaultUserId,
        'name': name,
        'description': payload['deck_description'],
        'category': payload['deck_category'],
        'total_cards': cardsValue.length,
        'due_cards': 0,
        'new_cards': cardsValue.length,
        'cards_reviewed_today': 0,
        'daily_limit_cards': 20,
        'fsrs_request_retention': 0.9,
        'fsrs_max_increase': 1.5,
        'deck_version': 1,
        'source_format': 'json',
        'id_sync_status': 'local',
        'created_at': nowIso,
        'updated_at': nowIso,
        'created_at_unix': nowUnix,
        'updated_at_unix': nowUnix,
        'is_deleted': 0,
      });

      final Batch batch = txn.batch();
      for (final Object? item in cardsValue) {
        if (item is! Map) {
          continue;
        }
        final Map<dynamic, dynamic> card = item;
        final String front = InputValidator.sanitizeCardText(
          _firstString(card, <String>['front', 'front_text']),
        );
        final String back = InputValidator.sanitizeCardText(
          _firstString(card, <String>['back', 'back_text']),
        );
        if (front.isEmpty && back.isEmpty) {
          continue;
        }

        batch.insert('cards', <String, Object?>{
          'id': const Uuid().v4(),
          'deck_id': deckId,
          'user_id': defaultUserId,
          'front_text': front,
          'back_text': back,
          'front_notes': card['front_notes'],
          'back_notes': card['back_notes'],
          'qari_id': card['qari_id'],
          'surah': card['surah'],
          'ayah_start': card['ayah_start'],
          'ayah_end': card['ayah_end'],
          'harakat_preserved': _toHarakatInt(card['harakat_preserved']),
          'fsrs_stability_days': 1.0,
          'fsrs_difficulty': 0.5,
          'fsrs_retention_prob': 0.95,
          'fsrs_reps': 0,
          'fsrs_lapses': 0,
          'is_new': 1,
          'is_suspended': 0,
          'is_buried': 0,
          'id_sync_status': 'local',
          'created_at': nowIso,
          'updated_at': nowIso,
          'created_at_unix': nowUnix,
          'updated_at_unix': nowUnix,
          'is_deleted': 0,
        });
        inserted++;
      }
      await batch.commit(noResult: true);
    });

    return ImportExportResult(
      deckId: deckId,
      deckName: name,
      cardsInserted: inserted,
      existed: existed,
    );
  }

  static String _firstString(
    Map<dynamic, dynamic> map,
    List<String> keys,
  ) {
    for (final String key in keys) {
      final Object? value = map[key];
      if (value is String) {
        return value;
      }
    }
    return '';
  }

  static int _toHarakatInt(Object? value) {
    if (value is bool) {
      return value ? 1 : 0;
    }
    if (value is num) {
      return value == 0 ? 0 : 1;
    }
    return 1;
  }
}