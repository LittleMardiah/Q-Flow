import '../../data/repositories/quran_memorization_store.dart';
import '../entities/qflow_content.dart';

/// Target lompatan berikutnya di dalam daftar ayat sesi yang sedang aktif.
class QuranPriorityJump {
  final int index;
  final bool needsReview;
  final bool focused;

  const QuranPriorityJump({
    required this.index,
    required this.needsReview,
    required this.focused,
  });

  String get reason {
    if (needsReview && focused) {
      return 'Perlu diulang + fokus';
    }
    if (needsReview) {
      return 'Perlu diulang';
    }
    return 'Fokus';
  }
}

/// Mencari ayat berikutnya (setelah [currentIndex]) yang berstatus perlu
/// diulang atau bertanda fokus. Pencarian hanya maju agar urutan sesi tetap
/// deterministik dan tidak memutar ulang ayat yang sudah lewat.
QuranPriorityJump? nextQuranPriorityJump({
  required int currentIndex,
  required List<QuranVerse> verses,
  required Map<String, QuranMemoryStatus> marks,
  required Set<String> focusedIds,
}) {
  if (currentIndex < -1 || currentIndex >= verses.length) {
    return null;
  }
  for (int index = currentIndex + 1; index < verses.length; index++) {
    final String verseId = verses[index].id;
    final bool needsReview = marks[verseId] == QuranMemoryStatus.needsReview;
    final bool focused = focusedIds.contains(verseId);
    if (needsReview || focused) {
      return QuranPriorityJump(
        index: index,
        needsReview: needsReview,
        focused: focused,
      );
    }
  }
  return null;
}

/// Mencari ayat prioritas pertama dari awal sesi. Dipakai untuk kembali ke
/// ayat perlu diulang/fokus paling awal setelah pengguna melewatinya.
QuranPriorityJump? firstQuranPriorityJump({
  required List<QuranVerse> verses,
  required Map<String, QuranMemoryStatus> marks,
  required Set<String> focusedIds,
}) {
  return nextQuranPriorityJump(
    currentIndex: -1,
    verses: verses,
    marks: marks,
    focusedIds: focusedIds,
  );
}

/// Mencari ayat berikutnya yang berstatus perlu diulang saja. Ayat fokus
/// tanpa status review dilewati agar aksi ini tetap spesifik.
QuranPriorityJump? nextQuranReviewJump({
  required int currentIndex,
  required List<QuranVerse> verses,
  required Map<String, QuranMemoryStatus> marks,
}) {
  if (currentIndex < -1 || currentIndex >= verses.length) {
    return null;
  }
  for (int index = currentIndex + 1; index < verses.length; index++) {
    if (marks[verses[index].id] == QuranMemoryStatus.needsReview) {
      return QuranPriorityJump(index: index, needsReview: true, focused: false);
    }
  }
  return null;
}

/// Mencari ayat bertanda fokus berikutnya tanpa memperhatikan status perlu
/// diulang. Aksi ini melengkapi lompatan prioritas ketika ayat prioritas
/// terdekat bukan ayat fokus.
QuranPriorityJump? nextQuranFocusJump({
  required int currentIndex,
  required List<QuranVerse> verses,
  required Set<String> focusedIds,
}) {
  if (currentIndex < -1 || currentIndex >= verses.length) {
    return null;
  }
  for (int index = currentIndex + 1; index < verses.length; index++) {
    if (focusedIds.contains(verses[index].id)) {
      return QuranPriorityJump(index: index, needsReview: false, focused: true);
    }
  }
  return null;
}
