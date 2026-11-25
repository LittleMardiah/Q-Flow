import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/domain/usecases/quran_note_navigation.dart';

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
  group('firstQuranNoteJump', () {
    test('finds the earliest noted verse including index zero', () {
      final List<QuranVerse> verses = <QuranVerse>[
        verse(1),
        verse(2),
        verse(3),
      ];
      final QuranNoteJump? jump = firstQuranNoteJump(
        verses: verses,
        notes: <String, String>{
          '1:1': 'catatan pertama',
          '1:2': '   ',
          '1:3': 'catatan ketiga',
        },
      );

      expect(jump, isNotNull);
      expect(jump!.index, 0);
      expect(jump.verse.id, '1:1');
    });

    test('returns null when no non-blank note exists', () {
      final List<QuranVerse> verses = <QuranVerse>[verse(1), verse(2)];
      expect(
        firstQuranNoteJump(verses: verses, notes: const <String, String>{}),
        isNull,
      );
      expect(
        firstQuranNoteJump(
          verses: verses,
          notes: <String, String>{'1:1': '  ', '1:2': '\n'},
        ),
        isNull,
      );
    });
  });

  group('nextQuranNoteJump', () {
    test('finds the next noted verse and ignores blank notes', () {
      final List<QuranVerse> verses = <QuranVerse>[
        verse(1),
        verse(2),
        verse(3),
        verse(4),
      ];
      final QuranNoteJump? jump = nextQuranNoteJump(
        currentIndex: 0,
        verses: verses,
        notes: <String, String>{
          '1:1': 'catatan ayat aktif',
          '1:2': '   ',
          '1:4': 'catatan berikutnya',
        },
      );

      expect(jump, isNotNull);
      expect(jump!.index, 3);
      expect(jump.verse.id, '1:4');
    });

    test('only searches forward and returns null when no note remains', () {
      final List<QuranVerse> verses = <QuranVerse>[verse(1), verse(2)];
      expect(
        nextQuranNoteJump(
          currentIndex: 1,
          verses: verses,
          notes: <String, String>{'1:1': 'sudah lewat'},
        ),
        isNull,
      );
      expect(
        nextQuranNoteJump(
          currentIndex: 0,
          verses: verses,
          notes: const <String, String>{},
        ),
        isNull,
      );
      expect(
        nextQuranNoteJump(
          currentIndex: -2,
          verses: verses,
          notes: <String, String>{'1:2': 'catatan'},
        ),
        isNull,
      );
    });
  });
}
