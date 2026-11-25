import '../entities/qflow_content.dart';

/// Target ayat bercatatan berikutnya di dalam urutan sesi Quran.
class QuranNoteJump {
  final int index;
  final QuranVerse verse;

  const QuranNoteJump({required this.index, required this.verse});
}

/// Mencari ayat setelah [currentIndex] yang memiliki catatan tidak kosong.
///
/// Pencarian hanya maju sehingga ayat yang sudah lewat tidak diputar ulang dan
/// ayat yang dilewati tidak dievaluasi. Catatan kosong/spasi diabaikan.
QuranNoteJump? nextQuranNoteJump({
  required int currentIndex,
  required List<QuranVerse> verses,
  required Map<String, String> notes,
}) {
  if (currentIndex < -1 || currentIndex >= verses.length) {
    return null;
  }
  for (int index = currentIndex + 1; index < verses.length; index++) {
    final QuranVerse verse = verses[index];
    if ((notes[verse.id] ?? '').trim().isNotEmpty) {
      return QuranNoteJump(index: index, verse: verse);
    }
  }
  return null;
}

/// Mencari ayat bercatatan pertama dari awal sesi. Dipakai untuk kembali ke
/// ayat bercatatan paling awal setelah pengguna melewatinya.
QuranNoteJump? firstQuranNoteJump({
  required List<QuranVerse> verses,
  required Map<String, String> notes,
}) {
  return nextQuranNoteJump(currentIndex: -1, verses: verses, notes: notes);
}
