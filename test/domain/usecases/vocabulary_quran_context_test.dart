import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/corpus/qflow_corpus.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';

/// Rujukan kosakata harus menunjuk ayat yang benar-benar ada di korpus penuh.
/// Test ini mencegah id ayat karangan/typo dan memastikan frasa kunci memang
/// muncul pada ayat yang dipilih.
void main() {
  late Map<String, String> verses;

  /// Korpus Uthmani memakai tanda sukun/waqf khusus (U+06D6–U+06ED) yang
  /// tidak dipakai saat pengguna mengetik; buang juga agar frasa uji setara.
  String norm(String value) =>
      VocabularyItem.normalizeArabic(value)
          .replaceAll(RegExp(r'[\u06D6-\u06ED\u08F0-\u08FF]'), '');

  setUpAll(() {
    final Map<String, dynamic> data = jsonDecode(
      File('assets/quran/quran_id.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    verses = <String, String>{};
    for (final dynamic surahValue in data['surahs'] as List<dynamic>) {
      final Map<String, dynamic> surah = surahValue as Map<String, dynamic>;
      for (final dynamic ayahValue in surah['ayahs'] as List<dynamic>) {
        final Map<String, dynamic> ayah = ayahValue as Map<String, dynamic>;
        verses['${surah['number']}:${ayah['number']}'] =
            ayah['arabic'] as String;
      }
    }
  });

  test('every curated Quran reference exists in the bundled corpus', () {
    final List<VocabularyItem> linked = QFlowCorpus.vocabulary
        .where((VocabularyItem item) => item.hasQuranContext)
        .toList(growable: false);

    expect(linked, hasLength(39));
    expect(
      linked.map((VocabularyItem item) => item.id).toSet(),
      hasLength(linked.length),
      reason: 'id kosakata harus unik',
    );
    for (final VocabularyItem item in linked) {
      expect(
        RegExp(r'^\d{1,3}:\d{1,3}$').hasMatch(item.quranVerseId),
        isTrue,
        reason: '${item.id} harus memakai id kanonik surah:ayah',
      );
      expect(
        verses.containsKey(item.quranVerseId),
        isTrue,
        reason: '${item.id} menunjuk ayat ${item.quranVerseId} yang tidak ada',
      );
    }
  });

  test('curated key phrases actually occur in their referenced verses', () {
    const Map<String, String> expected = <String, String>{
      'vocab-2': 'ربك',
      'vocab-16': 'كتب',
      'vocab-31': 'يوم',
      'vocab-73': 'شمس',
      'vocab-117': 'ونهر',
      'vocab-121': 'يسجدان',
      'vocab-182': 'كهف',
      'vocab-198': 'كأس',
    };
    for (final MapEntry<String, String> entry in expected.entries) {
      final VocabularyItem item = QFlowCorpus.vocabulary.firstWhere(
        (VocabularyItem item) => item.id == entry.key,
      );
      expect(
        item.hasQuranContext,
        isTrue,
        reason: '${item.id} belum ditautkan',
      );
      final String verse = norm(verses[item.quranVerseId]!);
      expect(
        verse.contains(norm(entry.value)),
        isTrue,
        reason:
            '${item.id} (${item.word}) tidak cocok dengan '
            '${item.quranVerseId}',
      );
    }
  });

  test('unlinked items keep the feature optional', () {
    final List<VocabularyItem> unlinked = QFlowCorpus.vocabulary
        .where((VocabularyItem item) => !item.hasQuranContext)
        .toList(growable: false);
    expect(unlinked, isNotEmpty);
    expect(
      unlinked.every((VocabularyItem item) => item.quranVerseId.isEmpty),
      isTrue,
    );
  });
}
