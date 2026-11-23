import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/domain/usecases/quran_recall_exercise.dart';

void main() {
  group('QuranRecallExercise', () {
    test('off mode never hides a word', () {
      expect(
        QuranRecallExercise.hiddenWordIndexes(
          'بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ',
          QuranRecallMode.off,
        ),
        isEmpty,
      );
    });

    test('partial mode hides alternating words without dropping the first', () {
      const String arabic = 'بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ';
      final Set<int> hidden = QuranRecallExercise.hiddenWordIndexes(
        arabic,
        QuranRecallMode.partial,
      );

      expect(hidden, <int>{1, 3});
      expect(QuranRecallExercise.words(arabic), hasLength(4));
      expect(hidden, isNot(contains(0)));
    });

    test('continuation mode hides the closing words only', () {
      const String arabic = 'الْحَمْدُ لِلَّهِ رَبِّ الْعَالَمِينَ';
      final Set<int> hidden = QuranRecallExercise.hiddenWordIndexes(
        arabic,
        QuranRecallMode.continuation,
      );

      expect(hidden, <int>{3});
      expect(QuranRecallExercise.words(arabic)[0], 'الْحَمْدُ');
    });

    test('single-word verses stay hidden in either active mode', () {
      for (final QuranRecallMode mode in <QuranRecallMode>[
        QuranRecallMode.partial,
        QuranRecallMode.continuation,
      ]) {
        expect(QuranRecallExercise.hiddenWordIndexes('طه', mode), <int>{
          0,
        }, reason: mode.name);
      }
    });

    test('hidden count accounts for individually revealed words and peek', () {
      const String arabic = 'بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ';
      expect(
        QuranRecallExercise.hiddenCount(
          arabic,
          QuranRecallMode.partial,
          revealedAll: false,
          revealedWords: <int>{1},
        ),
        1,
      );
      expect(
        QuranRecallExercise.hiddenCount(
          arabic,
          QuranRecallMode.partial,
          revealedAll: true,
          revealedWords: <int>{},
        ),
        0,
      );
    });

    test('empty text has no hidden words', () {
      expect(
        QuranRecallExercise.hiddenWordIndexes('   ', QuranRecallMode.partial),
        isEmpty,
      );
    });
  });
}
