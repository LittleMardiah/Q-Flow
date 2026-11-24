/// Posisi ayat aktif di dalam daftar sesi Quran.
///
/// Nilai indeks selalu dijepit ke rentang daftar agar perubahan daftar/filter
/// tidak menghasilkan label atau progres di luar 0–100%.
class QuranSessionPosition {
  final int index;
  final int total;

  QuranSessionPosition({required int index, required this.total})
    : index = total <= 0 ? 0 : index.clamp(0, total - 1);

  int get current => total <= 0 ? 0 : index + 1;

  bool get canReturnToStart => index > 0;

  double get progress => total <= 0 ? 0 : current / total;

  String get label => 'Ayat $current / $total';
}
