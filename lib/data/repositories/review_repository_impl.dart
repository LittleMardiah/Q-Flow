import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../../domain/entities/card.dart';
import '../../domain/entities/fsrs_result.dart';
import '../../domain/services/text_matcher_service.dart';
import '../../domain/usecases/amortisation_service.dart';
import '../../domain/usecases/fsrs_calculator.dart';

class ReviewUpdateResult {
  final String reviewId;
  final String cardId;
  final FSRSUpdateResult fsrsResult;
  final int? frozenUntilUnix;
  final int backlogCount;
  final String? userAnswer;
  final MatchResult? textMatchResult;

  const ReviewUpdateResult({
    required this.reviewId,
    required this.cardId,
    required this.fsrsResult,
    this.frozenUntilUnix,
    required this.backlogCount,
    this.userAnswer,
    this.textMatchResult,
  });
}

class ReviewSubmissionError implements Exception {
  final String message;

  const ReviewSubmissionError(this.message);

  @override
  String toString() => 'ReviewSubmissionError: $message';
}

/// Hasil tulis review di dalam satu transaksi, sebelum dipetakan kembali ke
/// [ReviewUpdateResult] di luar transaksi.
class _ReviewWriteResult {
  final String reviewId;
  final FSRSUpdateResult fsrsResult;
  final int? frozenUntilUnix;
  final int backlogCount;

  const _ReviewWriteResult({
    required this.reviewId,
    required this.fsrsResult,
    required this.frozenUntilUnix,
    required this.backlogCount,
  });
}

class ReviewRepositoryImpl {
  final Map<String, String> _expectedAnswers;

  final Database? _db;

  ReviewRepositoryImpl({Map<String, String>? expectedAnswers, this._db})
    : _expectedAnswers = expectedAnswers ?? <String, String>{};

  MatchResult validateAnswer(
    String cardId,
    String userAnswer, {
    String? expectedAnswer,
  }) {
    final resolvedExpected = expectedAnswer ?? _expectedAnswers[cardId];
    if (resolvedExpected == null) {
      throw ArgumentError(
        'No expected answer provided for card $cardId. '
        'Pass expectedAnswer or register via addExpectedAnswer().',
      );
    }
    return TextMatcher.match(userAnswer, resolvedExpected);
  }

  bool registerExpectedAnswer(String cardId, String expectedAnswer) {
    _expectedAnswers[cardId] = expectedAnswer;
    return true;
  }

  String? expectedAnswerOf(Card card) => _expectedAnswers[card.id];

  /// Menyimpan satu review secara atomik.
  ///
  /// Pembacaan kartu, hitung backlog, tulis `reviews`, update FSRS kartu, dan
  /// hitung ulang statistik deck berada dalam satu transaksi. Dengan begitu dua
  /// submit yang berdekatan tidak saling menimpa nilai FSRS lama (lost update),
  /// dan kartu yang di-soft-delete di tengah proses tidak menghasilkan review
  /// yatim. Skor di luar 0..5 ditolak sebelum menyentuh database agar state
  /// FSRS tidak pernah korup.
  Future<ReviewUpdateResult> submitReview({
    required String cardId,
    required int userScore,
    required MatchResult? textMatchResult,
    String? userAnswer,
  }) async {
    final Database? db = _db;
    if (db == null) {
      throw const ReviewSubmissionError(
        'ReviewRepositoryImpl must be constructed with a Database to submit '
        'a review.',
      );
    }
    final String normalizedCardId = cardId.trim();
    if (normalizedCardId.isEmpty) {
      throw const ReviewSubmissionError('Card id must not be empty.');
    }
    if (userScore < 0 || userScore > 5) {
      throw ReviewSubmissionError(
        'Score must be between 0 and 5 (got $userScore).',
      );
    }

    final DateTime now = DateTime.now();

    try {
      final _ReviewWriteResult
      written = await db.transaction<_ReviewWriteResult>((
        Transaction txn,
      ) async {
        final List<Map<String, Object?>> cardRows = await txn.query(
          'cards',
          where: 'id = ? AND is_deleted = 0',
          whereArgs: <Object?>[normalizedCardId],
          limit: 1,
        );
        if (cardRows.isEmpty) {
          throw ReviewSubmissionError('Card not found: $normalizedCardId');
        }

        final Map<String, Object?> cardRow = cardRows.first;
        // Data legacy/restore rusak tidak boleh melempar TypeError sebelum
        // transaksi sempat memberi error yang bisa ditampilkan UI.
        final String deckId = _stringOr(cardRow['deck_id'], '');
        final String rawUserId = _stringOr(cardRow['user_id'], '');
        final String userId = rawUserId.trim().isEmpty
            ? 'default-user'
            : rawUserId;
        final Card card = _cardFromRow(cardRow);

        final int nowUnix = now.millisecondsSinceEpoch ~/ 1000;
        final String nowIso = now.toIso8601String();

        final FSRSUpdateResult fsrsResult = _computeFSUPdate(
          card,
          now,
          userScore,
        );

        final int backlogCount = await _countOverdueCards(txn, deckId, nowUnix);
        int? frozenUntilUnix;
        if (backlogCount > 50) {
          frozenUntilUnix = AmortisationService.calculateFrozenUntil(
            backlogCount,
            now,
          );
        }

        final String reviewId = const Uuid().v4();

        await txn.insert('reviews', <String, Object?>{
          'id': reviewId,
          'card_id': normalizedCardId,
          'deck_id': deckId,
          'user_id': userId,
          'review_date': _toReviewDate(now),
          'review_datetime': nowIso,
          'review_datetime_unix': nowUnix,
          'score': userScore,
          'score_label': _scoreLabel(userScore),
          'review_type': 'normal',
          'text_input': userAnswer,
          'text_expected': textMatchResult?.cleanedExpected,
          'levenshtein_distance': textMatchResult?.distance,
          'levenshtein_ratio': textMatchResult?.ratio,
          'harakat_stripped_match': textMatchResult?.isMatch == true ? 1 : 0,
          'fsrs_stability_before': card.stability,
          'fsrs_difficulty_before': card.difficulty,
          'fsrs_stability_after': fsrsResult.newStability,
          'fsrs_difficulty_after': fsrsResult.newDifficulty,
          'fsrs_next_interval_days': fsrsResult.newInterval.toDouble(),
          'id_sync_status': 'local',
          'created_at': nowIso,
          'updated_at': nowIso,
          'created_at_unix': nowUnix,
          'updated_at_unix': nowUnix,
          'is_deleted': 0,
        });

        await txn.update(
          'cards',
          <String, Object?>{
            'fsrs_stability_days': fsrsResult.newStability,
            'fsrs_difficulty': fsrsResult.newDifficulty,
            'fsrs_retention_prob': fsrsResult.newRetention,
            'fsrs_reps': fsrsResult.newRepetitions,
            'next_review_at': fsrsResult.nextDueDate.toIso8601String(),
            'next_review_at_unix':
                fsrsResult.nextDueDate.millisecondsSinceEpoch ~/ 1000,
            'last_review_at': nowIso,
            'last_review_at_unix': nowUnix,
            'is_new': 0,
            'frozen_until': frozenUntilUnix != null
                ? DateTime.fromMillisecondsSinceEpoch(frozenUntilUnix * 1000)
                      .toIso8601String()
                : null,
            'frozen_until_unix': frozenUntilUnix,
            'frozen_reason': frozenUntilUnix != null
                ? 'backlog_amortisation'
                : null,
            'updated_at': nowIso,
            'updated_at_unix': nowUnix,
          },
          where: 'id = ?',
          whereArgs: <Object?>[normalizedCardId],
        );

        await _updateDeckStats(txn, deckId, nowIso, nowUnix);

        return _ReviewWriteResult(
          reviewId: reviewId,
          fsrsResult: fsrsResult,
          frozenUntilUnix: frozenUntilUnix,
          backlogCount: backlogCount,
        );
      });

      return ReviewUpdateResult(
        reviewId: written.reviewId,
        cardId: normalizedCardId,
        fsrsResult: written.fsrsResult,
        frozenUntilUnix: written.frozenUntilUnix,
        backlogCount: written.backlogCount,
        userAnswer: userAnswer,
        textMatchResult: textMatchResult,
      );
    } on ReviewSubmissionError {
      rethrow;
    } on Exception catch (e) {
      throw ReviewSubmissionError('Failed to submit review: $e');
    }
  }

  FSRSUpdateResult _computeFSUPdate(Card card, DateTime now, int userScore) {
    final double newStability = FSRSCalculator.calculateStability(
      card.stability,
      userScore,
      card.difficulty,
      card.retention,
    );

    final double newDifficulty = FSRSCalculator.calculateDifficulty(
      card.difficulty,
      userScore,
    );

    // TD-QF-023: elapsedDays masih 0.0 (belum memakai waktu tempuh nyata),
    // sehingga retention turun konstan 0.05 per review. Ini perilaku MVP
    // yang disengajakan sampai formula FSRS tervalidasi diadopsi.
    final double newRetention = FSRSCalculator.calculateRetention(
      card.retention,
      0.0,
      newStability,
    );

    final int newInterval = FSRSCalculator.calculateInterval(
      userScore,
      newStability,
    );

    final int oldRepetitions = card.repetitions;
    final int newRepetitions = userScore >= 3 ? oldRepetitions + 1 : 0;

    final DateTime nextDueDate = now.add(Duration(days: newInterval));

    return FSRSUpdateResult(
      cardId: card.id,
      newStability: newStability,
      newDifficulty: newDifficulty,
      newRetention: newRetention,
      newInterval: newInterval,
      newRepetitions: newRepetitions,
      nextDueDate: nextDueDate,
    );
  }

  Future<int> _countOverdueCards(
    DatabaseExecutor db,
    String deckId,
    int nowUnix,
  ) async {
    if (deckId.trim().isEmpty) {
      return 0;
    }
    final List<Map<String, Object?>> result = await db.rawQuery(
      '''
      SELECT COUNT(*) as cnt FROM cards
      WHERE deck_id = ?
        AND next_review_at_unix IS NOT NULL
        AND next_review_at_unix <= ?
        AND is_deleted = 0
      ''',
      <Object?>[deckId, nowUnix],
    );
    return Sqflite.firstIntValue(result) ?? 0;
  }

  Future<void> _updateDeckStats(
    Transaction txn,
    String deckId,
    String nowIso,
    int nowUnix,
  ) async {
    // Deck yang hilang/rusak tidak boleh membatalkan review yang sudah tercatat;
    // update tanpa baris cocok cukup menjadi no-op.
    if (deckId.trim().isEmpty) {
      return;
    }
    // Audit 2026-11-20: sebelumnya kolom ini diisi TOTAL review sepanjang
    // masa (bukan hari ini). Sekarang hanya review dengan review_date hari
    // ini, dan counter denormalisasi deck dihitung ulang dari cards.
    final String today = nowIso.substring(0, 10);
    final List<Map<String, Object?>> reviewRows = await txn.rawQuery(
      '''
      SELECT COUNT(*) as total_reviews
      FROM reviews
      WHERE deck_id = ? AND review_date = ? AND is_deleted = 0
      ''',
      <Object?>[deckId, today],
    );
    final int reviewedToday =
        (reviewRows.first['total_reviews'] as num?)?.toInt() ?? 0;

    final List<Map<String, Object?>> cardRows = await txn.rawQuery(
      '''
      SELECT
        COUNT(*) as total_cards,
        SUM(CASE WHEN is_new = 1 THEN 1 ELSE 0 END) as new_cards,
        SUM(CASE WHEN is_new = 0
                  AND next_review_at_unix IS NOT NULL
                  AND next_review_at_unix <= ?
                  AND (frozen_until_unix IS NULL OR frozen_until_unix <= ?)
                 THEN 1 ELSE 0 END) as due_cards
      FROM cards
      WHERE deck_id = ? AND is_deleted = 0
        AND is_suspended = 0 AND is_buried = 0
      ''',
      <Object?>[nowUnix, nowUnix, deckId],
    );
    final Map<String, Object?> counts = cardRows.first;

    await txn.update(
      'decks',
      <String, Object?>{
        'total_cards': (counts['total_cards'] as num?)?.toInt() ?? 0,
        'due_cards': (counts['due_cards'] as num?)?.toInt() ?? 0,
        'new_cards': (counts['new_cards'] as num?)?.toInt() ?? 0,
        'cards_reviewed_today': reviewedToday,
        'updated_at': nowIso,
        'updated_at_unix': nowUnix,
      },
      where: 'id = ?',
      whereArgs: <Object?>[deckId],
    );
  }

  static String _toReviewDate(DateTime date) {
    final String y = date.year.toString().padLeft(4, '0');
    final String m = date.month.toString().padLeft(2, '0');
    final String d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static String _scoreLabel(int score) {
    switch (score) {
      case 5:
        return 'Easy';
      case 4:
        return 'Good';
      case 3:
        return 'Hard';
      case 2:
        return 'Hard';
      case 1:
        return 'Again';
      case 0:
      default:
        return 'Again';
    }
  }

  static Card _cardFromRow(Map<String, Object?> row) {
    final String userId = _stringOr(row['user_id'], '');
    return Card(
      id: _stringOr(row['id'], ''),
      userId: userId.trim().isEmpty ? 'default-user' : userId,
      stability: _finiteDouble(row['fsrs_stability_days'], 1.0),
      difficulty: _finiteDouble(row['fsrs_difficulty'], 0.5),
      retention: _finiteDouble(row['fsrs_retention_prob'], 0.95),
      repetitions: _finiteInt(row['fsrs_reps'], 0),
      dueDate: _parseUnix(row['next_review_at_unix']),
    );
  }

  static String _stringOr(Object? value, String fallback) {
    return value is String ? value : fallback;
  }

  static double _finiteDouble(Object? value, double fallback) {
    if (value is! num) {
      return fallback;
    }
    final double parsed = value.toDouble();
    return parsed.isFinite ? parsed : fallback;
  }

  static int _finiteInt(Object? value, int fallback) {
    if (value is! num || !value.isFinite) {
      return fallback;
    }
    return value.toInt();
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
