import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/domain/services/vocabulary_quiz.dart';

VocabularyItem _item(
  String id,
  String word, {
  String category = 'Ibadah',
  String root = 'ك ل م',
}) {
  return VocabularyItem(
    id: id,
    word: word,
    arabic: 'كَلِمَة$id',
    category: category,
    exampleArabic: 'هَذِهِ كَلِمَة$id',
    exampleTranslation: 'Ini adalah $word.',
    root: root,
  );
}

List<VocabularyItem> _pool(int count) {
  return <VocabularyItem>[
    for (int i = 1; i <= count; i++)
      _item('quiz-$i', 'Kata $i', category: i.isEven ? 'Ibadah' : 'Waktu'),
  ];
}

const List<String> _roots = <String>[
  'ك ت ب',
  'ع ل م',
  'ق ر أ',
  'س م ع',
  'ن ص ر',
  'ف ت ح',
  'ج ل س',
  'ذ ه ب',
  'ش ر ب',
  'خ ر ج',
];

List<VocabularyItem> _rootPool(int count) {
  return <VocabularyItem>[
    for (int i = 0; i < count; i++)
      _item(
        'root-$i',
        'Kata akar $i',
        category: i.isEven ? 'Ibadah' : 'Waktu',
        root: _roots[i % _roots.length],
      ),
  ];
}

void main() {
  group('VocabularyQuizSession', () {
    test('builds at most eight unique questions with four unique options', () {
      final List<VocabularyItem> pool = _pool(30);
      final VocabularyQuizSession session = VocabularyQuizSession.build(
        targets: pool,
        pool: pool,
        random: Random(7),
      );

      expect(session.total, 8);
      expect(
        session.questions
            .map((VocabularyQuizQuestion q) => q.target.id)
            .toSet(),
        hasLength(8),
      );
      for (final VocabularyQuizQuestion question in session.questions) {
        expect(question.options, hasLength(4));
        expect(
          question.options.map((VocabularyItem item) => item.id).toSet(),
          hasLength(4),
        );
        expect(
          question.options.map((VocabularyItem item) => item.id),
          contains(question.target.id),
        );
        expect(question.options[question.correctIndex].id, question.target.id);
      }
    });

    test('same seed yields the same questions and option order', () {
      final List<VocabularyItem> pool = _pool(20);
      final VocabularyQuizSession first = VocabularyQuizSession.build(
        targets: pool,
        pool: pool,
        random: Random(99),
      );
      final VocabularyQuizSession second = VocabularyQuizSession.build(
        targets: pool,
        pool: pool,
        random: Random(99),
      );

      expect(
        first.questions.map((VocabularyQuizQuestion q) => q.target.id),
        second.questions.map((VocabularyQuizQuestion q) => q.target.id),
      );
      for (int i = 0; i < first.total; i++) {
        expect(
          first.questions[i].options.map((VocabularyItem item) => item.id),
          second.questions[i].options.map((VocabularyItem item) => item.id),
        );
      }
    });

    test('scores one answer at a time and tracks missed words', () {
      final List<VocabularyItem> pool = _pool(12);
      final VocabularyQuizSession session = VocabularyQuizSession.build(
        targets: pool.take(2).toList(),
        pool: pool,
        random: Random(3),
      );
      final VocabularyQuizQuestion first = session.current;

      final VocabularyQuizAnswer? correct = session.answer(first.correctIndex);
      expect(correct, isNotNull);
      expect(correct!.isCorrect, isTrue);
      expect(session.correctCount, 1);
      expect(session.hasAnsweredCurrent, isTrue);
      expect(session.answer(first.correctIndex), isNull);
      session.next();
      expect(session.hasAnsweredCurrent, isFalse);
      expect(session.answeredCount, 1);

      final VocabularyQuizQuestion second = session.current;
      final int wrongIndex = second.options.indexWhere(
        (VocabularyItem item) => item.id != second.target.id,
      );
      final VocabularyQuizAnswer? wrong = session.answer(wrongIndex);
      expect(wrong, isNotNull);
      expect(wrong!.isCorrect, isFalse);
      expect(session.missed.map((VocabularyItem item) => item.id), <String>[
        second.target.id,
      ]);
      session.next();

      expect(session.isFinished, isTrue);
      expect(session.correctCount, 1);
      expect(() => session.current, throwsStateError);
    });

    test('restartMissed only asks the words answered incorrectly', () {
      final List<VocabularyItem> pool = _pool(10);
      final VocabularyQuizSession session = VocabularyQuizSession.build(
        targets: pool.take(3).toList(),
        pool: pool,
        random: Random(5),
      );
      final List<String> missedIds = <String>[];
      while (!session.isFinished) {
        final VocabularyQuizQuestion question = session.current;
        final bool miss = session.index.isEven;
        if (miss) {
          missedIds.add(question.target.id);
        }
        final int index = miss
            ? question.options.indexWhere(
                (VocabularyItem item) => item.id != question.target.id,
              )
            : question.correctIndex;
        session.answer(index);
        session.next();
      }

      final VocabularyQuizSession retry = session.restartMissed();
      expect(retry.total, missedIds.length);
      expect(
        retry.questions.map((VocabularyQuizQuestion q) => q.target.id),
        containsAll(missedIds),
      );
      expect(retry.correctCount, 0);
      for (final VocabularyQuizQuestion question in retry.questions) {
        expect(question.options, hasLength(4));
      }
    });

    test('restartMissed is deterministic without an initial seed', () {
      final List<VocabularyItem> pool = _pool(10);
      VocabularyQuizSession retryFor(int randomSeed) {
        final VocabularyQuizSession session = VocabularyQuizSession.build(
          targets: pool.take(3).toList(),
          pool: pool,
          random: Random(randomSeed),
        );
        while (!session.isFinished) {
          final VocabularyQuizQuestion question = session.current;
          final int wrong = question.options.indexWhere(
            (VocabularyItem item) => item.id != question.target.id,
          );
          session.answer(wrong);
          session.next();
        }
        return session.restartMissed();
      }

      final VocabularyQuizSession first = retryFor(1);
      final VocabularyQuizSession second = retryFor(99);
      final List<String> firstTargets = first.questions
          .map((VocabularyQuizQuestion q) => q.target.id)
          .toList();
      final List<String> secondTargets = second.questions
          .map((VocabularyQuizQuestion q) => q.target.id)
          .toList();
      final List<List<String>> firstOptions = first.questions
          .map(
            (VocabularyQuizQuestion q) =>
                q.options.map((VocabularyItem item) => item.id).toList(),
          )
          .toList();
      final List<List<String>> secondOptions = second.questions
          .map(
            (VocabularyQuizQuestion q) =>
                q.options.map((VocabularyItem item) => item.id).toList(),
          )
          .toList();

      expect(first.seed, second.seed);
      expect(firstTargets, secondTargets);
      expect(firstOptions, secondOptions);
      expect(
        first.seed,
        VocabularyQuizSession.stableRetrySeed(
          first.questions.map((VocabularyQuizQuestion q) => q.target),
          VocabularyQuizMode.wordToMeaning,
        ),
      );
    });

    test('root mode uses four unique roots and scores by root', () {
      final List<VocabularyItem> pool = _rootPool(12);
      final VocabularyQuizSession session = VocabularyQuizSession.build(
        targets: pool,
        pool: pool,
        mode: VocabularyQuizMode.root,
        seed: 17,
      );

      expect(session.mode, VocabularyQuizMode.root);
      for (final VocabularyQuizQuestion question in session.questions) {
        expect(question.options, hasLength(4));
        expect(question.optionsShowArabic, isFalse);
        expect(
          question.options.map((VocabularyItem item) => item.root).toSet(),
          hasLength(4),
        );
        expect(question.optionLabel(question.target), question.target.root);
        expect(question.isCorrectSelection(question.target), isTrue);
      }

      final VocabularyQuizAnswer? answer = session.answer(
        session.current.correctIndex,
      );
      expect(answer, isNotNull);
      expect(answer!.isCorrect, isTrue);
      expect(answer.selectedLabel, session.current.target.root);
    });

    test('seed reproduces root question and option order', () {
      final List<VocabularyItem> pool = _rootPool(20);
      final VocabularyQuizSession first = VocabularyQuizSession.build(
        targets: pool,
        pool: pool,
        mode: VocabularyQuizMode.root,
        seed: 4242,
      );
      final VocabularyQuizSession second = VocabularyQuizSession.build(
        targets: pool,
        pool: pool,
        mode: VocabularyQuizMode.root,
        seed: 4242,
      );

      expect(
        first.questions.map((VocabularyQuizQuestion q) => q.target.id),
        second.questions.map((VocabularyQuizQuestion q) => q.target.id),
      );
      for (int i = 0; i < first.total; i++) {
        expect(
          first.questions[i].options.map(
            (VocabularyItem item) => first.questions[i].optionLabel(item),
          ),
          second.questions[i].options.map(
            (VocabularyItem item) => second.questions[i].optionLabel(item),
          ),
        );
      }
    });

    test('sentence mode prompts with example and offers unique meanings', () {
      final List<VocabularyItem> pool = _rootPool(12);
      final VocabularyQuizSession session = VocabularyQuizSession.build(
        targets: pool,
        pool: pool,
        mode: VocabularyQuizMode.sentenceMeaning,
        seed: 9,
      );

      final VocabularyQuizQuestion question = session.current;
      expect(question.promptText, question.target.exampleArabic);
      expect(question.promptIsArabic, isTrue);
      expect(question.optionsShowArabic, isFalse);
      expect(
        question.options.map((VocabularyItem item) => item.word).toSet(),
        hasLength(4),
      );
      final VocabularyQuizAnswer? answer = session.answer(
        question.correctIndex,
      );
      expect(answer!.isCorrect, isTrue);
      expect(answer.selectedLabel, question.target.word);
    });

    test('root mode rejects a pool with fewer than four unique roots', () {
      final List<VocabularyItem> repeated = <VocabularyItem>[
        _item('a', 'Satu', root: 'ك ت ب'),
        _item('b', 'Dua', root: 'ك ت ب'),
        _item('c', 'Tiga', root: 'ع ل م'),
        _item('d', 'Empat', root: 'ع ل م'),
        _item('e', 'Lima', root: 'ق ر أ'),
      ];
      expect(
        () => VocabularyQuizSession.build(
          targets: repeated,
          pool: repeated,
          mode: VocabularyQuizMode.root,
        ),
        throwsArgumentError,
      );
    });

    test('rejects pools that cannot supply four unique choices', () {
      final List<VocabularyItem> tiny = _pool(3);
      expect(
        () => VocabularyQuizSession.build(targets: tiny, pool: tiny),
        throwsArgumentError,
      );
      expect(
        () => VocabularyQuizSession.build(
          targets: <VocabularyItem>[],
          pool: _pool(4),
        ),
        throwsArgumentError,
      );
      expect(
        () => VocabularyQuizSession.build(
          targets: _pool(4),
          pool: _pool(4),
          maxQuestions: 0,
        ),
        throwsArgumentError,
      );
    });
  });
}
