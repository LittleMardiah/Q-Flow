import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/corpus/qflow_corpus.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/domain/services/vocabulary_quiz.dart';
import 'package:q_flow/domain/usecases/vocabulary_category_quiz.dart';
import 'package:q_flow/domain/usecases/vocabulary_deck_filter.dart';

void main() {
  group('VocabularyCategoryQuizFocus', () {
    test('targets the active category deterministically with a mode seed', () {
      final VocabularyCategoryQuizFocus? focus =
          VocabularyCategoryQuizFocus.from(
            category: 'Keluarga',
            pool: QFlowCorpus.vocabulary,
            mode: VocabularyQuizMode.wordToMeaning,
          );

      expect(focus, isNotNull);
      expect(focus!.category, 'Keluarga');
      expect(focus.targets, isNotEmpty);
      expect(
        focus.targets.every(
          (VocabularyItem item) => item.category == 'Keluarga',
        ),
        isTrue,
      );
      expect(
        focus.targets.map((VocabularyItem item) => item.id),
        focus.targets.map((VocabularyItem item) => item.id).toList()..sort(),
      );
      expect(
        focus.seed,
        VocabularyCategoryQuizFocus.stableSeed(
          'Keluarga',
          VocabularyQuizMode.wordToMeaning,
        ),
      );
      expect(
        VocabularyCategoryQuizFocus.stableSeed(
          'Keluarga',
          VocabularyQuizMode.wordToMeaning,
        ),
        isNot(
          VocabularyCategoryQuizFocus.stableSeed(
            'Keluarga',
            VocabularyQuizMode.root,
          ),
        ),
      );

      final VocabularyQuizSession first = VocabularyQuizSession.build(
        targets: focus.targets,
        pool: QFlowCorpus.vocabulary,
        mode: VocabularyQuizMode.wordToMeaning,
        seed: focus.seed,
      );
      final VocabularyQuizSession second = VocabularyQuizSession.build(
        targets: focus.targets,
        pool: QFlowCorpus.vocabulary,
        mode: VocabularyQuizMode.wordToMeaning,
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
              question.target.category == 'Keluarga',
        ),
        isTrue,
      );
    });

    test('rejects the all-categories filter and empty categories', () {
      expect(
        VocabularyCategoryQuizFocus.from(
          category: VocabularyDeckFilter.allCategories,
          pool: QFlowCorpus.vocabulary,
          mode: VocabularyQuizMode.wordToMeaning,
        ),
        isNull,
      );
      expect(
        VocabularyCategoryQuizFocus.from(
          category: 'Kategori Tidak Ada',
          pool: QFlowCorpus.vocabulary,
          mode: VocabularyQuizMode.wordToMeaning,
        ),
        isNull,
      );
    });

    test(
      'recap categories rebuild deterministic retries in the active mode',
      () {
        for (final String category in <String>['Keluarga', 'Kegiatan']) {
          for (final VocabularyQuizMode mode in <VocabularyQuizMode>[
            VocabularyQuizMode.wordToMeaning,
            VocabularyQuizMode.root,
          ]) {
            final VocabularyCategoryQuizFocus? focus =
                VocabularyCategoryQuizFocus.from(
                  category: category,
                  pool: QFlowCorpus.vocabulary,
                  mode: mode,
                );
            expect(focus, isNotNull, reason: '$category/${mode.name}');
            final VocabularyCategoryQuizFocus retryFocus = focus!;

            final VocabularyQuizSession first = VocabularyQuizSession.build(
              targets: retryFocus.targets,
              pool: QFlowCorpus.vocabulary,
              mode: mode,
              seed: retryFocus.seed,
            );
            final VocabularyQuizSession second = VocabularyQuizSession.build(
              targets: retryFocus.targets,
              pool: QFlowCorpus.vocabulary,
              mode: mode,
              seed: retryFocus.seed,
            );

            expect(first.total, inInclusiveRange(1, 8));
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
                    question.target.category == category,
              ),
              isTrue,
            );
          }
        }
      },
    );

    test('root mode drops category words without usable roots', () {
      const List<VocabularyItem> pool = <VocabularyItem>[
        VocabularyItem(
          id: 'rooted',
          word: 'Uji',
          arabic: 'اِخْتَبَار',
          category: 'Kegiatan',
          root: 'خ ب ر',
          exampleArabic: 'اِخْتَبَار',
          exampleTranslation: 'uji',
        ),
        VocabularyItem(
          id: 'no-root',
          word: 'Latihan',
          arabic: 'تَدْرِيب',
          category: 'Kegiatan',
          exampleArabic: 'تَدْرِيب',
          exampleTranslation: 'latihan',
        ),
      ];

      final VocabularyCategoryQuizFocus? focus =
          VocabularyCategoryQuizFocus.from(
            category: 'Kegiatan',
            pool: pool,
            mode: VocabularyQuizMode.root,
          );
      expect(focus, isNotNull);
      expect(focus!.targets.map((VocabularyItem item) => item.id), <String>[
        'rooted',
      ]);

      expect(
        VocabularyCategoryQuizFocus.from(
          category: 'Kegiatan',
          pool: const <VocabularyItem>[
            VocabularyItem(
              id: 'no-root',
              word: 'Latihan',
              arabic: 'تَدْرِيب',
              category: 'Kegiatan',
              exampleArabic: 'تَدْرِيب',
              exampleTranslation: 'latihan',
            ),
          ],
          mode: VocabularyQuizMode.root,
        ),
        isNull,
      );
    });
  });
}
