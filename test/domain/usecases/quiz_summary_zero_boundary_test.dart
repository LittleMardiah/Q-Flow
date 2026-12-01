import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/domain/services/vocabulary_quiz.dart';
import 'package:q_flow/domain/usecases/tajwid_quiz_builder.dart';
import 'package:q_flow/domain/usecases/tajwid_quiz_outcome.dart';
import 'package:q_flow/domain/usecases/tajwid_quiz_review.dart';
import 'package:q_flow/domain/usecases/vocabulary_quiz_category_summary.dart';
import 'package:q_flow/domain/usecases/vocabulary_quiz_hint.dart';
import 'package:q_flow/domain/usecases/vocabulary_quiz_root_summary.dart';

VocabularyItem _item(
  String id, {
  String category = 'Ibadah',
  String root = 'ك ل م',
}) {
  return VocabularyItem(
    id: id,
    word: 'Kata $id',
    arabic: 'كَلِمَة$id',
    category: category,
    exampleArabic: 'هَذِهِ كَلِمَة$id',
    exampleTranslation: 'Ini kata $id.',
    root: root,
  );
}

/// Putaran 66 — rekap/akurasi nol dan opsi duplikat pada kuis Vocabulary,
/// termasuk petunjuk akar/kategori yang tidak boleh membocorkan jawaban.
void main() {
  group('rekap tanpa jawaban', () {
    test('kategori dan akar kosong tidak membagi nol', () {
      const VocabularyCategoryResult category = VocabularyCategoryResult(
        category: 'Ibadah',
        correct: 0,
        total: 0,
      );
      expect(category.ratio, 0);
      expect(category.accuracyLabel, '0% akurasi');
      expect(category.detailLabel, '0 soal · 0 salah · 0% akurasi');
      expect(category.isWeak, isFalse);

      const VocabularyRootResult root = VocabularyRootResult(
        root: 'ك ل م',
        correct: 0,
        total: 0,
      );
      expect(root.ratio, 0);
      expect(root.accuracyLabel, '0% akurasi');
      expect(root.answerLabel, '0 benar · 0 salah');

      final VocabularyQuizCategorySummary categories =
          VocabularyQuizCategorySummary.fromAnswers(
            const <VocabularyQuizAnswer>[],
            mode: VocabularyQuizMode.wordToMeaning,
          );
      final VocabularyQuizRootSummary roots =
          VocabularyQuizRootSummary.fromAnswers(const <VocabularyQuizAnswer>[]);
      expect(categories.isEmpty, isTrue);
      expect(categories.totalAnswers, 0);
      expect(categories.focusHint, 'Belum ada jawaban pada sesi ini.');
      expect(roots.isEmpty, isTrue);
      expect(roots.totalAnswers, 0);
      expect(roots.focusHint, 'Belum ada soal berakar pada sesi ini.');
    });

    test('Tajwid tanpa soal dan tanpa jawaban salah tetap aman', () {
      const TajwidQuizOutcome outcome = TajwidQuizOutcome(
        correct: 0,
        total: 0,
        wrong: 0,
      );
      expect(outcome.accuracyPercent, 0);
      expect(outcome.accuracyLabel, '0%');
      expect(outcome.correctLabel, '0 / 0 benar');
      expect(outcome.summaryLabel, '0 dari 0 benar · 0 perlu diulang.');

      final TajwidQuizReview review = TajwidQuizReview(
        wrongAnswers: const <TajwidQuizWrongAnswer>[],
      );
      expect(review.isEmpty, isTrue);
      expect(review.wrongCount, 0);
      expect(review.retryQuestions, isEmpty);
    });
  });

  group('opsi dan petunjuk Vocabulary', () {
    test('pool duplikat id tidak menghasilkan opsi ganda atau soal ganda', () {
      final List<VocabularyItem> pool = <VocabularyItem>[
        _item('a', root: 'ك ت ب'),
        _item('a', root: 'ك ت ب'),
        _item('b', root: 'ع ل م'),
        _item('c', root: 'ق ر أ'),
        _item('d', root: 'س م ع'),
      ];
      final VocabularyQuizSession session = VocabularyQuizSession.build(
        targets: pool,
        pool: pool,
        seed: 7,
      );

      expect(session.total, 4);
      expect(
        session.questions
            .map((VocabularyQuizQuestion q) => q.target.id)
            .toSet(),
        hasLength(4),
      );
      for (final VocabularyQuizQuestion question in session.questions) {
        expect(question.options, hasLength(4));
        expect(
          question.options.map((VocabularyItem item) => item.id).toSet(),
          hasLength(4),
        );
        expect(question.correctIndex, isNonNegative);
        expect(question.isCorrectSelection(question.target), isTrue);
      }
    });

    test('mode akar tidak pernah menampilkan akar yang sama di opsi', () {
      final List<VocabularyItem> pool = <VocabularyItem>[
        _item('a', root: 'ك ت ب'),
        _item('b', root: 'ك ت ب'),
        _item('c', root: 'ع ل م'),
        _item('d', root: 'ق ر أ'),
        _item('e', root: 'س م ع'),
      ];
      final VocabularyQuizSession session = VocabularyQuizSession.build(
        targets: pool,
        pool: pool,
        mode: VocabularyQuizMode.root,
        seed: 3,
      );

      expect(session.questions, isNotEmpty);
      for (final VocabularyQuizQuestion question in session.questions) {
        expect(
          question.options.map((VocabularyItem item) => item.root).toSet(),
          hasLength(4),
        );
      }
    });

    test('petunjuk hanya didukung dua mode dan tetap menyembunyikan arti', () {
      expect(VocabularyQuizHint.supportsMode(VocabularyQuizMode.root), isFalse);
      expect(
        VocabularyQuizHint.supportsMode(VocabularyQuizMode.sentenceMeaning),
        isFalse,
      );
      expect(
        VocabularyQuizHint.supportsMode(VocabularyQuizMode.wordToMeaning),
        isTrue,
      );

      final VocabularyQuizHint hint = VocabularyQuizHint(
        item: _item('a', category: 'Waktu', root: '  '),
      );
      expect(hint.hasRoot, isFalse);
      expect(hint.rootLabel, 'Akar kata belum tersedia untuk kata ini.');
      expect(hint.categoryLabel, 'Kategori: Waktu');
      expect(hint.lines, hasLength(2));
      expect(
        hint.lines.any((String line) => line.contains('Kata a')),
        isFalse,
        reason: 'petunjuk tidak boleh membocorkan arti',
      );
    });
  });

  test('TajwidQuizBuilder menolak item/ayat duplikat dan hukum kurang', () {
    expect(
      TajwidQuizBuilder.build(
        items: const <TajwidItem>[],
        availableVerseIds: const <String>{},
      ),
      isEmpty,
    );
    expect(
      TajwidQuizBuilder.build(
        items: const <TajwidItem>[],
        availableVerseIds: const <String>{},
        laws: const <String>['Mad', 'Idgham', 'Ikhfa'],
      ),
      isEmpty,
    );
  });
}
