import 'dart:math';

import '../../data/corpus/tajwid_catalog.dart';
import '../entities/qflow_content.dart';

/// Satu soal identifikasi hukum dari ayat nyata dengan empat opsi unik.
class TajwidQuizQuestion {
  final String verseId;
  final String law;
  final String summary;
  final String note;
  final String? readingTip;
  final List<String> options;

  const TajwidQuizQuestion({
    required this.verseId,
    required this.law,
    required this.summary,
    required this.note,
    required this.options,
    this.readingTip,
  });
}

/// Membangun kuis Tajwid secara deterministik dari anotasi yang sudah valid.
///
/// Hanya ayat dengan tepat satu hukum yang dipakai agar jawaban tidak ambigu.
/// Kandidat diacak dengan seed tetap, lalu setiap soal mendapat tiga pengecoh
/// dari daftar 12 hukum. Jumlah soal dibatasi delapan; bila kandidat kurang,
/// kuis memakai semua kandidat yang tersedia.
class TajwidQuizBuilder {
  TajwidQuizBuilder._();

  static const int maxQuestions = 8;
  static const int optionCount = 4;
  static const int defaultSeed = 0x51A7;

  static List<TajwidQuizQuestion> build({
    required List<TajwidItem> items,
    required Set<String> availableVerseIds,
    List<String>? laws,
    int seed = defaultSeed,
    int limit = maxQuestions,
  }) {
    if (limit < 1) {
      throw ArgumentError.value(limit, 'limit', 'Must be >= 1.');
    }
    // Batas delapan soal adalah kontrak kelas; limit pemanggil yang lebih besar
    // dijepit agar kuis tidak pernah membengkak tanpa kendali.
    final int effectiveLimit = limit > maxQuestions ? maxQuestions : limit;
    // Label hukum dinormalisasi (trim) dan didedupe agar empat opsi tidak
    // pernah menampilkan label yang sama secara visual.
    final Set<String> supportedLaws = <String>{
      for (final String law in laws ?? TajwidCatalog.supportedLaws)
        if (law.trim().isNotEmpty) law.trim(),
    };
    if (supportedLaws.length < optionCount) {
      return const <TajwidQuizQuestion>[];
    }

    final Map<String, TajwidItem> candidates = <String, TajwidItem>{};
    final Map<String, String> candidateLaws = <String, String>{};
    for (final TajwidItem item in items) {
      if (item.verseId.trim().isEmpty ||
          !availableVerseIds.contains(item.verseId) ||
          candidates.containsKey(item.verseId)) {
        continue;
      }
      final List<String> derived = <String>[
        for (final String law in TajwidCatalog.lawsForVerse(item.verseId))
          if (law.trim().isNotEmpty) law.trim(),
      ];
      if (derived.length == 1 && supportedLaws.contains(derived.single)) {
        candidates[item.verseId] = item;
        candidateLaws[item.verseId] = derived.single;
      }
    }
    if (candidates.isEmpty) {
      return const <TajwidQuizQuestion>[];
    }

    final List<String> pool = candidates.keys.toList(growable: false)..sort();
    final Random random = Random(seed);
    pool.shuffle(random);
    final int questionCount = effectiveLimit < pool.length
        ? effectiveLimit
        : pool.length;
    final List<TajwidQuizQuestion> result = <TajwidQuizQuestion>[];
    for (final String verseId in pool.take(questionCount)) {
      final TajwidItem item = candidates[verseId]!;
      final String law = candidateLaws[verseId]!;
      final List<String> distractors =
          supportedLaws
              .where((String candidate) => candidate != law)
              .toList(growable: false)
            ..shuffle(random);
      final List<String> options = <String>[
        law,
        ...distractors.take(optionCount - 1),
      ]..shuffle(random);
      result.add(
        TajwidQuizQuestion(
          verseId: verseId,
          law: law,
          summary: TajwidCatalog.summaryFor(law) ?? item.summary,
          note: item.note,
          readingTip: TajwidCatalog.readingTipFor(law),
          options: List<String>.unmodifiable(options),
        ),
      );
    }
    return List<TajwidQuizQuestion>.unmodifiable(result);
  }
}
