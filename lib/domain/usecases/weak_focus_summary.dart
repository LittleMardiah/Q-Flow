import '../../data/repositories/study_repository_impl.dart';
import '../entities/qflow_content.dart';

/// Rekap ringkas kelemahan teratas untuk hukum Tajwid dan akar kata Kosakata
/// berdasarkan daftar item lemah dari `study_sessions`.
class WeakFocusSummary {
  final String? topTajwidLaw;
  final int tajwidWeakCount;
  final String? topVocabRoot;
  final int vocabWeakCount;

  const WeakFocusSummary({
    this.topTajwidLaw,
    this.tajwidWeakCount = 0,
    this.topVocabRoot,
    this.vocabWeakCount = 0,
  });

  bool get isEmpty => topTajwidLaw == null && topVocabRoot == null;

  static WeakFocusSummary fromWeakItems(
    List<StudyWeakItem> weakItems,
    List<VocabularyItem> vocabulary,
  ) {
    final Map<String, int> tajwidCounts = <String, int>{};
    final Map<String, int> rootCounts = <String, int>{};
    final Map<String, String> rootByVocabId = <String, String>{
      for (final VocabularyItem item in vocabulary)
        if (item.root.trim().isNotEmpty) item.id: item.root.trim(),
    };

    for (final StudyWeakItem item in weakItems) {
      if (item.kind == 'tajwid') {
        final String law = _extractTajwidLaw(item.title);
        if (law.isNotEmpty) {
          tajwidCounts[law] = (tajwidCounts[law] ?? 0) + 1;
        }
      } else if (item.kind == 'vocabulary') {
        final String? root = rootByVocabId[item.contentKey];
        if (root != null && root.isNotEmpty) {
          rootCounts[root] = (rootCounts[root] ?? 0) + 1;
        }
      }
    }

    final MapEntry<String, int>? topTajwid = _pickTop(tajwidCounts);
    final MapEntry<String, int>? topRoot = _pickTop(rootCounts);
    return WeakFocusSummary(
      topTajwidLaw: topTajwid?.key,
      tajwidWeakCount: topTajwid?.value ?? 0,
      topVocabRoot: topRoot?.key,
      vocabWeakCount: topRoot?.value ?? 0,
    );
  }

  static String _extractTajwidLaw(String title) {
    final String trimmed = title.trim();
    if (trimmed.isEmpty) {
      return '';
    }
    final int sep = trimmed.indexOf('·');
    return (sep == -1 ? trimmed : trimmed.substring(0, sep)).trim();
  }

  static MapEntry<String, int>? _pickTop(Map<String, int> counts) {
    if (counts.isEmpty) {
      return null;
    }
    final List<MapEntry<String, int>> entries = counts.entries.toList()
      ..sort((MapEntry<String, int> a, MapEntry<String, int> b) {
        final int cmp = b.value.compareTo(a.value);
        if (cmp != 0) {
          return cmp;
        }
        return a.key.compareTo(b.key);
      });
    return entries.first;
  }
}
