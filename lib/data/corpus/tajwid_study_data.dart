import '../../domain/entities/qflow_content.dart';
import 'tajwid_browse_index.dart';

/// Data Deck Tajwid yang sudah difilter, diurutkan, dan diindeks.
///
/// Pembentukan data ini membaca 6.198 anotasi dan seluruh baris ayat terkait,
/// lalu memvalidasi markup. Karena hasilnya tidak bergantung pada state layar,
/// repository dapat menyimpannya selama sesi Study agar perpindahan
/// Quran <-> Tajwid atau buka-tutup deck tidak mengulang pekerjaan tersebut.
class TajwidStudyData {
  final List<TajwidItem> items;

  /// Ayat yang benar-benar memiliki anotasi valid, dipakai bersama oleh kartu,
  /// audio, tautan contoh, dan handoff ke Deck Quran.
  final Map<String, QuranVerse> versesById;
  final TajwidBrowseIndex browseIndex;

  const TajwidStudyData._({
    required this.items,
    required this.versesById,
    required this.browseIndex,
  });

  /// [source] adalah katalog anotasi; [loadedVerses] boleh berisi ayat tanpa
  /// anotasi. Hanya ayat yang markup-nya tervalidasi dan memiliki minimal satu
  /// segmen berwarna yang dipertahankan, sama seperti perilaku layar lama.
  factory TajwidStudyData.build({
    required Iterable<TajwidItem> source,
    required Iterable<QuranVerse> loadedVerses,
  }) {
    final Map<String, QuranVerse> byId = <String, QuranVerse>{
      for (final QuranVerse verse in loadedVerses) verse.id: verse,
    };
    final List<TajwidItem> items = <TajwidItem>[];
    final Map<String, QuranVerse> annotatedById = <String, QuranVerse>{};
    for (final TajwidItem item in source) {
      final QuranVerse? verse = byId[item.verseId];
      if (verse == null) {
        continue;
      }
      if (!verse.tajwidSegments.any(
        (TajwidSegment segment) => segment.rule != TajwidRule.none,
      )) {
        continue;
      }
      items.add(item);
      annotatedById[item.verseId] = verse;
    }
    items.sort((TajwidItem a, TajwidItem b) {
      final QuranVerse verseA = annotatedById[a.verseId]!;
      final QuranVerse verseB = annotatedById[b.verseId]!;
      final int surahOrder = (verseA.surahNumber ?? 0).compareTo(
        verseB.surahNumber ?? 0,
      );
      if (surahOrder != 0) {
        return surahOrder;
      }
      return verseA.ayah.compareTo(verseB.ayah);
    });
    return TajwidStudyData._(
      items: List<TajwidItem>.unmodifiable(items),
      versesById: Map<String, QuranVerse>.unmodifiable(annotatedById),
      browseIndex: TajwidBrowseIndex.build(items, annotatedById),
    );
  }
}
