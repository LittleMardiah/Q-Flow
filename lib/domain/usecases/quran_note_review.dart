import '../entities/qflow_content.dart';

/// Ayat bercatatan pada satu surah aktif untuk sesi murojaah cepat.
///
/// Hanya ayat pada [verses] yang dipertimbangkan, sehingga catatan dari surah
/// lain tidak pernah bocor ke sesi. Duplikat dibuang, catatan kosong diabaikan,
/// dan urutan akhir mengikuti nomor ayat.
class QuranNoteReviewFocus {
  final List<QuranVerse> verses;
  final Map<String, String> notes;

  const QuranNoteReviewFocus({required this.verses, required this.notes});

  static QuranNoteReviewFocus? from({
    required Iterable<QuranVerse> verses,
    required Map<String, String> notes,
  }) {
    final Map<String, QuranVerse> unique = <String, QuranVerse>{};
    for (final QuranVerse verse in verses) {
      unique.putIfAbsent(verse.id, () => verse);
    }
    final List<QuranVerse> selected =
        unique.values
            .where(
              (QuranVerse verse) => (notes[verse.id] ?? '').trim().isNotEmpty,
            )
            .toList(growable: false)
          ..sort((QuranVerse a, QuranVerse b) => a.ayah.compareTo(b.ayah));
    if (selected.isEmpty) {
      return null;
    }
    return QuranNoteReviewFocus(
      verses: selected,
      notes: <String, String>{
        for (final QuranVerse verse in selected) verse.id: notes[verse.id]!,
      },
    );
  }
}
