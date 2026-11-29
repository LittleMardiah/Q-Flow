import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/corpus/qflow_corpus.dart';
import 'package:q_flow/data/corpus/tajwid_catalog.dart';
import 'package:q_flow/data/repositories/quran_memorization_store.dart';
import 'package:q_flow/data/repositories/review_repository_impl.dart';
import 'package:q_flow/data/repositories/study_repository_impl.dart';
import 'package:q_flow/domain/entities/card.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/domain/services/vocabulary_quiz.dart';
import 'package:q_flow/domain/usecases/quran_memorized_navigation.dart';
import 'package:q_flow/domain/usecases/quran_priority_navigation.dart';
import 'package:q_flow/domain/usecases/quran_session_position.dart';
import 'package:q_flow/domain/usecases/review_service.dart';
import 'package:q_flow/domain/usecases/tajwid_quiz_builder.dart';
import 'package:q_flow/domain/usecases/tajwid_quiz_review.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../widget/db_test_utils.dart';

/// Putaran 60 — E2E gabungan repository review + transisi kuis/sesi.
///
/// Alur nyata: antrean review diproses beruntun hingga kosong sambil menyimpan
/// sesi latihan Vocabulary/Tajwid/Quran ke `study_sessions`, lalu memastikan
/// tidak ada baris ganda, statistik deck konsisten, dan seluruh transisi tetap
/// deterministik saat dipanggil cepat/berulang.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Database db;
  late StudyRepositoryImpl study;
  late ReviewService reviewService;
  late ReviewRepositoryImpl reviewRepo;
  late int nowUnix;

  setUp(() async {
    db = await openTestDatabase();
    study = StudyRepositoryImpl(db);
    reviewService = ReviewService(db);
    reviewRepo = ReviewRepositoryImpl(db: db);
    nowUnix = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    await study.ensureSchema();
    await insertDeck(db, id: 'deck-e2e', name: 'Deck E2E');
  });

  tearDown(() async {
    await db.close();
  });

  Future<int> countRows(String table) async {
    final List<Map<String, Object?>> rows = await db.rawQuery(
      'SELECT COUNT(*) AS c FROM $table',
    );
    return (rows.first['c'] as num).toInt();
  }

  Future<void> insertCards(int total) async {
    final Batch batch = db.batch();
    for (int i = 0; i < total; i++) {
      final String id = 'e2e-${i.toString().padLeft(3, '0')}';
      batch.insert('cards', <String, Object?>{
        'id': id,
        'deck_id': 'deck-e2e',
        'user_id': 'default-user',
        'front_text': 'Depan $id',
        'back_text': 'Belakang $id',
        'fsrs_stability_days': 1.0,
        'fsrs_difficulty': 0.5,
        'fsrs_retention_prob': 0.95,
        'fsrs_reps': 1,
        'next_review_at_unix': nowUnix - 7200 + i,
        'is_new': 0,
        'created_at': DateTime.now().toIso8601String(),
        'updated_at': DateTime.now().toIso8601String(),
        'created_at_unix': nowUnix,
        'updated_at_unix': nowUnix,
      });
    }
    await batch.commit(noResult: true);
  }

  test(
    'antrean review 60 kartu terkuras tanpa duplikat, statistik deck stabil',
    () async {
      await insertCards(60);
      expect(await reviewService.getCardsDueCount('deck-e2e'), 60);

      int successful = 0;
      for (int i = 0; i < 60; i++) {
        final Card? next = await reviewService.getNextCard('deck-e2e');
        expect(next, isNotNull, reason: 'kartu ke-${i + 1} harus tersedia');

        if (i == 10) {
          for (final int badScore in <int>[-3, 6, 42]) {
            await expectLater(
              reviewRepo.submitReview(
                cardId: next!.id,
                userScore: badScore,
                textMatchResult: null,
              ),
              throwsA(isA<ReviewSubmissionError>()),
            );
          }
        }

        await reviewRepo.submitReview(
          cardId: next!.id,
          userScore: i % 6,
          textMatchResult: null,
        );
        successful++;
      }

      expect(successful, 60);
      expect(await countRows('reviews'), 60, reason: 'satu review per aksi');
      expect(await reviewService.getCardsDueCount('deck-e2e'), 0);
      expect(await reviewService.getNextCard('deck-e2e'), isNull);
      expect(await reviewService.getDueCards('deck-e2e'), isEmpty);

      final List<Map<String, Object?>> deckRows = await db.query(
        'decks',
        where: 'id = ?',
        whereArgs: <Object?>['deck-e2e'],
      );
      expect(deckRows.single['cards_reviewed_today'], 60);
      expect(deckRows.single['due_cards'], 0);
      expect(deckRows.single['total_cards'], 60);

      final List<Map<String, Object?>> upcoming = await db.query(
        'cards',
        columns: <String>['next_review_at_unix'],
        where: 'deck_id = ? AND next_review_at_unix <= ?',
        whereArgs: <Object?>['deck-e2e', nowUnix],
      );
      expect(upcoming, isEmpty, reason: 'semua kartu terjadwal ke masa depan');
    },
  );

  test(
    'kartu hilang/soft-deleted tidak menambah review atau statistik',
    () async {
      await insertCards(2);
      await db.update(
        'cards',
        <String, Object?>{'is_deleted': 1},
        where: 'id = ?',
        whereArgs: <Object?>['e2e-000'],
      );

      await expectLater(
        reviewRepo.submitReview(
          cardId: 'e2e-000',
          userScore: 4,
          textMatchResult: null,
        ),
        throwsA(isA<ReviewSubmissionError>()),
      );
      await expectLater(
        reviewRepo.submitReview(
          cardId: 'tidak-ada',
          userScore: 4,
          textMatchResult: null,
        ),
        throwsA(isA<ReviewSubmissionError>()),
      );

      expect(await countRows('reviews'), 0);
      expect(await reviewService.getCardsDueCount('deck-e2e'), 1);
      final List<Map<String, Object?>> deckRows = await db.query(
        'decks',
        where: 'id = ?',
        whereArgs: <Object?>['deck-e2e'],
      );
      expect(deckRows.single['cards_reviewed_today'], 0);
    },
  );

  test(
    'Vocabulary: jawaban ganda tetap satu sesi, retry hanya kata salah',
    () async {
      final List<VocabularyItem> pool = QFlowCorpus.vocabulary
          .take(10)
          .toList();
      final VocabularyQuizSession session = VocabularyQuizSession.build(
        targets: pool,
        pool: QFlowCorpus.vocabulary,
        seed: 2026,
      );

      int answered = 0;
      while (!session.isFinished) {
        final VocabularyQuizQuestion question = session.current;
        final int wrongIndex = question.options.indexWhere(
          (VocabularyItem item) => !question.isCorrectSelection(item),
        );
        // Ketukan ganda: panggilan kedua wajib null dan tidak menyimpan sesi.
        expect(session.answer(wrongIndex), isNotNull);
        expect(session.answer(wrongIndex), isNull);
        await study.recordSession(
          kind: 'vocabulary',
          contentKey: question.target.id,
          title: question.target.word,
          score: 1,
        );
        answered++;
        session.next();
        session.next();
      }

      expect(session.isFinished, isTrue);
      expect(answered, session.total);
      expect(session.missed, hasLength(answered));
      expect(await countRows('study_sessions'), answered);
      expect(
        (await study.getSessionHistory(kind: 'vocabulary')).length,
        answered,
      );

      final VocabularyQuizSession? retry = session.tryRestartMissed();
      expect(retry, isNotNull);
      expect(retry!.total, session.missed.length);
      expect(
        retry.questions.map((VocabularyQuizQuestion q) => q.target.id).toSet(),
        session.missed.map((VocabularyItem item) => item.id).toSet(),
      );
      expect(
        await countRows('study_sessions'),
        answered,
        reason: 'membuka retry belum mencatat sesi baru',
      );

      final VocabularyQuizSession? duplicateRetry = session.tryRestartMissed();
      expect(
        duplicateRetry!.questions.first.options.map(
          (VocabularyItem item) => item.id,
        ),
        retry.questions.first.options.map((VocabularyItem item) => item.id),
        reason: 'retry deterministik walau diminta berulang cepat',
      );
    },
  );

  test(
    'Tajwid: kuis + ulang salah deterministik, sesi tercatat per jawaban',
    () async {
      final List<TajwidQuizQuestion> questions = TajwidQuizBuilder.build(
        items: TajwidCatalog.items,
        availableVerseIds: TajwidCatalog.items
            .map((TajwidItem item) => item.verseId)
            .toSet(),
        limit: 99,
      );
      expect(questions, hasLength(TajwidQuizBuilder.maxQuestions));

      final List<TajwidQuizWrongAnswer> wrong = <TajwidQuizWrongAnswer>[];
      for (int i = 0; i < questions.length; i++) {
        final TajwidQuizQuestion question = questions[i];
        final String selected = question.options.firstWhere(
          (String law) => law != question.law,
        );
        wrong.add(
          TajwidQuizWrongAnswer(
            questionNumber: i + 1,
            question: question,
            selectedLaw: selected,
          ),
        );
        await study.recordSession(
          kind: 'tajwid',
          contentKey: 'tajwid:${question.verseId}',
          title: question.law,
          score: 1,
        );
      }

      expect(await countRows('study_sessions'), questions.length);
      expect(
        (await study.getSessionHistory(kind: 'tajwid')).length,
        questions.length,
      );

      final TajwidQuizReview first = TajwidQuizReview(wrongAnswers: wrong);
      final TajwidQuizReview second = TajwidQuizReview(wrongAnswers: wrong);
      expect(
        first.retryQuestions.map((TajwidQuizQuestion q) => q.verseId).toList(),
        second.retryQuestions.map((TajwidQuizQuestion q) => q.verseId).toList(),
      );
      expect(first.wrongCount, questions.length);
    },
  );

  test(
    'Quran: sesi pendek + lompatan prioritas di batas tidak melempar',
    () async {
      final List<QuranVerse> verses = QFlowCorpus.verses.take(3).toList();
      final Map<String, QuranMemoryStatus> marks = <String, QuranMemoryStatus>{
        verses[1].id: QuranMemoryStatus.memorized,
        verses[2].id: QuranMemoryStatus.needsReview,
      };
      final Set<String> focused = <String>{verses[0].id};

      final QuranSessionPosition first = QuranSessionPosition(
        index: 0,
        total: verses.length,
      );
      expect(first.label, 'Ayat 1 / 3');
      expect(first.canReturnToStart, isFalse);

      final QuranSessionPosition clamped = QuranSessionPosition(
        index: 99,
        total: verses.length,
      );
      expect(clamped.current, 3);
      expect(clamped.progress, closeTo(1.0, 1e-9));
      expect(QuranSessionPosition(index: 4, total: 0).label, 'Ayat 0 / 0');

      final QuranMemorizedJump? memorized = nextQuranMemorizedJump(
        currentIndex: 0,
        verses: verses,
        marks: marks,
      );
      expect(memorized?.index, 1);
      expect(
        nextQuranMemorizedJump(
          currentIndex: verses.length - 1,
          verses: verses,
          marks: marks,
        ),
        isNull,
      );
      expect(
        firstQuranMemorizedJump(verses: const <QuranVerse>[], marks: marks),
        isNull,
      );

      final QuranPriorityJump? priority = nextQuranPriorityJump(
        currentIndex: -1,
        verses: verses,
        marks: marks,
        focusedIds: focused,
      );
      expect(priority?.index, 0);
      expect(priority?.focused, isTrue);
      expect(
        nextQuranPriorityJump(
          currentIndex: verses.length,
          verses: verses,
          marks: marks,
          focusedIds: focused,
        ),
        isNull,
      );

      // Penyimpanan sesi Quran tetap satu baris per ayat walau dipanggil cepat.
      for (final QuranVerse verse in verses) {
        await study.recordSession(
          kind: 'quran',
          contentKey: verse.id,
          title: verse.reference,
          score: 3,
          surah: verse.surah,
          ayah: verse.ayah,
          juz: verse.juz,
        );
      }
      final List<StudySessionEntry> quranHistory = await study
          .getSessionHistory(kind: 'quran');
      expect(quranHistory, hasLength(3));
      expect(
        quranHistory.map((StudySessionEntry entry) => entry.contentKey).toSet(),
        verses.map((QuranVerse verse) => verse.id).toSet(),
      );
      expect((await study.getStats()).totalSessions, 3);
    },
  );
}
