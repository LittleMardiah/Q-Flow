import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/domain/services/vocabulary_quiz.dart';
import 'package:q_flow/domain/usecases/vocabulary_quiz_category_summary.dart';

VocabularyItem item(String id, String category, {String word = 'kata'}) {
  return VocabularyItem(
    id: id,
    word: word,
    arabic: 'كَلِمَةٌ',
    category: category,
    exampleArabic: 'كَلِمَةٌ',
    exampleTranslation: 'kata',
    root: 'ك ل م',
  );
}

VocabularyQuizAnswer answer(
  VocabularyItem target,
  String category, {
  required bool correct,
}) {
  final VocabularyItem other = item('other-$category', category);
  final VocabularyQuizQuestion question = VocabularyQuizQuestion(
    mode: VocabularyQuizMode.wordToMeaning,
    target: target,
    options: <VocabularyItem>[target, other],
  );
  return VocabularyQuizAnswer(
    question: question,
    selected: correct ? target : other,
    isCorrect: correct,
  );
}

void main() {
  group('VocabularyQuizCategorySummary', () {
    test('groups correct/total per category in first-appearance order', () {
      final VocabularyQuizCategorySummary summary =
          VocabularyQuizCategorySummary.fromAnswers(<VocabularyQuizAnswer>[
            answer(item('1', 'Ibadah'), 'Ibadah', correct: true),
            answer(item('2', 'Keluarga'), 'Keluarga', correct: false),
            answer(item('3', 'Ibadah'), 'Ibadah', correct: false),
            answer(item('4', 'Keluarga'), 'Keluarga', correct: true),
          ], mode: VocabularyQuizMode.wordToMeaning);

      expect(
        summary.categories.map((VocabularyCategoryResult row) => row.category),
        <String>['Ibadah', 'Keluarga'],
      );
      expect(summary.categories[0].correct, 1);
      expect(summary.categories[0].total, 2);
      expect(summary.categories[0].countLabel, '1/2 benar');
      expect(summary.categories[1].correct, 1);
      expect(summary.totalAnswers, 4);
      expect(summary.totalCorrect, 2);
      expect(summary.modeLabel, 'Arab → arti');
    });

    test('exposes accuracy and wrong count detail per category', () {
      final VocabularyQuizCategorySummary summary =
          VocabularyQuizCategorySummary.fromAnswers(<VocabularyQuizAnswer>[
            answer(item('1', 'Ibadah'), 'Ibadah', correct: true),
            answer(item('2', 'Ibadah'), 'Ibadah', correct: false),
            answer(item('3', 'Keluarga'), 'Keluarga', correct: false),
          ], mode: VocabularyQuizMode.wordToMeaning);

      final VocabularyCategoryResult ibadah = summary.categories.first;
      expect(ibadah.countLabel, '1/2 benar');
      expect(ibadah.wrong, 1);
      expect(ibadah.accuracyLabel, '50% akurasi');
      expect(ibadah.detailLabel, '2 soal · 1 salah · 50% akurasi');
      expect(summary.totalWrong, 2);
    });

    test('weakest categories are ordered by wrong count then ratio', () {
      final VocabularyQuizCategorySummary summary =
          VocabularyQuizCategorySummary.fromAnswers(<VocabularyQuizAnswer>[
            answer(item('1', 'Ibadah'), 'Ibadah', correct: true),
            answer(item('2', 'Keluarga'), 'Keluarga', correct: false),
            answer(item('3', 'Aktivitas'), 'Aktivitas', correct: false),
            answer(item('4', 'Aktivitas'), 'Aktivitas', correct: false),
          ], mode: VocabularyQuizMode.meaningToWord);

      expect(
        summary.weakest.map((VocabularyCategoryResult row) => row.category),
        <String>['Aktivitas', 'Keluarga'],
      );
      expect(summary.focusHint, 'Perlu diperkuat: Aktivitas, Keluarga.');
      expect(summary.modeLabel, 'Arti → Arab');
    });

    test('empty session and all-correct session have explicit hints', () {
      final VocabularyQuizCategorySummary empty =
          VocabularyQuizCategorySummary.fromAnswers(
            const <VocabularyQuizAnswer>[],
            mode: VocabularyQuizMode.wordToMeaning,
          );
      expect(empty.isEmpty, isTrue);
      expect(empty.focusHint, 'Belum ada jawaban pada sesi ini.');

      final VocabularyQuizCategorySummary perfect =
          VocabularyQuizCategorySummary.fromAnswers(<VocabularyQuizAnswer>[
            answer(item('1', 'Ibadah'), 'Ibadah', correct: true),
          ], mode: VocabularyQuizMode.wordToMeaning);
      expect(perfect.weakest, isEmpty);
      expect(perfect.focusHint, 'Semua kategori pada sesi ini benar.');
    });
  });
}
