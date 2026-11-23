import '../../domain/entities/qflow_content.dart';

/// Indeks jelajah katalog Tajwid yang dibangun sekali.
///
/// Sebelumnya layar Tajwid memindai seluruh katalog (6.198 item) pada setiap
/// getter `scope`, `laws`, dan `lawItems` yang dipanggil saat build. Index ini
/// mengelompokkan item per juz/surah dan menyimpan daftar surah per juz agar
/// perpindahan filter hanya membaca potongan yang relevan.
class TajwidBrowseIndex {
  final Map<int, Map<String, List<TajwidItem>>> _itemsByLocation;
  final Map<int, List<String>> _surahsByJuz;
  final List<int> _juzOptions;

  const TajwidBrowseIndex._(
    this._itemsByLocation,
    this._surahsByJuz,
    this._juzOptions,
  );

  factory TajwidBrowseIndex.build(
    Iterable<TajwidItem> items,
    Map<String, QuranVerse> versesById,
  ) {
    final Map<int, Map<String, List<TajwidItem>>> byLocation =
        <int, Map<String, List<TajwidItem>>>{};
    final Map<int, Set<String>> surahSets = <int, Set<String>>{};
    for (final TajwidItem item in items) {
      final QuranVerse? verse = versesById[item.verseId];
      if (verse == null) {
        continue;
      }
      final Map<String, List<TajwidItem>> bySurah = byLocation.putIfAbsent(
        verse.juz,
        () => <String, List<TajwidItem>>{},
      );
      (bySurah[verse.surah] ??= <TajwidItem>[]).add(item);
      (surahSets[verse.juz] ??= <String>{}).add(verse.surah);
    }
    final List<int> juzs = byLocation.keys.toList()..sort();
    final Map<int, List<String>> surahsByJuz = <int, List<String>>{
      for (final int juz in juzs)
        // Pertahankan urutan kemunculan pada katalog/korpus (bukan alfabetis)
        // agar surah pembuka juz tetap menjadi pilihan awal seperti sebelumnya.
        juz: List<String>.unmodifiable(surahSets[juz] ?? const <String>{}),
    };
    return TajwidBrowseIndex._(
      <int, Map<String, List<TajwidItem>>>{
        for (final MapEntry<int, Map<String, List<TajwidItem>>> entry
            in byLocation.entries)
          entry.key: <String, List<TajwidItem>>{
            for (final MapEntry<String, List<TajwidItem>> surah
                in entry.value.entries)
              surah.key: List<TajwidItem>.unmodifiable(surah.value),
          },
      },
      Map<int, List<String>>.unmodifiable(surahsByJuz),
      List<int>.unmodifiable(juzs),
    );
  }

  List<int> get juzOptions => _juzOptions;

  List<String> surahsForJuz(int juz) => _surahsByJuz[juz] ?? const <String>[];

  List<TajwidItem> itemsFor(int juz, String? surah) {
    if (surah == null) {
      return const <TajwidItem>[];
    }
    return _itemsByLocation[juz]?[surah] ?? const <TajwidItem>[];
  }
}
