import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/corpus/qflow_corpus.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/domain/services/vocabulary_quiz.dart';
import 'package:q_flow/domain/usecases/vocabulary_deck_filter.dart';
import 'package:q_flow/domain/usecases/vocabulary_root_quiz.dart';

void main() {
  group('VocabularyRootQuizFocus', () {
    test('uses the whole normalized root family deterministically', () {
      final VocabularyItem seed = QFlowCorpus.vocabulary.firstWhere(
        (VocabularyItem item) => item.id == 'vocab-3',
      );
      final VocabularyRootQuizFocus? focus = VocabularyRootQuizFocus.from(
        filter: VocabularyDeckFilter.forRoot(seed.root),
        pool: QFlowCorpus.vocabulary,
        mode: VocabularyQuizMode.wordToMeaning,
      );

      expect(focus, isNotNull);
      expect(focus!.root, VocabularyItem.normalizeRoot(seed.root));
      expect(focus.targets, isNotEmpty);
      expect(
        focus.targets.every(
          (VocabularyItem item) =>
              VocabularyItem.normalizeRoot(item.root) == focus.root,
        ),
        isTrue,
      );
      expect(
        focus.targets.map((VocabularyItem item) => item.id),
        focus.targets.map((VocabularyItem item) => item.id).toList()..sort(),
      );
      expect(
        focus.seed,
        VocabularyRootQuizFocus.stableSeed(
          focus.root,
          VocabularyQuizMode.wordToMeaning,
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
              VocabularyItem.normalizeRoot(question.target.root) == focus.root,
        ),
        isTrue,
      );
    });

    test('builds a focused retry from a known normalized weak root', () {
      final VocabularyItem seed = QFlowCorpus.vocabulary.firstWhere(
        (VocabularyItem item) => item.id == 'vocab-9',
      );
      final String familyRoot = VocabularyItem.normalizeRoot(seed.root);
      final VocabularyRootQuizFocus? focus = VocabularyRootQuizFocus.fromRoot(
        root: '  $familyRoot  ',
        pool: QFlowCorpus.vocabulary,
        mode: VocabularyQuizMode.root,
      );

      expect(focus, isNotNull);
      expect(focus!.root, familyRoot);
      expect(focus.targets.length, greaterThanOrEqualTo(2));
      expect(
        focus.targets.every(
          (VocabularyItem item) =>
              VocabularyItem.normalizeRoot(item.root) == familyRoot,
        ),
        isTrue,
      );
      expect(
        focus.seed,
        VocabularyRootQuizFocus.stableSeed(familyRoot, VocabularyQuizMode.root),
      );

      final VocabularyQuizSession session = VocabularyQuizSession.build(
        targets: focus.targets,
        pool: QFlowCorpus.vocabulary,
        mode: VocabularyQuizMode.root,
        seed: focus.seed,
      );
      expect(session.total, lessThanOrEqualTo(8));
      expect(
        session.questions.every(
          (VocabularyQuizQuestion question) =>
              VocabularyItem.normalizeRoot(question.target.root) == familyRoot,
        ),
        isTrue,
      );
      expect(
        VocabularyRootQuizFocus.fromRoot(
          root: '   ',
          pool: QFlowCorpus.vocabulary,
          mode: VocabularyQuizMode.root,
        ),
        isNull,
      );
    });

    test('recognizes an exact root query without an explicit root filter', () {
      final VocabularyItem seed = QFlowCorpus.vocabulary.firstWhere(
        (VocabularyItem item) => item.hasRoot,
      );
      final VocabularyDeckFilter filter = VocabularyDeckFilter(
        query: ' ${seed.root} ',
      );
      expect(filter.hasRoot, isFalse);

      final VocabularyRootQuizFocus? focus = VocabularyRootQuizFocus.from(
        filter: filter,
        pool: QFlowCorpus.vocabulary,
        mode: VocabularyQuizMode.root,
      );
      expect(focus, isNotNull);
      expect(focus!.root, VocabularyItem.normalizeRoot(seed.root));
      expect(
        focus.seed,
        isNot(
          VocabularyRootQuizFocus.stableSeed(
            focus.root,
            VocabularyQuizMode.wordToMeaning,
          ),
        ),
      );
    });

    test('returns null for partial/non-root queries and empty families', () {
      expect(
        VocabularyRootQuizFocus.from(
          filter: const VocabularyDeckFilter(query: 'Keluarga'),
          pool: QFlowCorpus.vocabulary,
          mode: VocabularyQuizMode.wordToMeaning,
        ),
        isNull,
      );
      expect(
        VocabularyRootQuizFocus.from(
          filter: VocabularyDeckFilter.forRoot('akarbelumada'),
          pool: QFlowCorpus.vocabulary,
          mode: VocabularyQuizMode.wordToMeaning,
        ),
        isNull,
      );
      expect(
        VocabularyRootQuizFocus.from(
          filter: const VocabularyDeckFilter(root: 'ك ت ب'),
          pool: const <VocabularyItem>[],
          mode: VocabularyQuizMode.wordToMeaning,
        ),
        isNull,
      );
    });
  });
}
