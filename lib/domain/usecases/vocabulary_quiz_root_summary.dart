import '../entities/qflow_content.dart';
import '../services/vocabulary_quiz.dart';

/// Hasil satu rumpun akar pada sesi kuis Vocabulary yang baru selesai.
class VocabularyRootResult {
  final String root;
  final int correct;
  final int total;

  const VocabularyRootResult({
    required this.root,
    required this.correct,
    required this.total,
  });

  int get wrong => total - correct;

  double get ratio => total == 0 ? 0 : correct / total;

  bool get isWeak => wrong > 0;

  String get countLabel => '$correct/$total benar';

  /// Persentase jawaban benar pada rumpun ini, dibulatkan ke bilangan bulat.
  String get accuracyLabel => '${(ratio * 100).round()}% akurasi';

  /// Jumlah soal, jawaban salah, dan akurasi untuk indikator rekap.
  String get detailLabel => '$total soal · $wrong salah · $accuracyLabel';

  /// Rincian eksplisit jumlah benar dan salah pada rumpun ini.
  String get answerLabel => '$correct benar · $wrong salah';
}

/// Rekap benar/total per akar kata untuk layar hasil kuis.
///
/// Hanya soal dengan akar kata yang dihitung. Akar dinormalisasi agar bentuk
/// berspasi dan rapat tergabung, lalu diurutkan sesuai kemunculan pertama pada
/// sesi agar stabil dan mudah dibandingkan dengan urutan soal.
class VocabularyQuizRootSummary {
  final List<VocabularyRootResult> roots;

  const VocabularyQuizRootSummary({required this.roots});

  factory VocabularyQuizRootSummary.fromSession(VocabularyQuizSession session) {
    return VocabularyQuizRootSummary.fromAnswers(session.answers);
  }

  factory VocabularyQuizRootSummary.fromAnswers(
    Iterable<VocabularyQuizAnswer> answers,
  ) {
    final Map<String, List<VocabularyQuizAnswer>> grouped =
        <String, List<VocabularyQuizAnswer>>{};
    for (final VocabularyQuizAnswer answer in answers) {
      final VocabularyItem target = answer.question.target;
      if (!target.hasRoot) {
        continue;
      }
      final String root = VocabularyItem.normalizeRoot(target.root);
      if (root.isEmpty) {
        continue;
      }
      grouped.putIfAbsent(root, () => <VocabularyQuizAnswer>[]).add(answer);
    }
    return VocabularyQuizRootSummary(
      roots: <VocabularyRootResult>[
        for (final MapEntry<String, List<VocabularyQuizAnswer>> entry
            in grouped.entries)
          VocabularyRootResult(
            root: entry.key,
            correct: entry.value
                .where((VocabularyQuizAnswer answer) => answer.isCorrect)
                .length,
            total: entry.value.length,
          ),
      ],
    );
  }

  bool get isEmpty => roots.isEmpty;

  int get totalAnswers =>
      roots.fold<int>(0, (int sum, VocabularyRootResult item) {
        return sum + item.total;
      });

  int get totalCorrect =>
      roots.fold<int>(0, (int sum, VocabularyRootResult item) {
        return sum + item.correct;
      });

  int get totalWrong =>
      roots.fold<int>(0, (int sum, VocabularyRootResult item) {
        return sum + item.wrong;
      });

  /// Menegaskan urutan tampilan dan dasar pemilihan akar terlemah.
  String get orderHint =>
      'Urutan mengikuti kemunculan soal · akar terlemah: salah terbanyak, '
      'lalu rasio terendah.';

  /// Akar yang masih memiliki jawaban salah, paling banyak salah lebih dulu.
  List<VocabularyRootResult> get weakest {
    final List<VocabularyRootResult> weak =
        roots.where((VocabularyRootResult item) => item.isWeak).toList()
          ..sort((VocabularyRootResult a, VocabularyRootResult b) {
            final int byWrong = b.wrong.compareTo(a.wrong);
            if (byWrong != 0) {
              return byWrong;
            }
            final int byRatio = a.ratio.compareTo(b.ratio);
            if (byRatio != 0) {
              return byRatio;
            }
            return a.root.compareTo(b.root);
          });
    return List<VocabularyRootResult>.unmodifiable(weak);
  }

  String get focusHint {
    if (isEmpty) {
      return 'Belum ada soal berakar pada sesi ini.';
    }
    final List<VocabularyRootResult> weak = weakest;
    if (weak.isEmpty) {
      return 'Semua akar kata pada sesi ini benar.';
    }
    return 'Akar perlu diperkuat: '
        '${weak.map((VocabularyRootResult item) => item.root).join(', ')}.';
  }
}
