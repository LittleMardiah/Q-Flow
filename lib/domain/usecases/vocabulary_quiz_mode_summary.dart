import '../services/vocabulary_quiz.dart';

/// Hasil satu mode latihan pada sesi kuis Vocabulary yang baru selesai.
class VocabularyModeResult {
  final VocabularyQuizMode mode;
  final int correct;
  final int total;

  const VocabularyModeResult({
    required this.mode,
    required this.correct,
    required this.total,
  });

  String get label => mode.label;

  int get wrong => total - correct;

  double get ratio => total == 0 ? 0 : correct / total;

  bool get isWeak => wrong > 0;

  String get countLabel => '$correct/$total benar';

  /// Persentase jawaban benar pada mode ini, dibulatkan ke bilangan bulat.
  String get accuracyLabel => '${(ratio * 100).round()}% akurasi';

  /// Jumlah soal, jawaban salah, dan akurasi untuk indikator rekap.
  String get detailLabel => '$total soal · $wrong salah · $accuracyLabel';
}

/// Rekap benar/total per mode latihan untuk layar hasil kuis.
///
/// Dikelompokkan dari mode pada setiap soal yang benar-benar dijawab, sehingga
/// sesi campuran tetap terwakili tanpa query tambahan. Mode diurutkan sesuai
/// kemunculan pertama pada sesi; mode tanpa jawaban tidak ditampilkan.
class VocabularyQuizModeSummary {
  final List<VocabularyModeResult> modes;

  const VocabularyQuizModeSummary({required this.modes});

  factory VocabularyQuizModeSummary.fromSession(VocabularyQuizSession session) {
    return VocabularyQuizModeSummary.fromAnswers(session.answers);
  }

  factory VocabularyQuizModeSummary.fromAnswers(
    Iterable<VocabularyQuizAnswer> answers,
  ) {
    final Map<VocabularyQuizMode, List<VocabularyQuizAnswer>> grouped =
        <VocabularyQuizMode, List<VocabularyQuizAnswer>>{};
    for (final VocabularyQuizAnswer answer in answers) {
      grouped
          .putIfAbsent(answer.question.mode, () => <VocabularyQuizAnswer>[])
          .add(answer);
    }
    return VocabularyQuizModeSummary(
      modes: <VocabularyModeResult>[
        for (final MapEntry<VocabularyQuizMode, List<VocabularyQuizAnswer>>
            entry
            in grouped.entries)
          VocabularyModeResult(
            mode: entry.key,
            correct: entry.value
                .where((VocabularyQuizAnswer answer) => answer.isCorrect)
                .length,
            total: entry.value.length,
          ),
      ],
    );
  }

  bool get isEmpty => modes.isEmpty;

  int get totalAnswers =>
      modes.fold<int>(0, (int sum, VocabularyModeResult item) {
        return sum + item.total;
      });

  int get totalCorrect =>
      modes.fold<int>(0, (int sum, VocabularyModeResult item) {
        return sum + item.correct;
      });

  int get totalWrong =>
      modes.fold<int>(0, (int sum, VocabularyModeResult item) {
        return sum + item.wrong;
      });

  /// Mode yang masih memiliki jawaban salah, paling lemah lebih dulu.
  List<VocabularyModeResult> get weakest {
    final List<VocabularyModeResult> weak =
        modes.where((VocabularyModeResult item) => item.isWeak).toList()
          ..sort((VocabularyModeResult a, VocabularyModeResult b) {
            final int byWrong = b.wrong.compareTo(a.wrong);
            if (byWrong != 0) {
              return byWrong;
            }
            final int byRatio = a.ratio.compareTo(b.ratio);
            if (byRatio != 0) {
              return byRatio;
            }
            return a.mode.name.compareTo(b.mode.name);
          });
    return List<VocabularyModeResult>.unmodifiable(weak);
  }
}
