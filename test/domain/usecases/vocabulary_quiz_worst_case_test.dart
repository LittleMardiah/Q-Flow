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

void main() {
  group('VocabularyQuizSession worst case', () {
    test('caps questions at the number of candidate targets', () {
      final List<VocabularyItem> pool = <VocabularyItem>[
        for (int i = 1; i <= 12; i++)
          _item('kata-$i', 'Kata $i', category: i.isEven ? 'Ibadah' : 'Waktu'),
      ];
      final VocabularyQuizSession session = VocabularyQuizSession.build(
        targets: pool.take(3).toList(),
        pool: pool,
        seed: 11,
      );

      expect(session.total, 3);
      expect(session.questions, hasLength(3));
      for (final VocabularyQuizQuestion question in session.questions) {
        expect(question.options, hasLength(4));
        expect(
          question.options.map((VocabularyItem item) => item.id).toSet(),
          hasLength(4),
        );
      }
    });

    test('falls back to other categories when a category is too small', () {
      final List<VocabularyItem> pool = <VocabularyItem>[
        _item('tunggal', 'Tunggal', category: 'Langka', root: 'ك ت ب'),
        _item('a', 'Satu', category: 'Ibadah', root: 'ع ل م'),
        _item('b', 'Dua', category: 'Ibadah', root: 'ق ر أ'),
        _item('c', 'Tiga', category: 'Waktu', root: 'س م ع'),
        _item('d', 'Empat', category: 'Waktu', root: 'ن ص ر'),
      ];
      final VocabularyQuizSession session = VocabularyQuizSession.build(
        targets: <VocabularyItem>[pool.first],
        pool: pool,
        seed: 3,
      );

      final VocabularyQuizQuestion question = session.current;
      expect(question.options, hasLength(4));
      expect(
        question.options.map((VocabularyItem item) => item.id).toSet(),
        hasLength(4),
      );
      expect(
        question.options.where(
          (VocabularyItem item) => item.category == 'Langka',
        ),
        hasLength(1),
        reason: 'kategori target yang terlalu kecil tidak boleh memblokir soal',
      );
    });

    test('root mode rejects targets without any valid root', () {
      final List<VocabularyItem> pool = <VocabularyItem>[
        _item('a', 'Satu', root: 'ك ت ب'),
        _item('b', 'Dua', root: 'ع ل م'),
        _item('c', 'Tiga', root: 'ق ر أ'),
        _item('d', 'Empat', root: 'س م ع'),
        _item('tanpa-akar', 'Tanpa akar', root: '   '),
      ];
      expect(
        () => VocabularyQuizSession.build(
          targets: <VocabularyItem>[pool.last],
          pool: pool,
          mode: VocabularyQuizMode.root,
        ),
        throwsArgumentError,
        reason: 'kata tanpa akar tidak boleh membentuk soal akar',
      );
      expect(
        () => VocabularyQuizSession.build(
          targets: pool,
          pool: <VocabularyItem>[pool.last],
          mode: VocabularyQuizMode.root,
        ),
        throwsArgumentError,
        reason: 'pool tanpa akar valid juga tidak boleh membentuk soal akar',
      );
    });

    test('root mode still builds when a rootless target is mixed in', () {
      final List<VocabularyItem> pool = <VocabularyItem>[
        _item('a', 'Satu', root: 'ك ت ب'),
        _item('b', 'Dua', root: 'ع ل م'),
        _item('c', 'Tiga', root: 'ق ر أ'),
        _item('d', 'Empat', root: 'س م ع'),
        _item('tanpa-akar', 'Tanpa akar', root: ''),
      ];
      final VocabularyQuizSession session = VocabularyQuizSession.build(
        targets: pool,
        pool: pool,
        mode: VocabularyQuizMode.root,
        seed: 5,
      );

      expect(
        session.questions.every(
          (VocabularyQuizQuestion question) => question.target.hasRoot,
        ),
        isTrue,
      );
      expect(
        session.questions.map((VocabularyQuizQuestion q) => q.target.id),
        isNot(contains('tanpa-akar')),
      );
    });
  });
}
