import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/corpus/qflow_corpus.dart';
import 'package:q_flow/data/corpus/tajwid_catalog.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';

void main() {
  group('verifiedLawsForVerse', () {
    test('returns catalog laws only when markup reconstructs the verse', () {
      final QuranVerse verse = QFlowCorpus.verses.firstWhere(
        (QuranVerse item) => item.id == 'baqarah-1',
      );

      final List<String> laws = TajwidCatalog.verifiedLawsForVerse(
        '2:1',
        verse.arabic,
      );

      expect(laws, <String>['Mad Lazim']);
      final String markup = TajwidCatalog.markupFor('2:1', verse.arabic);
      expect(markup, isNotEmpty);
      expect(QuranVerse.isValidTajwidMarkup(markup, verse.arabic), isTrue);
      expect(
        verse.tajwidSegments
            .map((TajwidSegment segment) => segment.text)
            .join(),
        verse.arabic,
      );
    });

    test('rejects stale markup and verses without catalog annotation', () {
      expect(TajwidCatalog.verifiedLawsForVerse('2:1', 'تَكْسِيرٌ'), isEmpty);
      expect(
        TajwidCatalog.verifiedLawsForVerse('999:999', 'بِسْمِ اللَّهِ'),
        isEmpty,
      );
    });
  });
}
