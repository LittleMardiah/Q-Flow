import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/quran_memorization_store.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/domain/usecases/quran_memorized_navigation.dart';

void main() {
  const List<QuranVerse> verses = <QuranVerse>[
    QuranVerse(
      id: '1:1',
      juz: 1,
      surah: 'Al-Fatihah',
      ayah: 1,
      arabic: 'بِسْمِ',
      translation: 'Dengan nama',
    ),
    QuranVerse(
      id: '1:2',
      juz: 1,
      surah: 'Al-Fatihah',
      ayah: 2,
      arabic: 'ٱلْحَمْدُ',
      translation: 'Segala puji',
    ),
    QuranVerse(
      id: '1:3',
      juz: 1,
      surah: 'Al-Fatihah',
      ayah: 3,
      arabic: 'ٱلرَّحْمَٰنِ',
      translation: 'Yang Maha Pengasih',
    ),
    QuranVerse(
      id: '1:4',
      juz: 1,
      surah: 'Al-Fatihah',
      ayah: 4,
      arabic: 'مَٰلِكِ',
      translation: 'Pemilik',
    ),
  ];

  test('finds the nearest memorized verse after the current index', () {
    final QuranMemorizedJump? jump = nextQuranMemorizedJump(
      currentIndex: 0,
      verses: verses,
      marks: const <String, QuranMemoryStatus>{
        '1:2': QuranMemoryStatus.memorized,
        '1:3': QuranMemoryStatus.needsReview,
        '1:4': QuranMemoryStatus.memorized,
      },
    );

    expect(jump, isNotNull);
    expect(jump!.index, 1);
  });

  test('ignores needs-review status and never looks backward', () {
    expect(
      nextQuranMemorizedJump(
        currentIndex: 0,
        verses: verses,
        marks: const <String, QuranMemoryStatus>{
          '1:2': QuranMemoryStatus.needsReview,
          '1:3': QuranMemoryStatus.needsReview,
        },
      ),
      isNull,
    );
    expect(
      nextQuranMemorizedJump(
        currentIndex: 2,
        verses: verses,
        marks: const <String, QuranMemoryStatus>{
          '1:2': QuranMemoryStatus.memorized,
        },
      ),
      isNull,
    );
  });

  group('firstQuranMemorizedJump', () {
    test('finds the earliest memorized verse and ignores review marks', () {
      final QuranMemorizedJump? jump = firstQuranMemorizedJump(
        verses: verses,
        marks: const <String, QuranMemoryStatus>{
          '1:1': QuranMemoryStatus.needsReview,
          '1:2': QuranMemoryStatus.memorized,
          '1:4': QuranMemoryStatus.memorized,
        },
      );

      expect(jump?.index, 1);
    });

    test('returns null when the session has no memorized verse', () {
      expect(
        firstQuranMemorizedJump(
          verses: verses,
          marks: const <String, QuranMemoryStatus>{
            '1:1': QuranMemoryStatus.needsReview,
          },
        ),
        isNull,
      );
      expect(
        firstQuranMemorizedJump(
          verses: const <QuranVerse>[],
          marks: const <String, QuranMemoryStatus>{},
        ),
        isNull,
      );
    });
  });

  test('handles the start sentinel and invalid bounds', () {
    final QuranMemorizedJump? fromSentinel = nextQuranMemorizedJump(
      currentIndex: -1,
      verses: verses,
      marks: const <String, QuranMemoryStatus>{
        '1:1': QuranMemoryStatus.memorized,
      },
    );
    expect(fromSentinel?.index, 0);

    expect(
      nextQuranMemorizedJump(
        currentIndex: -2,
        verses: verses,
        marks: const <String, QuranMemoryStatus>{
          '1:1': QuranMemoryStatus.memorized,
        },
      ),
      isNull,
    );
    expect(
      nextQuranMemorizedJump(
        currentIndex: verses.length,
        verses: verses,
        marks: const <String, QuranMemoryStatus>{
          '1:1': QuranMemoryStatus.memorized,
        },
      ),
      isNull,
    );
  });
}
