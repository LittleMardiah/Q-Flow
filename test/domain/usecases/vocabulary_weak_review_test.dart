import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/corpus/qflow_corpus.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/domain/services/vocabulary_quiz.dart';
import 'package:q_flow/domain/usecases/vocabulary_weak_review.dart';

VocabularyItem item(String id, {String root = 'ك ت ب'}) {
  return VocabularyItem(
    id: id,
    word: 'Kata $id',
    arabic: 'كِتَابٌ',
    category: 'Kegiatan',
    exampleArabic: 'كِتَابٌ',
    exampleTranslation: 'buku',
    root: root,
  );
}

void main() {
  test(
    'weak review targets are unique, sorted, and deterministic per mode',
    () {
      final List<VocabularyItem> weak = <VocabularyItem>[
        item('c'),
        item('a'),
        item('b'),
        item('a'),
      ];
      final VocabularyWeakReviewFocus first = VocabularyWeakReviewFocus.from(
        weakWords: weak,
        mode: VocabularyQuizMode.wordToMeaning,
      )!;
      final VocabularyWeakReviewFocus again = VocabularyWeakReviewFocus.from(
        weakWords: weak.reversed,
        mode: VocabularyQuizMode.wordToMeaning,
      )!;

      expect(first.targets.map((VocabularyItem item) => item.id), <String>[
        'a',
        'b',
        'c',
      ]);
      expect(first.seed, again.seed);
      expect(
        first.seed,
        isNot(
          VocabularyWeakReviewFocus.from(
            weakWords: weak,
            mode: VocabularyQuizMode.meaningToWord,
          )!.seed,
        ),
      );
    },
  );

  test('root mode skips weak words without roots and empty focus is null', () {
    final VocabularyWeakReviewFocus focus = VocabularyWeakReviewFocus.from(
      weakWords: <VocabularyItem>[
        item('rooted'),
        item('without-root', root: ''),
      ],
      mode: VocabularyQuizMode.root,
    )!;
    expect(focus.targets.map((VocabularyItem item) => item.id), <String>[
      'rooted',
    ]);
    expect(
      VocabularyWeakReviewFocus.from(
        weakWords: <VocabularyItem>[item('without-root', root: '')],
        mode: VocabularyQuizMode.root,
      ),
      isNull,
    );
  });

  test(
    'helper accepts the curated corpus and keeps the quiz cap in builder',
    () {
      final VocabularyWeakReviewFocus focus = VocabularyWeakReviewFocus.from(
        weakWords: QFlowCorpus.vocabulary.take(10),
        mode: VocabularyQuizMode.wordToMeaning,
      )!;
      final VocabularyQuizSession session = VocabularyQuizSession.build(
        targets: focus.targets,
        pool: QFlowCorpus.vocabulary,
        seed: focus.seed,
      );
      expect(session.total, VocabularyQuizSession.defaultQuestionCount);
      expect(session.total, 8);
    },
  );
}
