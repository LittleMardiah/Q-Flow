import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/domain/services/vocabulary_quiz.dart';
import 'package:q_flow/domain/usecases/vocabulary_quiz_root_summary.dart';

VocabularyItem item(String id, {String? root = 'ك ت ب'}) {
  return VocabularyItem(
    id: id,
    word: 'kata $id',
    arabic: 'كَلِمَةٌ',
    category: 'Ibadah',
    root: root ?? '',
    exampleArabic: 'كَلِمَةٌ',
    exampleTranslation: 'kata',
  );
}

VocabularyQuizAnswer answer(VocabularyItem target, {required bool correct}) {
  final VocabularyItem other = item('other-${target.id}');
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
  group('VocabularyQuizRootSummary', () {
    test(
      'groups rooted answers by normalized root in first-appearance order',
      () {
        final VocabularyQuizRootSummary summary =
            VocabularyQuizRootSummary.fromAnswers(<VocabularyQuizAnswer>[
              answer(item('1', root: 'ك ت ب'), correct: true),
              answer(item('2', root: 'ك ت ب'), correct: false),
              answer(item('3', root: 'ع ل م'), correct: false),
              answer(item('4', root: null), correct: true),
            ]);

        expect(
          summary.roots.map((VocabularyRootResult row) => row.root),
          <String>['كتب', 'علم'],
        );
        expect(summary.roots[0].correct, 1);
        expect(summary.roots[0].total, 2);
        expect(summary.roots[0].countLabel, '1/2 benar');
        expect(summary.roots[1].countLabel, '0/1 benar');
        expect(summary.roots[0].wrong, 1);
        expect(summary.roots[0].accuracyLabel, '50% akurasi');
        expect(summary.roots[0].detailLabel, '2 soal · 1 salah · 50% akurasi');
        expect(summary.roots[1].wrong, 1);
        expect(summary.roots[1].accuracyLabel, '0% akurasi');
        expect(summary.roots[1].detailLabel, '1 soal · 1 salah · 0% akurasi');
        expect(summary.totalAnswers, 3);
        expect(summary.totalCorrect, 1);
        expect(summary.totalWrong, 2);
        expect(
          summary.orderHint,
          'Urutan mengikuti kemunculan soal · akar terlemah: salah terbanyak, '
          'lalu rasio terendah.',
        );
        expect(summary.focusHint, 'Akar perlu diperkuat: علم, كتب.');
      },
    );

    test('root result exposes explicit soal, salah, and accuracy labels', () {
      const VocabularyRootResult result = VocabularyRootResult(
        root: 'علم',
        correct: 2,
        total: 5,
      );

      expect(result.wrong, 3);
      expect(result.isWeak, isTrue);
      expect(result.countLabel, '2/5 benar');
      expect(result.answerLabel, '2 benar · 3 salah');
      expect(result.accuracyLabel, '40% akurasi');
      expect(result.detailLabel, '5 soal · 3 salah · 40% akurasi');
    });

    test('exposes explicit correct and wrong counts per root', () {
      final VocabularyQuizRootSummary summary =
          VocabularyQuizRootSummary.fromAnswers(<VocabularyQuizAnswer>[
            answer(item('1', root: 'ك ت ب'), correct: true),
            answer(item('2', root: 'ك ت ب'), correct: true),
            answer(item('3', root: 'ك ت ب'), correct: false),
            answer(item('4', root: 'ع ل م'), correct: false),
          ]);

      expect(summary.roots[0].answerLabel, '2 benar · 1 salah');
      expect(summary.roots[1].answerLabel, '0 benar · 1 salah');
      expect(summary.totalCorrect, 2);
      expect(summary.totalWrong, 2);
    });

    test('handles perfect and empty sessions explicitly', () {
      final VocabularyQuizRootSummary empty =
          VocabularyQuizRootSummary.fromAnswers(const <VocabularyQuizAnswer>[]);
      expect(empty.isEmpty, isTrue);
      expect(empty.focusHint, 'Belum ada soal berakar pada sesi ini.');

      final VocabularyQuizRootSummary perfect =
          VocabularyQuizRootSummary.fromAnswers(<VocabularyQuizAnswer>[
            answer(item('1'), correct: true),
          ]);
      expect(perfect.weakest, isEmpty);
      expect(perfect.focusHint, 'Semua akar kata pada sesi ini benar.');
    });
  });
}
