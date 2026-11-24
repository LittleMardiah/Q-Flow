import '../entities/qflow_content.dart';
import '../services/vocabulary_quiz.dart';

/// Petunjuk opsional pada kuis Vocabulary.
///
/// Petunjuk sengaja hanya memuat akar kata dan kategori, bukan arti atau teks
/// Arab lengkap jawaban. Hanya mode Arab→arti dan Arti→Arab yang memakai
/// petunjuk ini: pada mode akar, menampilkan akar sama dengan membocorkan
/// jawaban.
class VocabularyQuizHint {
  final VocabularyItem item;

  const VocabularyQuizHint({required this.item});

  static bool supportsMode(VocabularyQuizMode mode) =>
      mode == VocabularyQuizMode.wordToMeaning ||
      mode == VocabularyQuizMode.meaningToWord;

  bool get hasRoot => item.hasRoot;

  String get rootLabel => hasRoot
      ? 'Akar kata: ${item.root}'
      : 'Akar kata belum tersedia untuk kata ini.';

  String get categoryLabel => 'Kategori: ${item.category}';

  List<String> get lines => <String>[rootLabel, categoryLabel];
}
