import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/domain/usecases/quran_global_note_review.dart';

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
  group('QuranGlobalNoteReview', () {
    test('sorts noted verses canonically and reports missing corpus ids', () {
      final QuranGlobalNoteReview? focus = QuranGlobalNoteReview.from(
        verseIds: <String>['1:1', '2:255', '999:1'],
        loadedVerses: <QuranVerse>[
          verse(id: '2:255', surahNumber: 2, surah: 'Al-Baqarah', ayah: 255),
          verse(id: '1:1', surahNumber: 1, surah: 'Al-Fatihah', ayah: 1),
          verse(id: '1:1', surahNumber: 1, surah: 'Al-Fatihah', ayah: 1),
        ],
        notes: <String, String>{
          '1:1': 'mad',
          '2:255': 'ayat kursi',
          '999:1': 'id lama',
        },
      );

      expect(focus, isNotNull);
      expect(focus!.verses.map((QuranVerse item) => item.id), <String>[
        '1:1',
        '2:255',
      ]);
      expect(focus.notes, <String, String>{
        '1:1': 'mad',
        '2:255': 'ayat kursi',
      });
      expect(focus.missing, 1);
    });

    test('ignores blank notes and returns null without usable verses', () {
      expect(
        QuranGlobalNoteReview.from(
          verseIds: <String>['1:1'],
          loadedVerses: <QuranVerse>[
            verse(id: '1:1', surahNumber: 1, surah: 'Al-Fatihah', ayah: 1),
          ],
          notes: <String, String>{'1:1': '   '},
        ),
        isNull,
      );
      expect(
        QuranGlobalNoteReview.from(
          verseIds: <String>['999:1'],
          loadedVerses: const <QuranVerse>[],
          notes: <String, String>{'999:1': 'id lama'},
        ),
        isNull,
      );
    });
  });
}
