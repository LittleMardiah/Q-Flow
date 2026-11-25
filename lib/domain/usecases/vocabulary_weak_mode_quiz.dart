import '../entities/qflow_content.dart';
import '../services/vocabulary_quiz.dart';
import 'vocabulary_quiz_mode_summary.dart';

/// Target latihan ulang cepat dari mode latihan terlemah pada sesi sebelumnya.
///
/// Mode diambil dari [VocabularyQuizModeSummary.weakest] sehingga urutannya
/// konsisten dengan kartu rekap. Target memakai seluruh korpus yang valid untuk
/// mode tersebut, dibersihkan dari duplikat dan diurutkan berdasarkan id agar
/// seed deterministik tidak bergantung pada urutan korpus. Builder kuis tetap
/// membatasi jumlah soal (maksimal 8) dan memilih pengecoh dari korpus penuh.
class VocabularyWeakModeFocus {
  final VocabularyQuizMode mode;
  final List<VocabularyItem> targets;
  final int seed;

  const VocabularyWeakModeFocus({
    required this.mode,
    required this.targets,
    required this.seed,
  });

  static VocabularyWeakModeFocus? from({
    required VocabularyQuizModeSummary summary,
    required Iterable<VocabularyItem> pool,
  }) {
    if (summary.weakest.isEmpty) {
      return null;
    }
    final VocabularyQuizMode mode = summary.weakest.first.mode;
    final Map<String, VocabularyItem> unique = <String, VocabularyItem>{};
    for (final VocabularyItem item in pool) {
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
    return VocabularyWeakModeFocus(
      mode: mode,
      targets: targets,
      seed: stableSeed(mode),
    );
  }

  /// Seed deterministik dari mode, tanpa bergantung pada waktu/acak.
  static int stableSeed(VocabularyQuizMode mode) {
    int hash = 43;
    for (final int unit in mode.name.codeUnits) {
      hash = (hash * 31 + unit) & 0x7fffffff;
    }
    return hash == 0 ? 1 : hash;
  }
}
