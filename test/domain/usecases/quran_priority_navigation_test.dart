import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/quran_memorization_store.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/domain/usecases/quran_priority_navigation.dart';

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

  test('finds the next needs-review verse after the current index', () {
    final QuranPriorityJump? jump = nextQuranPriorityJump(
      currentIndex: 0,
      verses: verses,
      marks: const <String, QuranMemoryStatus>{
        '1:1': QuranMemoryStatus.needsReview,
        '1:3': QuranMemoryStatus.needsReview,
      },
      focusedIds: const <String>{},
    );

    expect(jump, isNotNull);
    expect(jump!.index, 2);
    expect(jump.needsReview, isTrue);
    expect(jump.focused, isFalse);
    expect(jump.reason, 'Perlu diulang');
  });

  test('finds a focus-only target and combines both reasons', () {
    final QuranPriorityJump? focusOnly = nextQuranPriorityJump(
      currentIndex: 0,
      verses: verses,
      marks: const <String, QuranMemoryStatus>{},
      focusedIds: const <String>{'1:4'},
    );
    expect(focusOnly?.index, 3);
    expect(focusOnly?.reason, 'Fokus');

    final QuranPriorityJump? both = nextQuranPriorityJump(
      currentIndex: 0,
      verses: verses,
      marks: const <String, QuranMemoryStatus>{
        '1:2': QuranMemoryStatus.needsReview,
      },
      focusedIds: const <String>{'1:2'},
    );
    expect(both?.index, 1);
    expect(both?.reason, 'Perlu diulang + fokus');
  });

  test('review-only jump finds the nearest needs-review verse', () {
    final QuranPriorityJump? review = nextQuranReviewJump(
      currentIndex: 0,
      verses: verses,
      marks: const <String, QuranMemoryStatus>{
        '1:3': QuranMemoryStatus.needsReview,
        '1:4': QuranMemoryStatus.needsReview,
      },
    );

    expect(review, isNotNull);
    expect(review!.index, 2);
    expect(review.needsReview, isTrue);
    expect(review.focused, isFalse);
    expect(review.reason, 'Perlu diulang');
  });

  test('review-only jump ignores memorized verses and never looks back', () {
    expect(
      nextQuranReviewJump(
        currentIndex: 0,
        verses: verses,
        marks: const <String, QuranMemoryStatus>{
          '1:2': QuranMemoryStatus.memorized,
        },
      ),
      isNull,
    );
    expect(
      nextQuranReviewJump(
        currentIndex: 2,
        verses: verses,
        marks: const <String, QuranMemoryStatus>{
          '1:2': QuranMemoryStatus.needsReview,
        },
      ),
      isNull,
    );
  });

  test('focus-only jump skips nearer review verses', () {
    final QuranPriorityJump? focus = nextQuranFocusJump(
      currentIndex: 0,
      verses: verses,
      focusedIds: const <String>{'1:4'},
    );

    expect(focus, isNotNull);
    expect(focus!.index, 3);
    expect(focus.needsReview, isFalse);
    expect(focus.focused, isTrue);
    expect(focus.reason, 'Fokus');
  });

  test('focus-only jump ignores review-only verses and does not look back', () {
    expect(
      nextQuranFocusJump(
        currentIndex: 0,
        verses: verses,
        focusedIds: const <String>{'1:1'},
      ),
      isNull,
    );
    expect(
      nextQuranFocusJump(
        currentIndex: 2,
        verses: verses,
        focusedIds: const <String>{'1:2'},
      ),
      isNull,
    );
  });

  test('first priority jump finds the earliest review or focus verse', () {
    final QuranPriorityJump? first = firstQuranPriorityJump(
      verses: verses,
      marks: const <String, QuranMemoryStatus>{
        '1:2': QuranMemoryStatus.needsReview,
        '1:4': QuranMemoryStatus.needsReview,
      },
      focusedIds: const <String>{'1:3'},
    );

    expect(first?.index, 1);
    expect(first?.reason, 'Perlu diulang');

    final QuranPriorityJump? fromStart = firstQuranPriorityJump(
      verses: verses,
      marks: const <String, QuranMemoryStatus>{
        '1:1': QuranMemoryStatus.needsReview,
      },
      focusedIds: const <String>{'1:4'},
    );
    expect(fromStart?.index, 0);
    expect(fromStart?.reason, 'Perlu diulang');
  });

  test('first priority jump is null without priorities', () {
    expect(
      firstQuranPriorityJump(
        verses: verses,
        marks: const <String, QuranMemoryStatus>{},
        focusedIds: const <String>{},
      ),
      isNull,
    );
    expect(
      firstQuranPriorityJump(
        verses: const <QuranVerse>[],
        marks: const <String, QuranMemoryStatus>{
          '1:1': QuranMemoryStatus.needsReview,
        },
        focusedIds: const <String>{},
      ),
      isNull,
    );
  });

  test('does not move backward and returns null at the end', () {
    expect(
      nextQuranPriorityJump(
        currentIndex: 2,
        verses: verses,
        marks: const <String, QuranMemoryStatus>{
          '1:1': QuranMemoryStatus.needsReview,
        },
        focusedIds: const <String>{},
      ),
      isNull,
    );
    expect(
      nextQuranPriorityJump(
        currentIndex: 3,
        verses: verses,
        marks: const <String, QuranMemoryStatus>{},
        focusedIds: const <String>{'1:2'},
      ),
      isNull,
    );
  });
}
