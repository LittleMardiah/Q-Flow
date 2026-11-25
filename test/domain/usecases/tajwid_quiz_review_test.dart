import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/corpus/tajwid_catalog.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/domain/usecases/tajwid_quiz_builder.dart';
import 'package:q_flow/domain/usecases/tajwid_quiz_review.dart';

void main() {
  final List<TajwidQuizQuestion> questions = TajwidQuizBuilder.build(
    items: TajwidCatalog.items,
    availableVerseIds: TajwidCatalog.items
        .map((TajwidItem item) => item.verseId)
        .toSet(),
  );

  test('review keeps only wrong answers in quiz order with reading tips', () {
    final TajwidQuizQuestion first = questions[0];
    final TajwidQuizQuestion second = questions[1];
    final String firstWrong = first.options.firstWhere(
      (String law) => law != first.law,
    );
    final String secondWrong = second.options.firstWhere(
      (String law) => law != second.law,
    );
    final TajwidQuizReview review = TajwidQuizReview(
      wrongAnswers: <TajwidQuizWrongAnswer>[
        TajwidQuizWrongAnswer(
          questionNumber: 1,
          question: first,
          selectedLaw: firstWrong,
        ),
        TajwidQuizWrongAnswer(
          questionNumber: 2,
          question: second,
          selectedLaw: secondWrong,
        ),
      ],
    );

    expect(review.wrongCount, 2);
    expect(review.isEmpty, isFalse);
    expect(review.wrongAnswers[0].targetLaw, first.law);
    expect(review.wrongAnswers[0].selectedLaw, firstWrong);
    expect(review.wrongAnswers[0].readingTipLabel, startsWith('Cara baca: '));
    expect(
      review.retryQuestions.map(
        (TajwidQuizQuestion question) => question.verseId,
      ),
      <String>[first.verseId, second.verseId],
    );
    expect(review.retryQuestions[0].options, first.options);
    expect(review.retryQuestions[1].options, second.options);
  });

  test('empty review has no retry questions', () {
    final TajwidQuizReview review = TajwidQuizReview(
      wrongAnswers: const <TajwidQuizWrongAnswer>[],
    );
    expect(review.isEmpty, isTrue);
    expect(review.wrongCount, 0);
    expect(review.retryQuestions, isEmpty);
  });
}
