import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/statistics_repository_impl.dart';
import 'package:q_flow/data/repositories/study_repository_impl.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../widget/db_test_utils.dart';

/// Audit fitur target/progres harian yang sudah ada.
///
/// Tidak ada setting "target harian" terpisah di aplikasi; progres harian
/// direpresentasikan oleh (a) riwayat sesi Study hari ini dan (b) streak
/// review harian. Test ini mengunci keduanya agar tetap bertambah saat sesi
/// selesai dan ter-reset saat hari terlewat.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Database db;

  setUp(() async {
    db = await openTestDatabase();
  });

  tearDown(() async {
    await db.close();
  });

  String dateKey(DateTime day) {
    final String m = day.month.toString().padLeft(2, '0');
    final String d = day.day.toString().padLeft(2, '0');
    return '${day.year}-$m-$d';
  }

  test(
    'progres harian bertambah saat sesi selesai tanpa menggandakan hari',
    () async {
      final StudyRepositoryImpl sessions = StudyRepositoryImpl(db);

      StudyProgressStats before = await sessions.getStats();
      expect(before.totalSessions, 0);
      expect(before.activeDays, 0);

      await sessions.recordSession(
        kind: 'quran',
        contentKey: '1:1',
        title: 'Al-Fatihah : 1',
        score: 2,
      );
      StudyProgressStats afterOne = await sessions.getStats();
      expect(afterOne.totalSessions, 1);
      expect(afterOne.activeDays, 1);

      await sessions.recordSession(
        kind: 'tajwid',
        contentKey: 'tajwid:1:1',
        title: 'Al-Fatihah : 1 · Ghunnah',
        score: 3,
      );
      StudyProgressStats afterTwo = await sessions.getStats();
      expect(afterTwo.totalSessions, 2);
      expect(
        afterTwo.activeDays,
        1,
        reason: 'dua sesi di hari sama tetap 1 hari',
      );
      expect(afterTwo.veryStrong, 1);
      expect(afterTwo.fairlyStrong, 1);
    },
  );

  test('streak harian berlanjut dan ter-reset saat hari terlewat', () async {
    final StatisticsRepositoryImpl stats = StatisticsRepositoryImpl(db);
    final DateTime now = DateTime.now();
    final DateTime today = DateTime.utc(now.year, now.month, now.day);
    final DateTime yesterday = today.subtract(const Duration(days: 1));
    final DateTime twoDaysAgo = today.subtract(const Duration(days: 2));

    await insertDeck(db, id: 'deck-a', name: 'Deck A', totalCards: 1);
    await insertCard(
      db,
      id: 'card-a',
      deckId: 'deck-a',
      frontText: 'front',
      backText: 'back',
    );
    await insertReview(
      db,
      id: 'review-1',
      cardId: 'card-a',
      deckId: 'deck-a',
      score: 3,
      reviewDate: dateKey(yesterday),
    );
    await insertReview(
      db,
      id: 'review-2',
      cardId: 'card-a',
      deckId: 'deck-a',
      score: 3,
      reviewDate: dateKey(today),
    );

    DailyStreakResult active = await stats.getDailyStreak();
    expect(active.currentStreak, 2);
    expect(active.longestStreak, 2);

    // Hari ini belum review, tetapi kemarin ada: streak masih hidup.
    await db.delete(
      'reviews',
      where: 'id = ?',
      whereArgs: <Object?>['review-2'],
    );
    active = await stats.getDailyStreak();
    expect(active.currentStreak, 1);
    expect(active.longestStreak, 1);

    // Lewat satu hari penuh tanpa review: streak harus reset ke 0.
    await db.delete('reviews');
    await insertReview(
      db,
      id: 'review-old',
      cardId: 'card-a',
      deckId: 'deck-a',
      score: 3,
      reviewDate: dateKey(twoDaysAgo),
    );
    final DailyStreakResult stale = await stats.getDailyStreak();
    expect(stale.currentStreak, 0);
    expect(stale.longestStreak, 1);
  });
}
