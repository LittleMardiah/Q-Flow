import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/corpus/qflow_corpus.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/domain/usecases/vocabulary_deck_filter.dart';

List<String> _ids(VocabularyDeckFilter filter) {
  return filter
      .apply(QFlowCorpus.vocabulary)
      .map((VocabularyItem item) => item.id)
      .toList(growable: false);
}

void main() {
  test('extra spaces, tabs, and newlines collapse to the same search', () {
    final List<String> plain = _ids(const VocabularyDeckFilter(query: 'ك ت ب'));
    final List<String> messy = _ids(
      const VocabularyDeckFilter(query: '  ك\tت\n\nب  '),
    );

    expect(plain, isNotEmpty);
    expect(messy, plain);
  });

  test('arabic diacritics and invisible characters are ignored', () {
    final List<String> plain = _ids(const VocabularyDeckFilter(query: 'كتب'));
    final List<String> decorated = _ids(
      const VocabularyDeckFilter(query: '\uFEFFك\u200Fت\u200Bب\u00A0'),
    );

    expect(plain, isNotEmpty);
    expect(decorated, plain);
  });

  test('a query made only of diacritics matches nothing, not everything', () {
    final List<String> ids = _ids(const VocabularyDeckFilter(query: 'َُِّْ'));

    expect(ids, isEmpty);
  });

  test('very long queries stay bounded, empty, and repeatable', () {
    final String huge = 'ك' * 4000;
    final VocabularyDeckFilter filter = VocabularyDeckFilter(query: huge);

    final Stopwatch watch = Stopwatch()..start();
    final List<String> first = _ids(filter);
    final List<String> second = _ids(filter);
    watch.stop();

    expect(first, isEmpty);
    expect(second, first);
    expect(
      watch.elapsed,
      lessThan(const Duration(seconds: 2)),
      reason: 'query ekstrem tidak boleh memicu pekerjaan tak terbatas',
    );
  });

  test('category matching tolerates surrounding whitespace', () {
    final VocabularyItem sample = QFlowCorpus.vocabulary.first;
    final List<String> exact = _ids(
      VocabularyDeckFilter(category: sample.category),
    );
    final List<String> padded = _ids(
      VocabularyDeckFilter(category: '  ${sample.category}  '),
    );

    expect(exact, isNotEmpty);
    expect(padded, exact);
    expect(
      _ids(const VocabularyDeckFilter(category: '  Semua  ')),
      QFlowCorpus.vocabulary
          .map((VocabularyItem item) => item.id)
          .toList(growable: false),
    );
  });

  test('category, root, and query combine deterministically', () {
    final VocabularyItem withRoot = QFlowCorpus.vocabulary.firstWhere(
      (VocabularyItem item) => item.hasRoot,
    );
    final VocabularyDeckFilter filter = VocabularyDeckFilter(
      category: '  ${withRoot.category} ',
      query: '  ${withRoot.root}  ',
      root: ' ${withRoot.root} ',
    );

    final List<String> first = _ids(filter);
    final List<String> second = _ids(filter);

    expect(first, isNotEmpty);
    expect(second, first);
    expect(
      first.every((String id) {
        final VocabularyItem item = QFlowCorpus.vocabulary.firstWhere(
          (VocabularyItem candidate) => candidate.id == id,
        );
        return VocabularyItem.normalizeRoot(item.root) ==
            VocabularyItem.normalizeRoot(withRoot.root);
      }),
      isTrue,
    );
  });
}
