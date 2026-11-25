import '../entities/qflow_content.dart';

/// Ayat bercatatan lintas seluruh korpus untuk sesi murojaah global.
///
/// Hanya id yang diminta yang dipertimbangkan. Ayat yang tidak ditemukan di
/// korpus dihitung sebagai [missing] agar UI dapat memberi tahu pengguna tanpa
/// menggagalkan sesi. Ayat unik diurutkan kanonik: nomor surah, nama surah,
/// lalu nomor ayat.
class QuranGlobalNoteReview {
  final List<QuranVerse> verses;
  final Map<String, String> notes;
  final int missing;

  const QuranGlobalNoteReview({
    required this.verses,
    required this.notes,
    required this.missing,
  });

  static QuranGlobalNoteReview? from({
    required Iterable<String> verseIds,
    required Iterable<QuranVerse> loadedVerses,
    required Map<String, String> notes,
  }) {
    final Set<String> requested = <String>{
      for (final String id in verseIds)
        if (id.trim().isNotEmpty) id,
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
    final List<QuranVerse> selected =
        loaded.values
            .where(
              (QuranVerse verse) => (notes[verse.id] ?? '').trim().isNotEmpty,
            )
            .toList(growable: false)
          ..sort(_compareVerses);
    if (selected.isEmpty) {
      return null;
    }
    return QuranGlobalNoteReview(
      verses: selected,
      notes: <String, String>{
        for (final QuranVerse verse in selected) verse.id: notes[verse.id]!,
      },
      missing: missing,
    );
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
