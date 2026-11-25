import '../entities/qflow_content.dart';
import '../services/vocabulary_quiz.dart';

/// Target sesi cepat dari kata lemah lintas riwayat pada Deck Vocabulary.
///
/// Daftar dibersihkan dari duplikat, diurutkan berdasarkan id agar tidak
/// bergantung pada urutan statistik, lalu diberi seed stabil dari id + mode.
/// Builder kuis tetap membatasi jumlah soal (maksimal 8) dan memilih opsi dari
/// korpus penuh.
class VocabularyWeakReviewFocus {
  final List<VocabularyItem> targets;
  final int seed;

  const VocabularyWeakReviewFocus({required this.targets, required this.seed});

  static VocabularyWeakReviewFocus? from({
    required Iterable<VocabularyItem> weakWords,
    required VocabularyQuizMode mode,
  }) {
    final Map<String, VocabularyItem> unique = <String, VocabularyItem>{};
    for (final VocabularyItem item in weakWords) {
      if (mode == VocabularyQuizMode.root && !item.hasRoot) {
        continue;
      }
      unique.putIfAbsent(item.id, () => item);
    }
    final List<VocabularyItem> targets = unique.values.toList(growable: false)
      ..sort((VocabularyItem a, VocabularyItem b) => a.id.compareTo(b.id));
    if (targets.isEmpty) {
      return null;
    }
    return VocabularyWeakReviewFocus(
      targets: targets,
      seed: stableSeed(targets, mode),
    );
  }

  /// Seed deterministik tanpa waktu/acak, berbeda per mode kuis.
  static int stableSeed(
    Iterable<VocabularyItem> targets,
    VocabularyQuizMode mode,
  ) {
    int hash = 23;
    for (final VocabularyItem item in targets) {
      for (final int unit in item.id.codeUnits) {
        hash = (hash * 31 + unit) & 0x7fffffff;
      }
      hash = (hash * 31 + 0x2d) & 0x7fffffff;
    }
    for (final int unit in mode.name.codeUnits) {
      hash = (hash * 31 + unit) & 0x7fffffff;
    }
    return hash == 0 ? 1 : hash;
  }
}
