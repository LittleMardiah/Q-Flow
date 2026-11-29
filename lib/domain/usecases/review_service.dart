import 'package:sqflite/sqflite.dart';

import '../entities/card.dart';

class ReviewService {
  final Database _db;

  ReviewService(this._db);

  static const String _dueWhere = '''
        deck_id = ?
        AND TRIM(id) <> ''
        AND next_review_at_unix IS NOT NULL
        AND next_review_at_unix <= ?
        AND (frozen_until_unix IS NULL OR frozen_until_unix <= ?)
        AND is_suspended = 0
        AND is_buried = 0
        AND is_deleted = 0
      ''';

  /// Kartu due diurutkan paling lama jatuh tempo lebih dulu, dengan `id`
  /// sebagai tie-break agar dua kartu berjadwal sama tidak bertukar urutan
  /// antar query (antrean review deterministik).
  ///
  /// [limit] opsional untuk pemanggil yang hanya butuh sebagian antrean; nilai
  /// di bawah 1 dijepit ke 1 agar tidak membentuk query tanpa baris.
  Future<List<Card>> getDueCards(String deckId, {int? limit}) async {
    final String normalizedDeckId = deckId.trim();
    if (normalizedDeckId.isEmpty) {
      return const <Card>[];
    }
    final int now = _nowUnix();
    final List<Map<String, Object?>> rows = await _db.query(
      'cards',
      where: _dueWhere,
      whereArgs: <Object?>[normalizedDeckId, now, now],
      orderBy: 'next_review_at_unix ASC, id ASC',
      limit: limit == null ? null : (limit < 1 ? 1 : limit),
    );

    final List<Card> cards = <Card>[];
    for (final Map<String, Object?> row in rows) {
      final Card? card = _cardFromRow(row);
      if (card != null) {
        cards.add(card);
      }
    }
    return cards;
  }

  /// Hanya membaca satu baris: antrean dapat berisi ribuan kartu sementara
  /// layar review hanya membutuhkan kartu paling lama jatuh tempo.
  Future<Card?> getNextCard(String deckId) async {
    final List<Card> due = await getDueCards(deckId, limit: 1);
    return due.isEmpty ? null : due.first;
  }

  Future<int> getCardsDueCount(String deckId) async {
    final String normalizedDeckId = deckId.trim();
    if (normalizedDeckId.isEmpty) {
      return 0;
    }
    final int now = _nowUnix();

    final List<Map<String, Object?>> result = await _db.rawQuery(
      '''
      SELECT COUNT(*) as cnt FROM cards
      WHERE deck_id = ?
        AND TRIM(id) <> ''
        AND next_review_at_unix IS NOT NULL
        AND next_review_at_unix <= ?
        AND (frozen_until_unix IS NULL OR frozen_until_unix <= ?)
        AND is_suspended = 0
        AND is_buried = 0
        AND is_deleted = 0
      ''',
      <Object?>[normalizedDeckId, now, now],
    );

    return Sqflite.firstIntValue(result) ?? 0;
  }

  static int _nowUnix() => DateTime.now().millisecondsSinceEpoch ~/ 1000;

  /// Baris rusak (id kosong atau tanggal bukan angka) tidak boleh membuat
  /// seluruh antrean gagal dimuat: baris tanpa id dilewati, tanggal tak
  /// terbaca jatuh ke `null` sehingga kartu tetap dapat direview.
  static Card? _cardFromRow(Map<String, Object?> row) {
    final String id = (row['id'] as String? ?? '').trim();
    if (id.isEmpty) {
      return null;
    }
    return Card(
      id: id,
      userId: (row['user_id'] as String? ?? '').trim().isEmpty
          ? 'default-user'
          : row['user_id'] as String,
      stability: (row['fsrs_stability_days'] as num?)?.toDouble() ?? 1.0,
      difficulty: (row['fsrs_difficulty'] as num?)?.toDouble() ?? 0.5,
      retention: (row['fsrs_retention_prob'] as num?)?.toDouble() ?? 0.95,
      repetitions: (row['fsrs_reps'] as num?)?.toInt() ?? 0,
      dueDate: _parseUnix(row['next_review_at_unix']),
    );
  }

  static DateTime? _parseUnix(Object? raw) {
    if (raw is num) {
      return DateTime.fromMillisecondsSinceEpoch(raw.toInt() * 1000);
    }
    if (raw is String) {
      final int? parsed = int.tryParse(raw.trim());
      if (parsed != null) {
        return DateTime.fromMillisecondsSinceEpoch(parsed * 1000);
      }
    }
    return null;
  }
}
