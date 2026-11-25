import '../entities/qflow_content.dart';
import '../services/vocabulary_quiz.dart';
import 'vocabulary_deck_filter.dart';

/// Target kuis cepat dari rumpun akar yang sedang aktif.
///
/// Akar eksplisit dari [VocabularyDeckFilter.root] diprioritaskan. Bila tidak
/// ada, query yang sama persis dengan salah satu akar korpus (setelah
/// normalisasi) dianggap sebagai filter akar yang jelas. Target memakai seluruh
/// anggota rumpun lintas kategori, dibersihkan dari duplikat, dan diurutkan
/// berdasarkan id. Builder kuis tetap membatasi maksimal 8 soal serta memilih
/// pengecoh dari korpus penuh.
class VocabularyRootQuizFocus {
  final String root;
  final List<VocabularyItem> targets;
  final int seed;

  const VocabularyRootQuizFocus({
    required this.root,
    required this.targets,
    required this.seed,
  });

  static VocabularyRootQuizFocus? from({
    required VocabularyDeckFilter filter,
    required Iterable<VocabularyItem> pool,
    required VocabularyQuizMode mode,
  }) {
    final List<VocabularyItem> items = pool.toList(growable: false);
    String normalized = VocabularyItem.normalizeRoot(filter.root);
    if (normalized.isEmpty) {
      final String query = VocabularyItem.normalizeRoot(filter.query);
      if (query.isNotEmpty &&
          items.any(
            (VocabularyItem item) =>
                item.hasRoot &&
                VocabularyItem.normalizeRoot(item.root) == query,
          )) {
        normalized = query;
      }
    }
    if (normalized.isEmpty) {
      return null;
    }
    return fromRoot(root: normalized, pool: items, mode: mode);
  }

  /// Membangun fokus dari akar yang sudah diketahui, misalnya akar terlemah
  /// pada rekap hasil kuis. Normalisasi tetap dilakukan agar bentuk berspasi
  /// dan rapat menghasilkan rumpun yang sama.
  static VocabularyRootQuizFocus? fromRoot({
    required String root,
    required Iterable<VocabularyItem> pool,
    required VocabularyQuizMode mode,
  }) {
    final String normalized = VocabularyItem.normalizeRoot(root);
    if (normalized.isEmpty) {
      return null;
    }
    final Map<String, VocabularyItem> unique = <String, VocabularyItem>{};
    for (final VocabularyItem item in pool) {
      if (!item.hasRoot ||
          VocabularyItem.normalizeRoot(item.root) != normalized) {
        continue;
      }
      unique.putIfAbsent(item.id, () => item);
    }
    final List<VocabularyItem> targets = unique.values.toList(growable: false)
      ..sort((VocabularyItem a, VocabularyItem b) => a.id.compareTo(b.id));
    if (targets.isEmpty) {
      return null;
    }
    return VocabularyRootQuizFocus(
      root: normalized,
      targets: targets,
      seed: stableSeed(normalized, mode),
    );
  }

  /// Seed deterministik dari akar + mode, tanpa waktu/acak.
  static int stableSeed(String root, VocabularyQuizMode mode) {
    int hash = 37;
    for (final int unit in root.codeUnits) {
      hash = (hash * 31 + unit) & 0x7fffffff;
    }
    for (final int unit in mode.name.codeUnits) {
      hash = (hash * 31 + unit) & 0x7fffffff;
    }
    return hash == 0 ? 1 : hash;
  }
}
