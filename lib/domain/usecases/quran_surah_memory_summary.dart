import '../../data/repositories/quran_memorization_store.dart';
import '../entities/qflow_content.dart';

/// Memilih ayat unik berstatus Terhafal pada satu surah aktif.
///
/// Urutan selalu kanonik naik (nomor surah, lalu ayat, lalu id) agar sesi
/// murojaah tidak bergantung pada urutan input atau pengaturan acak. Penanda
/// berasal dari data yang sudah dimuat pemanggil; helper ini tidak membaca DB.
List<QuranVerse> selectMemorizedSurahVerses({
  required Iterable<QuranVerse> verses,
  required Map<String, QuranMemoryStatus> marks,
}) {
  final Map<String, QuranVerse> unique = <String, QuranVerse>{};
  for (final QuranVerse verse in verses) {
    if (marks[verse.id] != QuranMemoryStatus.memorized) {
      continue;
    }
    unique.putIfAbsent(verse.id, () => verse);
  }
  final List<QuranVerse> selected = unique.values.toList(growable: false)
    ..sort((QuranVerse a, QuranVerse b) {
      final int bySurah = (a.surahNumber ?? 9999).compareTo(
        b.surahNumber ?? 9999,
      );
      if (bySurah != 0) {
        return bySurah;
      }
      final int byAyah = a.ayah.compareTo(b.ayah);
      if (byAyah != 0) {
        return byAyah;
      }
      return a.id.compareTo(b.id);
    });
  return List<QuranVerse>.unmodifiable(selected);
}

/// Ringkasan hafalan satu surah aktif untuk perencanaan murojaah.
///
/// Perhitungan hanya memakai penanda yang sudah dimuat untuk surah tersebut
/// ([marks] dan [focusedIds]), sehingga membuka setup tidak menambah query
/// baru. Fokus adalah penanda independen: satu ayat dapat sekaligus terhafal
/// dan bertanda fokus, jadi jumlah fokus tidak mengurangi kedua status lain.
class QuranSurahMemorySummary {
  final String surah;
  final int total;
  final int memorized;
  final int needsReview;
  final int focused;

  /// Jumlah ayat unik pada surah ini yang memiliki catatan tersimpan.
  final int notes;

  const QuranSurahMemorySummary({
    required this.surah,
    required this.total,
    this.memorized = 0,
    this.needsReview = 0,
    this.focused = 0,
    this.notes = 0,
  });

  factory QuranSurahMemorySummary.from({
    required String surah,
    required Iterable<QuranVerse> verses,
    Map<String, QuranMemoryStatus> marks = const <String, QuranMemoryStatus>{},
    Set<String> focusedIds = const <String>{},
    Map<String, String> notes = const <String, String>{},
  }) {
    int total = 0;
    int memorized = 0;
    int needsReview = 0;
    int focused = 0;
    int noteCount = 0;
    final Set<String> seen = <String>{};
    for (final QuranVerse verse in verses) {
      if (!seen.add(verse.id)) {
        continue;
      }
      total++;
      switch (marks[verse.id] ?? QuranMemoryStatus.none) {
        case QuranMemoryStatus.memorized:
          memorized++;
        case QuranMemoryStatus.needsReview:
          needsReview++;
        case QuranMemoryStatus.none:
          break;
      }
      if (focusedIds.contains(verse.id)) {
        focused++;
      }
      if ((notes[verse.id] ?? '').trim().isNotEmpty) {
        noteCount++;
      }
    }
    return QuranSurahMemorySummary(
      surah: surah,
      total: total,
      memorized: memorized,
      needsReview: needsReview,
      focused: focused,
      notes: noteCount,
    );
  }

  /// Ayat yang sudah punya status Terhafal atau Perlu diulang.
  int get rated => memorized + needsReview;

  int get unrated {
    final int value = total - rated;
    return value < 0 ? 0 : value;
  }

  bool get isEmpty => rated == 0 && focused == 0 && notes == 0;

  bool get hasPriority => needsReview > 0 || focused > 0;

  double get memorizedRatio =>
      total == 0 ? 0 : (memorized / total).clamp(0, 1).toDouble();

  String get headline => '$surah · $total ayat';

  String get summaryLabel =>
      '$memorized terhafal · $needsReview perlu diulang · $focused fokus';

  String get notesLabel => '$notes ayat memiliki catatan tersimpan';

  /// Saran singkat agar pengguna tahu langkah murojaah paling masuk akal.
  String get planningHint {
    if (total == 0) {
      return 'Pilih surah untuk melihat ringkasan hafalan.';
    }
    if (needsReview > 0) {
      return 'Mulai dari $needsReview ayat perlu diulang'
          '${focused > 0 ? ', lalu $focused ayat fokus' : ''}.';
    }
    if (focused > 0) {
      return 'Belum ada status perlu diulang; murojaah $focused ayat fokus.';
    }
    if (memorized > 0) {
      return 'Semua status tersimpan aman; lanjutkan ayat yang belum dinilai '
          '($unrated ayat).';
    }
    if (notes > 0) {
      return 'Belum ada status baru; $notes catatan tersimpan siap ditinjau.';
    }
    return 'Belum ada status pada surah ini. Evaluasi sesi akan mengisi '
        'ringkasan.';
  }
}
