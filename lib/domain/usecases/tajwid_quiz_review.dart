import 'tajwid_quiz_builder.dart';

/// Satu jawaban salah pada kuis identifikasi hukum Tajwid.
class TajwidQuizWrongAnswer {
  final int questionNumber;
  final TajwidQuizQuestion question;
  final String selectedLaw;

  const TajwidQuizWrongAnswer({
    required this.questionNumber,
    required this.question,
    required this.selectedLaw,
  });

  String get targetLaw => question.law;

  String get readingTipLabel => question.readingTip == null
      ? 'Cara baca: belum tersedia'
      : 'Cara baca: ${question.readingTip}';
}

/// Rekap murni jawaban salah dan soal yang dipakai untuk ulang cepat.
///
/// Urutan soal salah dipertahankan, dan soal yang sama dipakai kembali tanpa
/// mengacak ulang opsi/urutan. Ini membuat latihan ulang deterministik.
class TajwidQuizReview {
  final List<TajwidQuizWrongAnswer> wrongAnswers;

  TajwidQuizReview({required Iterable<TajwidQuizWrongAnswer> wrongAnswers})
    : wrongAnswers = List<TajwidQuizWrongAnswer>.unmodifiable(wrongAnswers);

  bool get isEmpty => wrongAnswers.isEmpty;

  int get wrongCount => wrongAnswers.length;

  List<TajwidQuizQuestion> get retryQuestions =>
      List<TajwidQuizQuestion>.unmodifiable(
        wrongAnswers.map((TajwidQuizWrongAnswer answer) => answer.question),
      );
}
