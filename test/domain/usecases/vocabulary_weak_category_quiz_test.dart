import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/corpus/qflow_corpus.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/domain/services/vocabulary_quiz.dart';
import 'package:q_flow/domain/usecases/vocabulary_quiz_category_summary.dart';
import 'package:q_flow/domain/usecases/vocabulary_weak_category_quiz.dart';

VocabularyQuizCategorySummary summaryWith(
  List<VocabularyCategoryResult> categories,
) {
  return VocabularyQuizCategorySummary(
    modeLabel: VocabularyQuizMode.wordToMeaning.label,
    categories: categories,
  );
}

void main() {
  group('VocabularyWeakCategoryFocus', () {
    test('uses weakest category and keeps the focused quiz deterministic', () {
      final VocabularyQuizCategorySummary summary = summaryWith(
        <VocabularyCategoryResult>[
          const VocabularyCategoryResult(
            category: 'Kegiatan',
            correct: 0,
            total: 2,
          ),
          const VocabularyCategoryResult(
            category: 'Ibadah',
            correct: 1,
            total: 1,
          ),
        ],
      );

      final VocabularyWeakCategoryFocus? focus =
          VocabularyWeakCategoryFocus.from(
            summary: summary,
            pool: QFlowCorpus.vocabulary,
            mode: VocabularyQuizMode.wordToMeaning,
          );

      expect(focus, isNotNull);
      expect(focus!.category, 'Kegiatan');
      expect(focus.targets, isNotEmpty);
      expect(
        focus.targets.every(
          (VocabularyItem item) => item.category == 'Kegiatan',
        ),
        isTrue,
      );
      expect(focus.seed, VocabularyWeakCategoryFocus.stableSeed('Kegiatan'));

      final VocabularyQuizSession first = VocabularyQuizSession.build(
        targets: focus.targets,
        pool: QFlowCorpus.vocabulary,
        seed: focus.seed,
      );
      final VocabularyQuizSession second = VocabularyQuizSession.build(
        targets: focus.targets,
        pool: QFlowCorpus.vocabulary,
        seed: focus.seed,
      );
      expect(first.total, lessThanOrEqualTo(8));
      expect(
        first.questions.map(
          (VocabularyQuizQuestion question) => question.target.id,
        ),
        second.questions.map(
          (VocabularyQuizQuestion question) => question.target.id,
        ),
      );
      expect(
        first.questions.every(
          (VocabularyQuizQuestion question) =>
              question.target.category == 'Kegiatan',
        ),
        isTrue,
      );
    });

    test('returns null when there is no weak category', () {
      final VocabularyQuizCategorySummary summary = summaryWith(
        <VocabularyCategoryResult>[
          const VocabularyCategoryResult(
            category: 'Kegiatan',
            correct: 2,
            total: 2,
          ),
        ],
      );
      expect(
        VocabularyWeakCategoryFocus.from(
          summary: summary,
          pool: QFlowCorpus.vocabulary,
          mode: VocabularyQuizMode.wordToMeaning,
        ),
        isNull,
      );
    });

    test('returns null when the weak category has no usable targets', () {
      final VocabularyQuizCategorySummary summary = summaryWith(
        <VocabularyCategoryResult>[
          const VocabularyCategoryResult(
            category: 'Kategori Tidak Ada',
            correct: 0,
            total: 1,
          ),
        ],
      );
      expect(
        VocabularyWeakCategoryFocus.from(
          summary: summary,
          pool: QFlowCorpus.vocabulary,
          mode: VocabularyQuizMode.wordToMeaning,
        ),
        isNull,
      );
    });

    test('root mode filters targets with usable roots', () {
      final VocabularyQuizCategorySummary summary = summaryWith(
        <VocabularyCategoryResult>[
          const VocabularyCategoryResult(
            category: 'Kegiatan',
            correct: 0,
            total: 1,
          ),
        ],
      );
      final VocabularyWeakCategoryFocus? focus =
          VocabularyWeakCategoryFocus.from(
            summary: summary,
            pool: const <VocabularyItem>[
              VocabularyItem(
                id: 'no-root',
                word: 'Uji',
                arabic: 'اِخْتَبَار',
                category: 'Kegiatan',
                exampleArabic: 'اِخْتَبَار',
                exampleTranslation: 'uji',
              ),
            ],
            mode: VocabularyQuizMode.root,
          );
      expect(focus, isNull);
    });
  });
}
