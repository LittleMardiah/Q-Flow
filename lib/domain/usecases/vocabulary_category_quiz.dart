import '../entities/qflow_content.dart';
import '../services/vocabulary_quiz.dart';
import 'vocabulary_deck_filter.dart';

/// Target kuis cepat dari satu kategori Vocabulary yang sedang aktif.
///
/// Target dibersihkan dari duplikat dan diurutkan berdasarkan id agar seed
/// deterministik tidak bergantung pada urutan korpus. Pada mode akar, kata tanpa
/// akar dilewati. Builder kuis tetap membatasi maksimal 8 soal dan memilih
/// pengecoh dari korpus penuh.
class VocabularyCategoryQuizFocus {
  final String category;
  final List<VocabularyItem> targets;
  final int seed;

  const VocabularyCategoryQuizFocus({
    required this.category,
    required this.targets,
    required this.seed,
  });

  static VocabularyCategoryQuizFocus? from({
    required String category,
    required Iterable<VocabularyItem> pool,
    required VocabularyQuizMode mode,
  }) {
    final String normalized = category.trim();
    if (normalized.isEmpty ||
        normalized == VocabularyDeckFilter.allCategories) {
      return null;
    }
    final Map<String, VocabularyItem> unique = <String, VocabularyItem>{};
    for (final VocabularyItem item in pool) {
      if (item.category != normalized ||
          (mode == VocabularyQuizMode.root && !item.hasRoot)) {
        continue;
      }
      unique.putIfAbsent(item.id, () => item);
    }
    final List<VocabularyItem> targets = unique.values.toList(growable: false)
      ..sort((VocabularyItem a, VocabularyItem b) => a.id.compareTo(b.id));
    if (targets.isEmpty) {
      return null;
    }
    return VocabularyCategoryQuizFocus(
      category: normalized,
      targets: targets,
      seed: stableSeed(normalized, mode),
    );
  }

  /// Seed deterministik dari kategori + mode, tanpa waktu/acak.
  static int stableSeed(String category, VocabularyQuizMode mode) {
    int hash = 29;
    for (final int unit in category.codeUnits) {
      hash = (hash * 31 + unit) & 0x7fffffff;
    }
    for (final int unit in mode.name.codeUnits) {
      hash = (hash * 31 + unit) & 0x7fffffff;
    }
    return hash == 0 ? 1 : hash;
  }
}
