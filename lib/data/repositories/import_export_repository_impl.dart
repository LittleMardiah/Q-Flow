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

class _DeckCounters {
  final int totalCards;
  final int dueCards;
  final int newCards;

  const _DeckCounters({
    required this.totalCards,
    required this.dueCards,
    required this.newCards,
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

  /// Serialisasi sebuah deck menjadi CSV string.
  ///
  /// Format: baris header `front_text,back_text,qari_id,harakat_preserved`
  /// diikuti satu baris per card aktif. Field yang mengandung koma, tanda
  /// kutip ganda, atau newline di-escape dengan aturan CSV (RFC 4180).
  Future<String> exportDeckToCsv(String deckId) async {
    final List<Map<String, Object?>> deckRows = await _db.query(
      'decks',
      where: 'id = ? AND is_deleted = 0',
      whereArgs: <Object?>[deckId],
      limit: 1,
    );
    if (deckRows.isEmpty) {
      throw StateError('Deck not found: $deckId');
    }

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

    final StringBuffer buffer = StringBuffer(
      'front_text,back_text,qari_id,harakat_preserved\n',
    );
    for (final Map<String, Object?> card in cardRows) {
      buffer
        ..write(_csvField(card['front_text']))
        ..write(',')
        ..write(_csvField(card['back_text']))
        ..write(',')
        ..write(_csvField(card['qari_id']))
        ..write(',')
        ..write(_csvField(card['harakat_preserved']))
        ..write('\n');
    }
    return buffer.toString();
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

  /// Kembalikan id deck aktif dengan nama [deckName], atau null bila tidak ada.
  Future<String?> findActiveDeckIdByName(String deckName) async {
    final List<Map<String, Object?>> rows = await _db.query(
      'decks',
      columns: const <String>['id'],
      where: 'name = ? AND is_deleted = 0',
      whereArgs: <Object?>[deckName],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first['id'] as String;
  }

  /// Cek konflik nama untuk import (TD-QF-016).
  ///
  /// Mengembalikan id deck aktif yang memakai nama hasil resolusi yang sama
  /// dengan [importDeckFromJson] bila sudah ada; null bila nama bersih.
  Future<String?> findConflictingDeckId(
    String jsonString,
    String? deckName,
  ) async {
    final Map<String, dynamic> payload = _decodePayload(jsonString);
    final String name = _resolveDeckName(payload, deckName);
    return findActiveDeckIdByName(name);
  }

  /// Import deck dari [jsonString] sebagai deck BARU (UUID baru).
  ///
  /// Conflict handling (F012/TD-QF-016): pemanggil menentukan strategi.
  /// Metode ini selalu membuat deck baru dengan UUID baru. Strategi
  /// merge/skip/overwrite diekspos via [findConflictingDeckId] +
  /// [importDeckMerged] + [importDeckOverwrite] (dipakai oleh dialog konflik
  /// di ImportExportScreen).
  Future<ImportExportResult> importDeckFromJson(
    String jsonString,
    String? deckName,
  ) async {
    final Map<String, dynamic> payload = _decodePayload(jsonString);

    final String name = _resolveDeckName(payload, deckName);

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
        // Counter diisi ulang dari jumlah card yang benar-benar lolos
        // validasi setelah batch insert (bukan panjang array mentah).
        'total_cards': 0,
        'due_cards': 0,
        'new_cards': 0,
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
      inserted = _enqueueCardInserts(
        batch,
        cardsValue,
        deckId,
        nowIso,
        nowUnix,
      );
      await batch.commit(noResult: true);

      // Card baru dijadwalkan due sekarang agar langsung muncul di alur
      // review (sebelum audit, next_review_at_unix NULL -> card hasil import
      // tidak pernah bisa direview). due_cards tetap 0 mengikuti konvensi
      // schema/seed: kartu baru dihitung di new_cards, due_cards hanya untuk
      // kartu non-new yang sudah jatuh tempo.
      await txn.update(
        'decks',
        <String, Object?>{
          'total_cards': inserted,
          'due_cards': 0,
          'new_cards': inserted,
          'updated_at': nowIso,
          'updated_at_unix': nowUnix,
        },
        where: 'id = ?',
        whereArgs: <Object?>[deckId],
      );
    });

    return ImportExportResult(
      deckId: deckId,
      deckName: name,
      cardsInserted: inserted,
      existed: existed,
    );
  }

  /// Merge (kombinasi) import: tambahkan semua card dari [jsonString] ke deck
  /// aktif [targetDeckId] yang sudah ada (nama sama), lalu perbarui counter
  /// denormalisasi decks. Tidak membuat deck baru (TD-QF-016).
  Future<ImportExportResult> importDeckMerged(
    String jsonString,
    String? deckName, {
    required String targetDeckId,
  }) async {
    final Map<String, dynamic> payload = _decodePayload(jsonString);
    final Object? cardsValue = payload['cards'];
    if (cardsValue is! List) {
      throw const FormatException('"cards" must be an array.');
    }
    final String name = _resolveDeckName(payload, deckName);

    final DateTime now = DateTime.now();
    final String nowIso = now.toIso8601String();
    final int nowUnix = now.millisecondsSinceEpoch ~/ 1000;

    int inserted = 0;
    await _db.transaction((Transaction txn) async {
      final _DeckCounters? existing = await _readDeckCounters(
        txn,
        targetDeckId,
      );
      if (existing == null) {
        throw StateError('Deck not found: $targetDeckId');
      }

      final Batch batch = txn.batch();
      inserted = _enqueueCardInserts(
        batch,
        cardsValue,
        targetDeckId,
        nowIso,
        nowUnix,
      );
      await batch.commit(noResult: true);

      if (inserted > 0) {
        await txn.update(
          'decks',
          <String, Object?>{
            'total_cards': existing.totalCards + inserted,
            'due_cards': existing.dueCards,
            'new_cards': existing.newCards + inserted,
            'updated_at': nowIso,
            'updated_at_unix': nowUnix,
          },
          where: 'id = ?',
          whereArgs: <Object?>[targetDeckId],
        );
      }
    });

    return ImportExportResult(
      deckId: targetDeckId,
      deckName: name,
      cardsInserted: inserted,
      existed: true,
    );
  }

  /// Overwrite: soft-delete deck aktif [targetDeckId] beserta card-nya,
  /// lalu import deck baru (UUID baru) dari [jsonString] (TD-QF-016).
  Future<ImportExportResult> importDeckOverwrite(
    String jsonString,
    String? deckName, {
    required String targetDeckId,
  }) async {
    final int nowUnix = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final String nowIso = DateTime.now().toIso8601String();

    await _db.transaction((Transaction txn) async {
      await txn.update(
        'cards',
        <String, Object?>{
          'is_deleted': 1,
          'updated_at': nowIso,
          'updated_at_unix': nowUnix,
        },
        where: 'deck_id = ? AND is_deleted = 0',
        whereArgs: <Object?>[targetDeckId],
      );
      await txn.update(
        'decks',
        <String, Object?>{
          'is_deleted': 1,
          'updated_at': nowIso,
          'updated_at_unix': nowUnix,
        },
        where: 'id = ?',
        whereArgs: <Object?>[targetDeckId],
      );
    });

    return importDeckFromJson(jsonString, deckName);
  }

  /// Decode + validasi payload import; melempar FormatException bila invalid.
  static Map<String, dynamic> _decodePayload(String jsonString) {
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
    return payload;
  }

  /// Resolusi nama deck (prioritas overrideName, fallback payload deck_name,
  /// fallback 'Imported Deck') — identik di semua jalur import.
  static String _resolveDeckName(
    Map<String, dynamic> payload,
    String? deckName,
  ) {
    return (deckName != null && deckName.trim().isNotEmpty)
        ? InputValidator.sanitizeDeckName(deckName)
        : InputValidator.sanitizeDeckName(
            payload['deck_name'] as String? ?? 'Imported Deck',
          );
  }

  /// Baca counter denormalisasi deck; null bila deck tidak ditemukan.
  static Future<_DeckCounters?> _readDeckCounters(
    DatabaseExecutor executor,
    String deckId,
  ) async {
    final List<Map<String, Object?>> deckRows = await executor.query(
      'decks',
      columns: const <String>['total_cards', 'due_cards', 'new_cards'],
      where: 'id = ? AND is_deleted = 0',
      whereArgs: <Object?>[deckId],
      limit: 1,
    );
    if (deckRows.isEmpty) {
      return null;
    }
    final Map<String, Object?> row = deckRows.first;
    return _DeckCounters(
      totalCards: (row['total_cards'] as num?)?.toInt() ?? 0,
      dueCards: (row['due_cards'] as num?)?.toInt() ?? 0,
      newCards: (row['new_cards'] as num?)?.toInt() ?? 0,
    );
  }

  /// Enqueue INSERT cards dari payload ke [Batch]; mengembalikan jumlah card
  /// yang benar-benar dimasukkan.
  static int _enqueueCardInserts(
    Batch batch,
    List<Object?> cards,
    String deckId,
    String nowIso,
    int nowUnix,
  ) {
    int inserted = 0;
    for (final Object? item in cards) {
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
        'next_review_at': nowIso,
        'next_review_at_unix': nowUnix,
        'id_sync_status': 'local',
        'created_at': nowIso,
        'updated_at': nowIso,
        'created_at_unix': nowUnix,
        'updated_at_unix': nowUnix,
        'is_deleted': 0,
      });
      inserted++;
    }
    return inserted;
  }

  static String _firstString(Map<dynamic, dynamic> map, List<String> keys) {
    for (final String key in keys) {
      final Object? value = map[key];
      if (value is String) {
        return value;
      }
    }
    return '';
  }

  /// Escape field CSV (RFC 4180): bungkus dengan tanda kutip ganda bila
  /// mengandung koma, tanda kutip, atau newline; kutip ganda di-double-kan.
  static String _csvField(Object? value) {
    final String raw = value?.toString() ?? '';
    final bool needsQuotes =
        raw.contains(',') ||
        raw.contains('"') ||
        raw.contains('\n') ||
        raw.contains('\r');
    if (!needsQuotes) {
      return raw;
    }
    return '"${raw.replaceAll('"', '""')}"';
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
