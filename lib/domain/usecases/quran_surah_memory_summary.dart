import '../../data/repositories/quran_memorization_store.dart';
import '../entities/qflow_content.dart';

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

  const QuranSurahMemorySummary({
    required this.surah,
    required this.total,
    this.memorized = 0,
    this.needsReview = 0,
    this.focused = 0,
  });

  factory QuranSurahMemorySummary.from({
    required String surah,
    required Iterable<QuranVerse> verses,
    Map<String, QuranMemoryStatus> marks = const <String, QuranMemoryStatus>{},
    Set<String> focusedIds = const <String>{},
  }) {
    int total = 0;
    int memorized = 0;
    int needsReview = 0;
    int focused = 0;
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
    }
    return QuranSurahMemorySummary(
      surah: surah,
      total: total,
      memorized: memorized,
      needsReview: needsReview,
      focused: focused,
    );
  }

  /// Ayat yang sudah punya status Terhafal atau Perlu diulang.
  int get rated => memorized + needsReview;

  int get unrated {
    final int value = total - rated;
    return value < 0 ? 0 : value;
  }

  bool get isEmpty => rated == 0 && focused == 0;

  bool get hasPriority => needsReview > 0 || focused > 0;

  double get memorizedRatio =>
      total == 0 ? 0 : (memorized / total).clamp(0, 1).toDouble();

  String get headline => '$surah · $total ayat';

  String get summaryLabel =>
      '$memorized terhafal · $needsReview perlu diulang · $focused fokus';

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
    return 'Belum ada status pada surah ini. Evaluasi sesi akan mengisi '
        'ringkasan.';
  }
}
