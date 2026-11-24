import '../entities/qflow_content.dart';

/// Filter deck Vocabulary yang murni dan deterministik.
///
/// Kategori dan query diterapkan bersamaan, sehingga pencarian akar kata tetap
/// dibatasi ke kategori aktif. Query kosong dan kategori [allCategories]
/// berarti seluruh korpus.
class VocabularyDeckFilter {
  static const String allCategories = 'Semua';

  final String category;
  final String query;

  const VocabularyDeckFilter({this.category = allCategories, this.query = ''});

  bool get hasCategory =>
      category.trim().isNotEmpty && category != allCategories;

  bool get hasQuery => query.trim().isNotEmpty;

  bool get isActive => hasCategory || hasQuery;

  List<VocabularyItem> apply(Iterable<VocabularyItem> items) {
    return items
        .where(
          (VocabularyItem item) =>
              (!hasCategory || item.category == category) &&
              item.matches(query),
        )
        .toList(growable: false);
  }
}
