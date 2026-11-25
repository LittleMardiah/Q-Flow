import '../../data/repositories/quran_memorization_store.dart';
import '../entities/qflow_content.dart';

/// Target ayat berikutnya yang sudah berstatus Terhafal di dalam sesi aktif.
class QuranMemorizedJump {
  final int index;

  const QuranMemorizedJump({required this.index});
}

/// Mencari ayat setelah [currentIndex] yang berstatus Terhafal.
///
/// Pencarian hanya maju agar urutan sesi tetap deterministik dan ayat yang
/// sudah lewat tidak diputar ulang. Status perlu diulang atau fokus tidak
/// menjadi target aksi khusus ini.
QuranMemorizedJump? nextQuranMemorizedJump({
  required int currentIndex,
  required List<QuranVerse> verses,
  required Map<String, QuranMemoryStatus> marks,
}) {
  if (currentIndex < -1 || currentIndex >= verses.length) {
    return null;
  }
  for (int index = currentIndex + 1; index < verses.length; index++) {
    if (marks[verses[index].id] == QuranMemoryStatus.memorized) {
      return QuranMemorizedJump(index: index);
    }
  }
  return null;
}

/// Mencari ayat Terhafal pertama dari awal sesi. Dipakai untuk kembali ke ayat
/// Terhafal paling awal setelah pengguna melewatinya.
QuranMemorizedJump? firstQuranMemorizedJump({
  required List<QuranVerse> verses,
  required Map<String, QuranMemoryStatus> marks,
}) {
  return nextQuranMemorizedJump(currentIndex: -1, verses: verses, marks: marks);
}
