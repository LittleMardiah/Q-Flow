import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/domain/services/vocabulary_quiz.dart';
import 'package:q_flow/domain/usecases/vocabulary_quiz_mode_summary.dart';

VocabularyItem item(String id, String category) {
  return VocabularyItem(
    id: id,
    word: 'kata $id',
    arabic: 'كَلِمَةٌ',
    category: category,
    exampleArabic: 'كَلِمَةٌ',
    exampleTranslation: 'kata',
    root: 'ك ل م',
  );
}

VocabularyQuizAnswer answer(
  VocabularyItem target,
  VocabularyQuizMode mode, {
  required bool correct,
}) {
  final VocabularyItem other = item('other-${target.id}', target.category);
  final VocabularyQuizQuestion question = VocabularyQuizQuestion(
    mode: mode,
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
  group('VocabularyQuizModeSummary', () {
    test('groups answers per mode in first-appearance order', () {
      final VocabularyQuizModeSummary summary =
          VocabularyQuizModeSummary.fromAnswers(<VocabularyQuizAnswer>[
            answer(
              item('1', 'Ibadah'),
              VocabularyQuizMode.wordToMeaning,
              correct: true,
            ),
            answer(
              item('2', 'Ibadah'),
              VocabularyQuizMode.meaningToWord,
              correct: false,
            ),
            answer(
              item('3', 'Keluarga'),
              VocabularyQuizMode.wordToMeaning,
              correct: false,
            ),
          ]);

      expect(
        summary.modes.map((VocabularyModeResult row) => row.mode),
        <VocabularyQuizMode>[
          VocabularyQuizMode.wordToMeaning,
          VocabularyQuizMode.meaningToWord,
        ],
      );
      expect(summary.modes.first.label, 'Arab → arti');
      expect(summary.modes.first.countLabel, '1/2 benar');
      expect(summary.modes.first.wrong, 1);
      expect(summary.modes.first.accuracyLabel, '50% akurasi');
      expect(summary.modes.first.detailLabel, '2 soal · 1 salah · 50% akurasi');
      expect(summary.totalAnswers, 3);
      expect(summary.totalCorrect, 1);
      expect(summary.totalWrong, 2);
    });

    test('empty answers produce no rows while perfect answers show 100%', () {
      final VocabularyQuizModeSummary empty =
          VocabularyQuizModeSummary.fromAnswers(const <VocabularyQuizAnswer>[]);
      expect(empty.isEmpty, isTrue);
      expect(empty.totalAnswers, 0);

      final VocabularyQuizModeSummary perfect =
          VocabularyQuizModeSummary.fromAnswers(<VocabularyQuizAnswer>[
            answer(item('1', 'Ibadah'), VocabularyQuizMode.root, correct: true),
            answer(
              item('2', 'Keluarga'),
              VocabularyQuizMode.root,
              correct: true,
            ),
          ]);
      expect(perfect.modes, hasLength(1));
      expect(perfect.modes.single.label, 'Akar kata');
      expect(
        perfect.modes.single.detailLabel,
        '2 soal · 0 salah · 100% akurasi',
      );
      expect(perfect.totalWrong, 0);
    });
  });
}
