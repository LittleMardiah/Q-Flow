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

  /// Filter akar eksak, terpisah dari [query] yang juga mencocokkan teks Arab
  /// dan arti. Dipakai aksi “Cari kata seakar” agar kata dengan akar yang
  /// hanya memuat potongan huruf serupa tidak ikut masuk.
  final String root;

  const VocabularyDeckFilter({
    this.category = allCategories,
    this.query = '',
    this.root = '',
  });

  const VocabularyDeckFilter.forRoot(String root)
    : category = allCategories,
      query = root,
      root = root;

  /// Kategori dibandingkan setelah trim sehingga spasi tak sengaja dari chip
  /// atau deep-link tidak mengubah hasil filter menjadi kosong.
  String get _normalizedCategory => category.trim();

  bool get hasCategory =>
      _normalizedCategory.isNotEmpty && _normalizedCategory != allCategories;

  bool get hasQuery => query.trim().isNotEmpty;

  bool get hasRoot => root.trim().isNotEmpty;

  bool get isActive => hasCategory || hasQuery || hasRoot;

  List<VocabularyItem> apply(Iterable<VocabularyItem> items) {
    final String normalizedRoot = VocabularyItem.normalizeRoot(root);
    return items
        .where(
          (VocabularyItem item) =>
              (!hasCategory || item.category.trim() == _normalizedCategory) &&
              item.matches(query) &&
              (!hasRoot ||
                  (item.hasRoot &&
                      VocabularyItem.normalizeRoot(item.root) ==
                          normalizedRoot)),
        )
        .toList(growable: false);
  }
}
