import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/domain/usecases/quran_global_memorized_review.dart';

QuranVerse verse({
  required String id,
  required int surahNumber,
  required String surah,
  required int ayah,
}) {
  return QuranVerse(
    id: id,
    juz: 1,
    surah: surah,
    surahNumber: surahNumber,
    ayah: ayah,
    arabic: 'ayat $id',
    translation: 'verse $id',
  );
}

void main() {
  group('QuranGlobalMemorizedReview', () {
    test('sorts memorized verses canonically and reports missing ids', () {
      final QuranGlobalMemorizedReview? focus = QuranGlobalMemorizedReview.from(
        verseIds: <String>['2:255', '1:1', '999:1', '1:1'],
        loadedVerses: <QuranVerse>[
          verse(id: '2:255', surahNumber: 2, surah: 'Al-Baqarah', ayah: 255),
          verse(id: '1:1', surahNumber: 1, surah: 'Al-Fatihah', ayah: 1),
          verse(id: '1:1', surahNumber: 1, surah: 'Al-Fatihah', ayah: 1),
        ],
      );

      expect(focus, isNotNull);
      expect(focus!.verses.map((QuranVerse item) => item.id), <String>[
        '1:1',
        '2:255',
      ]);
      expect(focus.missing, 1);
    });

    test('returns null when no requested memorized verse exists', () {
      expect(
        QuranGlobalMemorizedReview.from(
          verseIds: <String>['999:1'],
          loadedVerses: const <QuranVerse>[],
        ),
        isNull,
      );
      expect(
        QuranGlobalMemorizedReview.from(
          verseIds: const <String>[],
          loadedVerses: <QuranVerse>[
            verse(id: '1:1', surahNumber: 1, surah: 'Al-Fatihah', ayah: 1),
          ],
        ),
        isNull,
      );
    });
  });
}
