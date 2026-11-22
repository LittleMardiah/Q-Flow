import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/corpus/qflow_corpus.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';

void main() {
  group('Vocabulary catalog expansion', () {
    test('contains 120 unique entries across ten real categories', () {
      final List<VocabularyItem> items = QFlowCorpus.vocabulary;
      expect(items, hasLength(120));
      expect(
        items.map((VocabularyItem item) => item.id).toSet(),
        hasLength(120),
      );
      expect(QFlowCorpus.vocabularyCategories, <String>[
        'Semua',
        'Ibadah',
        'Waktu',
        'Tempat',
        'Sifat & Emosi',
        'Aktivitas',
        'Alam',
        'Kegiatan',
        'Percakapan',
        'Keluarga',
        'Benda',
      ]);

      final Map<String, int> counts = <String, int>{};
      for (final VocabularyItem item in items) {
        counts[item.category] = (counts[item.category] ?? 0) + 1;
      }
      expect(counts, <String, int>{
        'Kegiatan': 9,
        'Percakapan': 9,
        'Keluarga': 9,
        'Benda': 9,
        'Ibadah': 14,
        'Waktu': 14,
        'Tempat': 14,
        'Sifat & Emosi': 14,
        'Aktivitas': 14,
        'Alam': 14,
      });
      expect(
        counts.keys.toSet(),
        QFlowCorpus.vocabularyCategories.toSet()..remove('Semua'),
      );
    });

    test('every entry has usable Arabic and a sentence pair', () {
      for (final VocabularyItem item in QFlowCorpus.vocabulary) {
        expect(item.word.trim(), isNotEmpty, reason: item.id);
        expect(item.arabic.trim(), isNotEmpty, reason: item.id);
        expect(
          RegExp(r'[\u0600-\u06FF]').hasMatch(item.arabic),
          isTrue,
          reason: '${item.id} harus memuat huruf Arab',
        );
        expect(item.exampleArabic.trim(), isNotEmpty, reason: item.id);
        expect(
          RegExp(r'[\u0600-\u06FF]').hasMatch(item.exampleArabic),
          isTrue,
          reason: '${item.id} contoh Arab tidak valid',
        );
        expect(item.exampleTranslation.trim(), isNotEmpty, reason: item.id);
        expect(
          item.exampleTranslation.trim().split(' ').length,
          greaterThanOrEqualTo(3),
          reason: '${item.id} contoh kalimat terlalu pendek',
        );
      }
    });

    test('search matches Indonesian, Arabic, and example sentences', () {
      final List<VocabularyItem> byWord = _filter('masjid');
      final List<VocabularyItem> byArabic = _filter('مَسْجِد');
      final List<VocabularyItem> byTranslation = _filter('bermain bola');
      final List<VocabularyItem> byExampleArabic = _filter('أَحْفَظُ');

      expect(
        byWord.map((VocabularyItem item) => item.word),
        contains('Masjid'),
      );
      expect(
        byArabic.map((VocabularyItem item) => item.word),
        contains('Masjid'),
      );
      expect(
        byTranslation.map((VocabularyItem item) => item.word),
        contains('Bermain'),
      );
      expect(
        byExampleArabic.map((VocabularyItem item) => item.word),
        contains('Menghafal'),
      );
      expect(_filter('tidak-ada-kata-ini'), isEmpty);
    });

    test('all categories remain reachable after the third batch', () {
      for (final String category in <String>[
        'Ibadah',
        'Waktu',
        'Tempat',
        'Sifat & Emosi',
        'Aktivitas',
        'Alam',
      ]) {
        final List<VocabularyItem> items = QFlowCorpus.vocabulary
            .where((VocabularyItem item) => item.category == category)
            .toList();
        expect(items, hasLength(14), reason: category);
      }
      expect(
        QFlowCorpus.vocabulary
            .where((VocabularyItem item) => item.category == 'Keluarga')
            .map((VocabularyItem item) => item.word),
        containsAll(<String>[
          'Ayah',
          'Ibu',
          'Keluarga',
          'Kakek',
          'Nenek',
          'Saudara laki-laki',
          'Saudara perempuan',
        ]),
      );
      expect(
        QFlowCorpus.vocabulary
            .where((VocabularyItem item) => item.category == 'Waktu')
            .map((VocabularyItem item) => item.word),
        containsAll(<String>['Menit', 'Jam', 'Kemarin', 'Lusa']),
      );
      expect(
        QFlowCorpus.vocabulary
            .where((VocabularyItem item) => item.category == 'Alam')
            .map((VocabularyItem item) => item.word),
        containsAll(<String>['Sungai', 'Bunga', 'Awan', 'Hutan']),
      );
    });
  });
}

List<VocabularyItem> _filter(String query) {
  return QFlowCorpus.vocabulary
      .where((VocabularyItem item) => item.matches(query))
      .toList(growable: false);
}
