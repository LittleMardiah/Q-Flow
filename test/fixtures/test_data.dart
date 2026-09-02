import 'package:q_flow/domain/entities/card.dart';
import 'package:q_flow/seeds/seed_database.dart';

/// Test fixtures Phase 1 (Roadmap Hari 9).
///
/// Data fixture kanonik (3 decks, 225 cards, 5 qaris) didefinisikan di
/// `lib/seeds/seed_database.dart` (satu sumber kebenaran; test/ tidak boleh
/// di-import dari lib/, dan lib/ juga tidak boleh bergantung ke test/).
/// File ini me-export fixture tersebut dan menyediakan helper typed untuk
/// dipakai oleh integration test dan benchmark test.
export 'package:q_flow/seeds/seed_database.dart';

/// Jumlah decks yang diharapkan setelah seed pada schema baru.
const int fixtureDeckCount = 3;

/// Jumlah cards yang diharapkan setelah seed: 50 + 100 + 75 = 225.
const int fixtureCardCount = SeedDatabase.sampleCardCount;

/// Jumlah qaris yang diharapkan setelah seed (3 dari schema + 2 tambahan).
const int fixtureQariCount = 5;

/// Membangun domain [Card] dari sebuah baris tabel `cards` hasil fixture
/// agar test bisa menguji [FSRSCalculator] terhadap data riil.
Card cardFromFixtureRow(Map<String, Object?> row) {
  final String id = row['id'] as String;
  final double stability =
      (row['fsrs_stability_days'] as num?)?.toDouble() ?? 1.0;
  final double difficulty =
      (row['fsrs_difficulty'] as num?)?.toDouble() ?? 0.5;
  final double retention =
      (row['fsrs_retention_prob'] as num?)?.toDouble() ?? 0.95;
  final int repetitions = row['fsrs_reps'] as int? ?? 0;
  final int? nextReviewUnix = row['next_review_at_unix'] as int?;

  return Card(
    id: id,
    userId: SeedDatabase.defaultUserId,
    stability: stability,
    difficulty: difficulty,
    retention: retention,
    repetitions: repetitions,
    dueDate: nextReviewUnix == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(nextReviewUnix * 1000),
  );
}

/// Memetakan nomor card global (1-225) ke deck id-nya.
///
/// Card 1-50  -> deck-quranic
/// Card 51-150 -> deck-english
/// Card 151-225 -> deck-science
String deckIdForCardGlobalIndex(int globalIndex) {
  if (globalIndex <= SeedDatabase.quranDeckCards) {
    return SeedDatabase.deckQuranId;
  }
  if (globalIndex <=
      SeedDatabase.quranDeckCards + SeedDatabase.englishDeckCards) {
    return SeedDatabase.deckEnglishId;
  }
  return SeedDatabase.deckScienceId;
}