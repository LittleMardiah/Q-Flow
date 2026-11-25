/// Ringkasan hasil kuis identifikasi hukum Tajwid.
///
/// Nilai dihitung dari sesi berjalan saja; tidak mengubah format penyimpanan
/// study_sessions kind 'tajwid'.
class TajwidQuizOutcome {
  final int correct;
  final int total;
  final int wrong;

  const TajwidQuizOutcome({
    required this.correct,
    required this.total,
    required this.wrong,
  });

  int get accuracyPercent => total == 0 ? 0 : ((correct / total) * 100).round();

  String get accuracyLabel => '$accuracyPercent%';

  String get correctLabel => '$correct / $total benar';

  String get wrongLabel => '$wrong soal salah';

  String get summaryLabel =>
      '$correct dari $total benar · $wrong perlu diulang.';
}
