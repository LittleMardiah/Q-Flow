import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/corpus/qflow_corpus.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/domain/usecases/vocabulary_deck_filter.dart';
import 'package:q_flow/domain/usecases/vocabulary_quiz_root_summary.dart';

void main() {
  const VocabularyDeckFilter all = VocabularyDeckFilter();

  test('empty filter keeps the complete deck in corpus order', () {
    final List<VocabularyItem> items = all.apply(QFlowCorpus.vocabulary);

    expect(items, hasLength(200));
    expect(items.first.id, QFlowCorpus.vocabulary.first.id);
    expect(items.last.id, QFlowCorpus.vocabulary.last.id);
    expect(all.isActive, isFalse);
  });

  test('category filter returns only that category', () {
    final List<VocabularyItem> items = const VocabularyDeckFilter(
      category: 'Keluarga',
    ).apply(QFlowCorpus.vocabulary);

    expect(items, hasLength(17));
    expect(
      items.every((VocabularyItem item) => item.category == 'Keluarga'),
      isTrue,
    );
    expect(all.hasCategory, isFalse);
  });

  test('root search accepts spaced, hyphenated, and compact Arabic roots', () {
    const List<String> queries = <String>['ك ت ب', 'ك-ت-ب', 'كتب'];
    final List<List<String>> results = queries
        .map(
          (String query) =>
              VocabularyDeckFilter(query: query)
                  .apply(QFlowCorpus.vocabulary)
                  .map((VocabularyItem item) => item.id)
                  .toList(),
        )
        .toList();

    final List<String> rootIds = QFlowCorpus.vocabulary
        .where((VocabularyItem item) => item.root == 'ك ت ب')
        .map((VocabularyItem item) => item.id)
        .toList();
    expect(rootIds, hasLength(4));
    expect(results[0], rootIds);
    expect(results[1], rootIds);
    // Query ringkas juga cocok dengan kata Arab yang memuat huruf akar,
    // sehingga hasilnya superset dari empat entri berakar sama.
    expect(results[2], containsAll(rootIds));
    expect(results[2].length, greaterThan(rootIds.length));
  });

  test('exact root family ignores words with merely similar root text', () {
    const VocabularyDeckFilter filter = VocabularyDeckFilter.forRoot('ك ت ب');
    const VocabularyItem nearRoot = VocabularyItem(
      id: 'test-near-root',
      word: 'Uji',
      arabic: 'كِتَابَةٌ',
      category: 'Kegiatan',
      exampleArabic: 'كِتَابَةٌ',
      exampleTranslation: 'tulisan',
      root: 'ك ت ب ة',
    );
    final List<VocabularyItem> items = filter.apply(<VocabularyItem>[
      ...QFlowCorpus.vocabulary,
      nearRoot,
    ]);
    final String normalized = VocabularyItem.normalizeRoot('ك ت ب');

    expect(filter.hasRoot, isTrue);
    expect(filter.hasQuery, isTrue);
    expect(filter.category, VocabularyDeckFilter.allCategories);
    expect(items, hasLength(4));
    expect(
      items.every(
        (VocabularyItem item) =>
            VocabularyItem.normalizeRoot(item.root) == normalized,
      ),
      isTrue,
    );
    expect(items.any((VocabularyItem item) => item.id == nearRoot.id), isFalse);
    // Pencarian query biasa memang menjangkau akar mirip; filter eksak tidak.
    expect(nearRoot.matches('ك ت ب'), isTrue);
  });

  test('recap root resolves to the exact-family deck count', () {
    const VocabularyRootResult row = VocabularyRootResult(
      root: 'ك ت ب',
      correct: 1,
      total: 2,
    );
    final VocabularyDeckFilter filter = VocabularyDeckFilter.forRoot(row.root);
    final List<VocabularyItem> items = filter.apply(QFlowCorpus.vocabulary);

    expect(filter.hasRoot, isTrue);
    expect(filter.category, VocabularyDeckFilter.allCategories);
    expect(items, hasLength(4));
    expect(
      items.every(
        (VocabularyItem item) =>
            VocabularyItem.normalizeRoot(item.root) ==
            VocabularyItem.normalizeRoot(row.root),
      ),
      isTrue,
    );
  });

  test('category and root search compose without leaking other categories', () {
    const VocabularyDeckFilter filter = VocabularyDeckFilter(
      category: 'Keluarga',
      query: 'أبو',
    );
    final List<VocabularyItem> items = filter.apply(QFlowCorpus.vocabulary);

    expect(items, hasLength(1));
    expect(items.single.word, 'Ayah');
    expect(filter.hasCategory, isTrue);
    expect(filter.hasQuery, isTrue);
    expect(filter.isActive, isTrue);
  });
}
