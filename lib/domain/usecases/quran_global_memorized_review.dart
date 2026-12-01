import '../entities/qflow_content.dart';

/// Ayat berstatus Terhafal lintas seluruh korpus untuk sesi murojaah global.
///
/// Hanya id yang diminta yang dipertimbangkan. Ayat yang tidak ditemukan di
/// korpus dihitung sebagai [missing] agar UI dapat memberi tahu pengguna tanpa
/// menggagalkan sesi. Ayat unik diurutkan kanonik: nomor surah, nama surah,
/// lalu nomor ayat.
class QuranGlobalMemorizedReview {
  final List<QuranVerse> verses;
  final int missing;

  const QuranGlobalMemorizedReview({
    required this.verses,
    required this.missing,
  });

  static QuranGlobalMemorizedReview? from({
    required Iterable<String> verseIds,
    required Iterable<QuranVerse> loadedVerses,
  }) {
    // Id dinormalisasi sebelum dicocokkan agar penanda ber-spasi tepi (mis.
    // dari data lama/deep-link) tidak dihitung sebagai ayat hilang dan tidak
    // membuat duplikat "1:1" vs " 1:1 ".
    final Set<String> requested = <String>{
      for (final String id in verseIds)
        if (id.trim().isNotEmpty) id.trim(),
    };
    final Map<String, QuranVerse> loaded = <String, QuranVerse>{};
    for (final QuranVerse verse in loadedVerses) {
      if (requested.contains(verse.id)) {
        loaded.putIfAbsent(verse.id, () => verse);
      }
    }
    final int missing = requested
        .where((String id) => !loaded.containsKey(id))
        .length;
    final List<QuranVerse> selected = loaded.values.toList(growable: false)
      ..sort(_compareVerses);
    if (selected.isEmpty) {
      return null;
    }
    return QuranGlobalMemorizedReview(verses: selected, missing: missing);
  }

  static int _compareVerses(QuranVerse a, QuranVerse b) {
    final int bySurah = (a.surahNumber ?? 9999).compareTo(
      b.surahNumber ?? 9999,
    );
    if (bySurah != 0) {
      return bySurah;
    }
    final int byName = a.surah.compareTo(b.surah);
    if (byName != 0) {
      return byName;
    }
    return a.ayah.compareTo(b.ayah);
  }
}
