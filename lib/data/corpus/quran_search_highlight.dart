import 'quran_cross_language_search.dart';

/// Rentang teks yang harus ditebalkan saat menampilkan hasil pencarian.
typedef QuranHighlightRange = ({int start, int end});

/// Pencocokan kata kunci untuk penebalan hasil pencarian.
///
/// - Ayat Arab dicocokkan per kata setelah harakat/tanwin/awalan `الـ`
///   dinormalisasi, sehingga `الموت`, `موت`, dan `Maut` menunjuk kata yang
///   sama tanpa mengubah teks asli ayat.
/// - Terjemahan dicocokkan lintas bahasa (`maut` ↔ `death` ↔ `kematian`)
///   memakai istilah konsep yang sama dengan mesin pencarian.
abstract final class QuranSearchHighlight {
  static final RegExp _arabicToken = RegExp(r'\S+');

  static List<QuranHighlightRange> arabicWordRanges(
    String arabic,
    Iterable<String> needles,
  ) {
    if (arabic.isEmpty) {
      return const <QuranHighlightRange>[];
    }
    final List<String> normalized = needles
        .map(QuranCrossLanguageSearch.normalizeArabic)
        .where((String needle) => needle.length >= 2)
        .toSet()
        .toList(growable: false);
    if (normalized.isEmpty) {
      return const <QuranHighlightRange>[];
    }
    final List<QuranHighlightRange> ranges = <QuranHighlightRange>[];
    for (final RegExpMatch match in _arabicToken.allMatches(arabic)) {
      final String token = match[0]!;
      final String norm = QuranCrossLanguageSearch.normalizeArabic(token);
      if (normalized.any(norm.contains)) {
        ranges.add((start: match.start, end: match.end));
      }
    }
    return ranges;
  }

  /// Rentang kecocokan pada terjemahan (`id`/`en`) untuk semua istilah konsep.
  static List<QuranHighlightRange> translationRanges(
    String text,
    Iterable<String> needles,
  ) {
    if (text.isEmpty) {
      return const <QuranHighlightRange>[];
    }
    final List<String> sorted =
        needles
            .map((String needle) => needle.trim().toLowerCase())
            .where((String needle) => needle.length >= 2)
            .toSet()
            .toList()
          ..sort((String a, String b) => b.length.compareTo(a.length));
    if (sorted.isEmpty) {
      return const <QuranHighlightRange>[];
    }
    final List<QuranHighlightRange> found = <QuranHighlightRange>[];
    for (final String needle in sorted) {
      final RegExp pattern = RegExp(
        '\\b${RegExp.escape(needle)}\\b',
        caseSensitive: false,
        unicode: true,
      );
      for (final RegExpMatch match in pattern.allMatches(text)) {
        final bool overlaps = found.any(
          (QuranHighlightRange range) =>
              match.start < range.end && match.end > range.start,
        );
        if (!overlaps) {
          found.add((start: match.start, end: match.end));
        }
      }
    }
    found.sort(
      (QuranHighlightRange a, QuranHighlightRange b) =>
          a.start.compareTo(b.start),
    );
    return found;
  }
}
