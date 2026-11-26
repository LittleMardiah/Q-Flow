import '../../data/repositories/quran_memorization_store.dart';
import '../entities/qflow_content.dart';

/// Ringkasan ayat berstatus Perlu diulang pada sesi Quran yang sedang berjalan.
///
/// Hanya ayat unik yang benar-benar ada di [verses] yang dihitung, sehingga
/// penanda di luar sesi/filter atau deck lain tidak ikut masuk. Status Terhafal
/// dan ayat belum dinilai tidak dihitung.
class QuranSessionReviewSummary {
  final int needsReview;
  final int total;

  const QuranSessionReviewSummary({
    required this.needsReview,
    required this.total,
  });

  factory QuranSessionReviewSummary.fromVerses({
    required Iterable<QuranVerse> verses,
    required Map<String, QuranMemoryStatus> marks,
  }) {
    final Set<String> seen = <String>{};
    int needsReview = 0;
    int total = 0;
    for (final QuranVerse verse in verses) {
      if (!seen.add(verse.id)) {
        continue;
      }
      total++;
      if (marks[verse.id] == QuranMemoryStatus.needsReview) {
        needsReview++;
      }
    }
    return QuranSessionReviewSummary(needsReview: needsReview, total: total);
  }

  bool get isEmpty => needsReview == 0;

  String get label => '$needsReview perlu diulang';

  String get detailLabel => isEmpty
      ? 'Belum ada ayat perlu diulang pada sesi ini.'
      : '$needsReview dari $total ayat pada sesi ini perlu diulang.';
}
