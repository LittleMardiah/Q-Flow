import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/domain/services/vocabulary_quiz.dart';
import 'package:q_flow/domain/usecases/vocabulary_quiz_mode_summary.dart';
import 'package:q_flow/domain/usecases/vocabulary_weak_mode_quiz.dart';

VocabularyItem item(String id, {bool hasRoot = true}) {
  return VocabularyItem(
    id: id,
    word: 'kata $id',
    arabic: 'كَلِمَةٌ',
    category: 'Ibadah',
    exampleArabic: 'كَلِمَةٌ',
    exampleTranslation: 'kata',
    root: hasRoot ? 'ك ل م' : '',
  );
}

VocabularyQuizAnswer answer(
  VocabularyItem target,
  VocabularyQuizMode mode, {
  required bool correct,
}) {
  final VocabularyItem other = item('other-${target.id}');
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
  group('VocabularyWeakModeFocus', () {
    test('uses the weakest mode and builds sorted full-pool targets', () {
      final VocabularyQuizModeSummary summary =
          VocabularyQuizModeSummary.fromAnswers(<VocabularyQuizAnswer>[
            answer(item('3'), VocabularyQuizMode.wordToMeaning, correct: true),
            answer(item('4'), VocabularyQuizMode.wordToMeaning, correct: false),
            answer(item('2'), VocabularyQuizMode.root, correct: false),
            answer(item('1'), VocabularyQuizMode.root, correct: false),
          ]);
      final List<VocabularyItem> pool = <VocabularyItem>[
        item('3'),
        item('1'),
        item('2'),
        item('4'),
      ];

      final VocabularyWeakModeFocus? focus = VocabularyWeakModeFocus.from(
        summary: summary,
        pool: pool,
      );

      expect(summary.weakest.first.mode, VocabularyQuizMode.root);
      expect(focus, isNotNull);
      expect(focus!.mode, VocabularyQuizMode.root);
      expect(focus.targets.map((VocabularyItem target) => target.id), <String>[
        '1',
        '2',
        '3',
        '4',
      ]);
      expect(
        focus.seed,
        VocabularyWeakModeFocus.stableSeed(VocabularyQuizMode.root),
      );
    });

    test('filters rootless words when the weakest mode is root', () {
      final VocabularyQuizModeSummary summary =
          VocabularyQuizModeSummary.fromAnswers(<VocabularyQuizAnswer>[
            answer(item('1'), VocabularyQuizMode.root, correct: false),
          ]);

      final VocabularyWeakModeFocus? focus = VocabularyWeakModeFocus.from(
        summary: summary,
        pool: <VocabularyItem>[item('1'), item('2', hasRoot: false)],
      );

      expect(focus?.targets.map((VocabularyItem target) => target.id), <String>[
        '1',
      ]);
    });

    test('returns null when no mode has wrong answers', () {
      final VocabularyQuizModeSummary summary =
          VocabularyQuizModeSummary.fromAnswers(<VocabularyQuizAnswer>[
            answer(item('1'), VocabularyQuizMode.wordToMeaning, correct: true),
          ]);

      expect(summary.weakest, isEmpty);
      expect(
        VocabularyWeakModeFocus.from(
          summary: summary,
          pool: <VocabularyItem>[item('1')],
        ),
        isNull,
      );
    });
  });
}
