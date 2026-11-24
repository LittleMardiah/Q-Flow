/// Navigasi berurutan di antara ayat yang cocok dengan filter hukum Tajwid.
///
/// Indeks selalu dijepit ke rentang daftar agar perubahan scope (Juz/Surah/
/// filter) tidak menghasilkan indeks di luar batas. Navigasi hanya bermakna
/// bila [total] lebih dari satu; pemanggil tetap memutuskan kapan kontrol
/// ditampilkan.
class TajwidLawNavigation {
  final int index;
  final int total;

  const TajwidLawNavigation({required this.index, required this.total});

  int get safeIndex => total <= 0 ? 0 : index.clamp(0, total - 1);

  bool get canPrevious => total > 1 && safeIndex > 0;

  bool get canNext => total > 1 && safeIndex < total - 1;

  bool get isActive => total > 1;

  int? target(int delta) {
    final int next = safeIndex + delta;
    if (total <= 0 || next < 0 || next >= total) {
      return null;
    }
    return next;
  }

  int? get previousIndex => target(-1);

  int? get nextIndex => target(1);

  String get positionLabel =>
      total <= 0 ? 'Tidak ada ayat' : 'Ayat ${safeIndex + 1} / $total';
}
