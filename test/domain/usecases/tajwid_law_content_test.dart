import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/corpus/tajwid_catalog.dart';

void main() {
  group('Tajwid law learning content', () {
    test('all twelve laws carry a summary and a practical reading tip', () {
      const List<String> expected = <String>[
        'Mad Thabi’i',
        'Mad Lazim',
        'Mad Badal',
        'Mad Munfasil',
        'Ikhfa',
        'Izhar Halqi',
        'Ikhfa Syafawi',
        'Ghunnah',
        'Idgham Bilaghunnah',
        'Idgham Bighunnah',
        'Iqlab',
        'Qalqalah',
      ];

      expect(TajwidCatalog.laws.toSet(), expected.toSet());
      for (final String law in expected) {
        expect(TajwidCatalog.summaryFor(law)?.trim(), isNotEmpty, reason: law);
        final String? tip = TajwidCatalog.readingTipFor(law);
        expect(tip?.trim(), isNotEmpty, reason: law);
        expect(
          RegExp(r'[a-zA-Z]').hasMatch(tip!),
          isTrue,
          reason: '$law harus punya panduan yang dapat dibaca',
        );
      }
    });

    test('every law links to an example verse that really uses it', () {
      for (final String law in TajwidCatalog.laws) {
        final String? verseId = TajwidCatalog.exampleVerseFor(law);
        expect(verseId, isNotNull, reason: law);
        expect(RegExp(r'^\d+:\d+$').hasMatch(verseId!), isTrue, reason: law);
        expect(
          TajwidCatalog.lawsForVerse(verseId),
          contains(law),
          reason: '$law harus terderivasi dari markup $verseId',
        );
      }
    });

    test('every law exposes up to three verified example verses', () {
      for (final String law in TajwidCatalog.laws) {
        final List<String> examples = TajwidCatalog.examplesFor(law);
        expect(examples, isNotEmpty, reason: law);
        expect(examples.length, lessThanOrEqualTo(3), reason: law);
        expect(examples.toSet(), hasLength(examples.length), reason: law);
        for (final String verseId in examples) {
          expect(
            TajwidCatalog.lawsForVerse(verseId),
            contains(law),
            reason: '$verseId tidak benar-benar memuat $law',
          );
        }
      }
      expect(TajwidCatalog.examplesFor('Hukum Tidak Ada'), isEmpty);
    });

    test('unknown laws resolve to null instead of throwing', () {
      expect(TajwidCatalog.summaryFor('Hukum Tidak Ada'), isNull);
      expect(TajwidCatalog.readingTipFor('Hukum Tidak Ada'), isNull);
      expect(TajwidCatalog.exampleVerseFor('Hukum Tidak Ada'), isNull);
    });
  });
}
