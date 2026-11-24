import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/corpus/qflow_corpus.dart';
import 'package:q_flow/data/corpus/tajwid_catalog.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';

QuranVerse sample(String id) {
  return QFlowCorpus.verses.firstWhere((QuranVerse verse) => verse.id == id);
}

void main() {
  group('TajwidCatalog.lawCountsForMarkup', () {
    test('counts every segment of a single-law verse', () {
      final QuranVerse verse = sample('fatihah-1');
      final List<TajwidLawCount> counts = TajwidCatalog.lawCountsForMarkup(
        markup: verse.tajwidMarkup,
        arabic: verse.arabic,
        primaryLaw: 'Mad Thabi’i',
      );
      expect(counts, hasLength(1));
      expect(counts.single.law, 'Mad Thabi’i');
      expect(counts.single.segments, 2);
      expect(counts.single.label, 'Mad Thabi’i · 2 segmen');
    });

    test('lists all detected multi-law segments with primary law first', () {
      final QuranVerse verse = sample('baqarah-3');
      final List<TajwidLawCount> counts = TajwidCatalog.lawCountsForMarkup(
        markup: verse.tajwidMarkup,
        arabic: verse.arabic,
        primaryLaw: 'Ikhfa',
      );
      expect(counts.map((TajwidLawCount count) => count.law), <String>[
        'Ikhfa',
        'Ghunnah',
        'Qalqalah',
      ]);
      expect(counts.map((TajwidLawCount count) => count.segments), <int>[
        1,
        1,
        1,
      ]);
    });

    test('attributes generic mad tags to Mad Lazim on its lesson verse', () {
      final QuranVerse verse = sample('fatihah-7');
      final List<TajwidLawCount> counts = TajwidCatalog.lawCountsForMarkup(
        markup: verse.tajwidMarkup,
        arabic: verse.arabic,
        primaryLaw: 'Mad Lazim',
      );
      expect(counts, hasLength(1));
      expect(counts.single.law, 'Mad Lazim');
      expect(counts.single.segments, 1);
    });

    test('rejects markup that no longer reconstructs the Arabic text', () {
      final QuranVerse verse = sample('fatihah-1');
      final List<TajwidLawCount> counts = TajwidCatalog.lawCountsForMarkup(
        markup: 'بِسْمِ اللَّهِ [mad]الرَّحْمَٰنِ[/mad]',
        arabic: verse.arabic,
      );
      expect(counts, isEmpty);
    });
  });
}
