import '../entities/qflow_content.dart';

/// Menyaring ayat Tajwid berdasarkan satu hukum tanpa mengubah urutan indeks.
/// [lawsFor] wajib memakai sumber hukum yang sama dengan katalog aktif agar
/// hukum sekunder (multi-hukum) ikut cocok.
List<TajwidItem> filterTajwidItemsByLaw({
  required Iterable<TajwidItem> items,
  required String? law,
  required List<String> Function(TajwidItem item) lawsFor,
}) {
  final String normalized = law?.trim() ?? '';
  if (normalized.isEmpty) {
    return List<TajwidItem>.unmodifiable(items);
  }
  return List<TajwidItem>.unmodifiable(
    items.where((TajwidItem item) => lawsFor(item).contains(normalized)),
  );
}
