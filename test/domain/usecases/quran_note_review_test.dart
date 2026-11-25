import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/domain/usecases/quran_note_review.dart';

QuranVerse verse(int ayah) {
  return QuranVerse(
    id: '1:$ayah',
    juz: 1,
    surah: 'Al-Fatihah',
    surahNumber: 1,
    ayah: ayah,
    arabic: 'ayat $ayah',
    translation: 'verse $ayah',
  );
}

void main() {
  group('QuranNoteReviewFocus', () {
    test('keeps unique noted verses from the surah in ayah order', () {
      final QuranNoteReviewFocus? focus = QuranNoteReviewFocus.from(
        verses: <QuranVerse>[verse(3), verse(1), verse(2), verse(1)],
        notes: <String, String>{
          '1:1': 'mad',
          '1:2': '   ',
          '1:3': 'waqaf',
          '2:1': 'catatan surah lain',
        },
      );

      expect(focus, isNotNull);
      expect(focus!.verses.map((QuranVerse item) => item.id), <String>[
        '1:1',
        '1:3',
      ]);
      expect(focus.notes, <String, String>{'1:1': 'mad', '1:3': 'waqaf'});
    });

    test('returns null when no active-surah verse has a note', () {
      expect(
        QuranNoteReviewFocus.from(
          verses: <QuranVerse>[verse(1), verse(2)],
          notes: <String, String>{'1:1': ' ', '2:1': 'surah lain'},
        ),
        isNull,
      );
    });
  });
}
