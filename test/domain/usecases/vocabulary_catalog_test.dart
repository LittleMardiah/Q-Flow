import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/corpus/qflow_corpus.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';

void main() {
  group('Vocabulary catalog expansion', () {
    test('contains 200 unique entries across ten real categories', () {
      final List<VocabularyItem> items = QFlowCorpus.vocabulary;
      expect(items, hasLength(200));
      expect(
        items.map((VocabularyItem item) => item.id).toSet(),
        hasLength(200),
      );
      expect(
        items.map((VocabularyItem item) => item.word).toSet(),
        hasLength(200),
        reason: 'Tidak boleh ada kata duplikat antar batch',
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
        'Kegiatan': 17,
        'Percakapan': 17,
        'Keluarga': 17,
        'Benda': 17,
        'Ibadah': 22,
        'Waktu': 22,
        'Tempat': 22,
        'Sifat & Emosi': 22,
        'Aktivitas': 22,
        'Alam': 22,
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

    test('Arabic search ignores harakat and matches new entries', () {
      expect(
        _filter('مسجد').map((VocabularyItem item) => item.word),
        contains('Masjid'),
      );
      expect(
        _filter('صيدلية').map((VocabularyItem item) => item.word),
        contains('Apotek'),
      );
      expect(
        _filter('يخيط').map((VocabularyItem item) => item.word),
        contains('Menjahit'),
      );
      expect(
        _filter('مرآة').map((VocabularyItem item) => item.word),
        contains('Cermin'),
      );
      expect(VocabularyItem.normalizeArabic('مِرْآةٌ'), 'مرآة');
      expect(_filter('tidak-ada-kata-ini'), isEmpty);
    });

    test('all categories remain reachable after the fourth batch', () {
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
        expect(items, hasLength(22), reason: category);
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
      expect(
        QFlowCorpus.vocabulary
            .where((VocabularyItem item) => item.category == 'Keluarga')
            .map((VocabularyItem item) => item.word),
        containsAll(<String>['Paman', 'Bibi', 'Sepupu', 'Cucu']),
      );
      expect(
        QFlowCorpus.vocabulary
            .where((VocabularyItem item) => item.category == 'Benda')
            .map((VocabularyItem item) => item.word),
        containsAll(<String>['Pensil', 'Sapu', 'Ember', 'Cermin']),
      );
      expect(
        QFlowCorpus.vocabulary
            .where((VocabularyItem item) => item.category == 'Ibadah')
            .map((VocabularyItem item) => item.word),
        containsAll(<String>['Sujud', 'Tarawih', 'Witir', 'Kurban']),
      );
    });

    test('fourth batch adds roots and Indonesian/Arabic helpers', () {
      final Map<String, VocabularyItem> byId = <String, VocabularyItem>{
        for (final VocabularyItem item in QFlowCorpus.vocabulary) item.id: item,
      };
      expect(byId, hasLength(200));
      for (int number = 1; number <= 200; number++) {
        final VocabularyItem? item = byId['vocab-$number'];
        expect(item, isNotNull, reason: 'vocab-$number hilang');
        expect(item!.hasRoot, isTrue, reason: 'vocab-$number tanpa akar');
        expect(
          item.root.trim().split(' ').length,
          inInclusiveRange(3, 4),
          reason: 'akar ${item.root} harus tiga atau empat huruf',
        );
        expect(
          VocabularyItem.normalizeArabic(item.root),
          item.root.trim(),
          reason: 'akar ${item.root} harus tanpa harakat agar pencarian stabil',
        );
        expect(item.word.trim(), isNotEmpty);
        expect(item.exampleArabic.trim(), isNotEmpty);
      }
      // Akar yang sama harus dapat ditemukan dari entri batch mana pun, bukan
      // hanya dari entri yang kebetulan menyimpan akar itu.
      final List<String> sharedRootWords = _filter('ك ت ب')
          .map((VocabularyItem item) => item.word)
          .toList(growable: false);
      expect(
        sharedRootWords,
        containsAll(<String>['Menulis', 'Buku', 'Meja', 'Perpustakaan']),
      );
      expect(
        _filter('ع ل م').map((VocabularyItem item) => item.word),
        contains('Belajar'),
      );
      expect(
        byId['vocab-193']!.word,
        'Keponakan laki-laki',
        reason: 'relasi keluarga baru harus akurat',
      );
      expect(byId['vocab-200']!.root, 'ل ع ق');

      final List<VocabularyItem> byRoot = _filter('ح د ق');
      expect(
        byRoot.map((VocabularyItem item) => item.word),
        contains('Kebun binatang'),
      );
    });
  });
}

List<VocabularyItem> _filter(String query) {
  return QFlowCorpus.vocabulary
      .where((VocabularyItem item) => item.matches(query))
      .toList(growable: false);
}
