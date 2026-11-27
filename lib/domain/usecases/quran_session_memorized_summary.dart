import '../../data/repositories/quran_memorization_store.dart';
import '../entities/qflow_content.dart';

/// Ringkasan ayat berstatus Terhafal pada sesi Quran yang sedang berjalan.
///
/// Hanya ayat unik yang benar-benar ada di [verses] yang dihitung, sehingga
/// penanda di luar sesi/filter atau deck lain tidak ikut masuk. Status Perlu
/// diulang dan ayat belum dinilai tidak dihitung.
class QuranSessionMemorizedSummary {
  final int memorized;
  final int total;

  const QuranSessionMemorizedSummary({
    required this.memorized,
    required this.total,
  });

  factory QuranSessionMemorizedSummary.fromVerses({
    required Iterable<QuranVerse> verses,
    required Map<String, QuranMemoryStatus> marks,
  }) {
    final Set<String> seen = <String>{};
    int memorized = 0;
    int total = 0;
    for (final QuranVerse verse in verses) {
      if (!seen.add(verse.id)) {
        continue;
      }
      total++;
      if (marks[verse.id] == QuranMemoryStatus.memorized) {
        memorized++;
      }
    }
    return QuranSessionMemorizedSummary(memorized: memorized, total: total);
  }

  bool get isEmpty => memorized == 0;

  String get label => '$memorized terhafal';

  String get detailLabel => isEmpty
      ? 'Belum ada ayat terhafal pada sesi ini.'
      : '$memorized dari $total ayat pada sesi ini sudah terhafal.';
}
