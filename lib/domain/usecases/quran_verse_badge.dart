import '../../data/repositories/quran_memorization_store.dart';

/// Konteks ringkas yang ditampilkan pada kartu ayat aktif.
///
/// Status yang belum pernah disimpan tetap ditampilkan sebagai "Belum dinilai"
/// agar pembelajar tidak mengira badge hilang karena kegagalan muat. Catatan
/// hanya ditandai keberadaannya; isi catatan tidak pernah dibocorkan ke badge.
class QuranVerseBadge {
  final QuranMemoryStatus status;
  final bool hasNote;

  const QuranVerseBadge({
    this.status = QuranMemoryStatus.none,
    this.hasNote = false,
  });

  factory QuranVerseBadge.from({QuranMemoryStatus? status, String? note}) {
    return QuranVerseBadge(
      status: status ?? QuranMemoryStatus.none,
      hasNote: note?.trim().isNotEmpty ?? false,
    );
  }

  bool get hasSavedStatus => status != QuranMemoryStatus.none;

  String get statusLabel {
    switch (status) {
      case QuranMemoryStatus.memorized:
        return 'Terhafal';
      case QuranMemoryStatus.needsReview:
        return 'Perlu diulang';
      case QuranMemoryStatus.none:
        return 'Belum dinilai';
    }
  }

  String get fullStatusLabel => 'Status: $statusLabel';

  String get noteLabel => hasNote ? 'Catatan tersimpan' : '';
}
