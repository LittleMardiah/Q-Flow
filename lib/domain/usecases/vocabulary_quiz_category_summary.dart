import '../services/vocabulary_quiz.dart';

/// Hasil satu kategori pada sesi kuis Vocabulary yang baru selesai.
class VocabularyCategoryResult {
  final String category;
  final int correct;
  final int total;

  const VocabularyCategoryResult({
    required this.category,
    required this.correct,
    required this.total,
  });

  int get wrong => total - correct;

  double get ratio => total == 0 ? 0 : correct / total;

  bool get isWeak => wrong > 0;

  String get countLabel => '$correct/$total benar';

  /// Persentase jawaban benar pada kategori ini, dibulatkan ke bilangan bulat.
  String get accuracyLabel => '${(ratio * 100).round()}% akurasi';

  /// Jumlah soal, jawaban salah, dan akurasi untuk indikator rekap.
  String get detailLabel => '$total soal · $wrong salah · $accuracyLabel';
}

/// Rekap benar/total per kategori untuk layar hasil kuis.
///
/// Kategori diurutkan sesuai kemunculan pertama pada sesi agar stabil dan
/// mudah dibandingkan dengan urutan soal. Kategori tanpa jawaban tidak
/// ditampilkan.
class VocabularyQuizCategorySummary {
  final String modeLabel;
  final List<VocabularyCategoryResult> categories;

  const VocabularyQuizCategorySummary({
    required this.modeLabel,
    required this.categories,
  });

  factory VocabularyQuizCategorySummary.fromSession(
    VocabularyQuizSession session,
  ) {
    return VocabularyQuizCategorySummary.fromAnswers(
      session.answers,
      mode: session.mode,
    );
  }

  factory VocabularyQuizCategorySummary.fromAnswers(
    Iterable<VocabularyQuizAnswer> answers, {
    required VocabularyQuizMode mode,
  }) {
    final Map<String, List<VocabularyQuizAnswer>> grouped =
        <String, List<VocabularyQuizAnswer>>{};
    for (final VocabularyQuizAnswer answer in answers) {
      grouped
          .putIfAbsent(
            answer.question.target.category,
            () => <VocabularyQuizAnswer>[],
          )
          .add(answer);
    }
    return VocabularyQuizCategorySummary(
      modeLabel: mode.label,
      categories: <VocabularyCategoryResult>[
        for (final MapEntry<String, List<VocabularyQuizAnswer>> entry
            in grouped.entries)
          VocabularyCategoryResult(
            category: entry.key,
            correct: entry.value
                .where((VocabularyQuizAnswer answer) => answer.isCorrect)
                .length,
            total: entry.value.length,
          ),
      ],
    );
  }

  bool get isEmpty => categories.isEmpty;

  int get totalAnswers =>
      categories.fold<int>(0, (int sum, VocabularyCategoryResult item) {
        return sum + item.total;
      });

  int get totalCorrect =>
      categories.fold<int>(0, (int sum, VocabularyCategoryResult item) {
        return sum + item.correct;
      });

  int get totalWrong =>
      categories.fold<int>(0, (int sum, VocabularyCategoryResult item) {
        return sum + item.wrong;
      });

  /// Kategori yang masih memiliki jawaban salah, paling lemah lebih dulu.
  List<VocabularyCategoryResult> get weakest {
    final List<VocabularyCategoryResult> weak =
        categories
            .where((VocabularyCategoryResult item) => item.isWeak)
            .toList()
          ..sort((VocabularyCategoryResult a, VocabularyCategoryResult b) {
            final int byWrong = b.wrong.compareTo(a.wrong);
            if (byWrong != 0) {
              return byWrong;
            }
            final int byRatio = a.ratio.compareTo(b.ratio);
            if (byRatio != 0) {
              return byRatio;
            }
            return a.category.compareTo(b.category);
          });
    return List<VocabularyCategoryResult>.unmodifiable(weak);
  }

  String get focusHint {
    if (isEmpty) {
      return 'Belum ada jawaban pada sesi ini.';
    }
    final List<VocabularyCategoryResult> weak = weakest;
    if (weak.isEmpty) {
      return 'Semua kategori pada sesi ini benar.';
    }
    return 'Perlu diperkuat: '
        '${weak.map((VocabularyCategoryResult item) => item.category).join(', ')}.';
  }
}
