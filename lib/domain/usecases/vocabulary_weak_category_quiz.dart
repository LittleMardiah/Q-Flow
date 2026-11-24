import '../entities/qflow_content.dart';
import '../services/vocabulary_quiz.dart';
import 'vocabulary_quiz_category_summary.dart';

/// Target latihan ulang cepat dari kategori terlemah pada sesi sebelumnya.
///
/// Kategori diambil dari [VocabularyQuizCategorySummary.weakest] sehingga
/// urutannya konsisten dengan kartu rekap. Seed stabil membuat sesi fokus
/// deterministik untuk kategori yang sama, sementara builder kuis tetap
/// membatasi jumlah soal (maksimal 8).
class VocabularyWeakCategoryFocus {
  final String category;
  final List<VocabularyItem> targets;
  final int seed;

  const VocabularyWeakCategoryFocus({
    required this.category,
    required this.targets,
    required this.seed,
  });

  static VocabularyWeakCategoryFocus? from({
    required VocabularyQuizCategorySummary summary,
    required List<VocabularyItem> pool,
    required VocabularyQuizMode mode,
  }) {
    if (summary.weakest.isEmpty) {
      return null;
    }
    final String category = summary.weakest.first.category;
    final List<VocabularyItem> targets = pool
        .where(
          (VocabularyItem item) =>
              item.category == category &&
              (mode != VocabularyQuizMode.root || item.hasRoot),
        )
        .toList(growable: false);
    if (targets.isEmpty) {
      return null;
    }
    return VocabularyWeakCategoryFocus(
      category: category,
      targets: targets,
      seed: stableSeed(category),
    );
  }

  /// Seed deterministik dari nama kategori, tanpa bergantung pada waktu/acak.
  static int stableSeed(String category) {
    int hash = 17;
    for (final int unit in category.codeUnits) {
      hash = (hash * 31 + unit) & 0x7fffffff;
    }
    return hash == 0 ? 1 : hash;
  }
}
