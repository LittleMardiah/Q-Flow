import 'package:sqflite/sqflite.dart';

import '../entities/card.dart';

class ReviewService {
  final Database _db;

  ReviewService(this._db);

  Future<List<Card>> getDueCards(String deckId) async {
    final int now = DateTime.now().millisecondsSinceEpoch ~/ 1000;

    final List<Map<String, Object?>> rows = await _db.query(
      'cards',
      where: '''
        deck_id = ?
        AND next_review_at_unix IS NOT NULL
        AND next_review_at_unix <= ?
        AND (frozen_until_unix IS NULL OR frozen_until_unix <= ?)
        AND is_suspended = 0
        AND is_buried = 0
        AND is_deleted = 0
      ''',
      whereArgs: <Object?>[deckId, now, now],
      orderBy: 'next_review_at_unix ASC',
    );

    return rows.map<Card>(_cardFromRow).toList();
  }

  Future<Card?> getNextCard(String deckId) async {
    final List<Card> due = await getDueCards(deckId);
    return due.isNotEmpty ? due.first : null;
  }

  Future<int> getCardsDueCount(String deckId) async {
    final int now = DateTime.now().millisecondsSinceEpoch ~/ 1000;

    final List<Map<String, Object?>> result = await _db.rawQuery(
      '''
      SELECT COUNT(*) as cnt FROM cards
      WHERE deck_id = ?
        AND next_review_at_unix IS NOT NULL
        AND next_review_at_unix <= ?
        AND (frozen_until_unix IS NULL OR frozen_until_unix <= ?)
        AND is_suspended = 0
        AND is_buried = 0
        AND is_deleted = 0
      ''',
      <Object?>[deckId, now, now],
    );

    return Sqflite.firstIntValue(result) ?? 0;
  }

  Card _cardFromRow(Map<String, Object?> row) {
    return Card(
      id: row['id'] as String,
      userId: row['user_id'] as String,
      stability: (row['fsrs_stability_days'] as num?)?.toDouble() ?? 1.0,
      difficulty: (row['fsrs_difficulty'] as num?)?.toDouble() ?? 0.5,
      retention: (row['fsrs_retention_prob'] as num?)?.toDouble() ?? 0.95,
      repetitions: row['fsrs_reps'] as int? ?? 0,
      dueDate: row['next_review_at_unix'] != null
          ? DateTime.fromMillisecondsSinceEpoch(
              (row['next_review_at_unix'] as int) * 1000,
            )
          : null,
    );
  }
}
