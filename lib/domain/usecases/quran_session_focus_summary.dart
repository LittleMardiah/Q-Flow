import '../entities/qflow_content.dart';

/// Ringkasan ayat bertanda fokus pada sesi Quran yang sedang berjalan.
///
/// Hanya ayat yang benar-benar ada di [verses] yang dihitung, sehingga filter
/// review/fokus atau deck lintas surah tidak ikut menghitung penanda di luar
/// sesi aktif. Id duplikat dihitung sekali agar total tetap konsisten.
class QuranSessionFocusSummary {
  final int focused;
  final int total;

  const QuranSessionFocusSummary({required this.focused, required this.total});

  factory QuranSessionFocusSummary.fromVerses({
    required Iterable<QuranVerse> verses,
    required Set<String> focusedIds,
  }) {
    final Set<String> seen = <String>{};
    int focused = 0;
    int total = 0;
    for (final QuranVerse verse in verses) {
      if (!seen.add(verse.id)) {
        continue;
      }
      total++;
      if (focusedIds.contains(verse.id)) {
        focused++;
      }
    }
    return QuranSessionFocusSummary(focused: focused, total: total);
  }

  bool get isEmpty => focused == 0;

  String get label => '$focused ayat fokus';

  String get detailLabel => isEmpty
      ? 'Belum ada ayat bertanda fokus pada sesi ini.'
      : '$focused dari $total ayat pada sesi ini bertanda fokus.';
}
