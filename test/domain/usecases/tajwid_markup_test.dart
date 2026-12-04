import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/corpus/qflow_corpus.dart';
import 'package:q_flow/data/corpus/tajwid_catalog.dart';
import 'package:q_flow/data/corpus/tajwid_generated_batch.dart';
import 'package:q_flow/data/corpus/tajwid_generated_batch_3.dart';
import 'package:q_flow/data/corpus/tajwid_generated_batch_4.dart';
import 'package:q_flow/data/corpus/tajwid_generated_batch_5.dart';
import 'package:q_flow/data/corpus/tajwid_generated_batch_6.dart';
import 'package:q_flow/data/corpus/tajwid_generated_batch_9.dart';
import 'package:q_flow/data/corpus/tajwid_generated_batch_10.dart';
import 'package:q_flow/data/corpus/tajwid_rule_engine.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';

void main() {
  test('sample markups reconstruct their exact Arabic text', () {
    for (final QuranVerse verse in QFlowCorpus.verses) {
      if (verse.tajwidMarkup.isEmpty) {
        expect(verse.tajwidSegments, hasLength(1));
        continue;
      }
      expect(
        QuranVerse.isValidTajwidMarkup(verse.tajwidMarkup, verse.arabic),
        isTrue,
        reason: 'Markup ${verse.id} harus merekonstruksi teks persis.',
      );
      expect(verse.plainArabic, verse.arabic);
      expect(
        verse.tajwidSegments.any(
          (TajwidSegment segment) => segment.rule != TajwidRule.none,
        ),
        isTrue,
      );
    }
  });

  test('invalid or shifted markup falls back to clean Arabic', () {
    const QuranVerse verse = QuranVerse(
      id: 'test:1',
      juz: 1,
      surah: 'Test',
      ayah: 1,
      arabic: 'بِسْمِ',
      translation: 'Test',
      tajwidMarkup: '[mad]بِس[/mad]',
    );

    expect(verse.plainArabic, 'بِسْمِ');
    expect(verse.tajwidSegments, hasLength(1));
    expect(verse.tajwidSegments.single.rule, TajwidRule.none);
    expect(verse.tajwidSegments.single.text, 'بِسْمِ');
  });

  test('unknown or incomplete tags are rejected', () {
    expect(
      QuranVerse.isValidTajwidMarkup('[nope]بِسْمِ[/nope]', 'بِسْمِ'),
      isFalse,
    );
    expect(QuranVerse.isValidTajwidMarkup('[mad]بِسْمِ', 'بِسْمِ'), isFalse);
    expect(
      QuranVerse.isValidTajwidMarkup('[mad]بِسْمِ[/mad]', 'بِسْمِ'),
      isTrue,
    );
  });

  test('catalog is curated, unique, and covers every supported law', () {
    expect(TajwidCatalog.items.length, 6220);
    expect(
      TajwidCatalog.items.map((TajwidItem item) => item.verseId).toSet(),
      hasLength(6220),
    );
    expect(
      TajwidCatalog.items
          .map((TajwidItem item) => int.parse(item.verseId.split(':').first))
          .toSet(),
      hasLength(114),
    );
    expect(TajwidCatalog.laws.toSet(), <String>{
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
    });
  });

  test('multi-law verses expose every annotated law', () {
    expect(TajwidCatalog.lawsForVerse('2:3'), <String>[
      'Ikhfa',
      'Ghunnah',
      'Qalqalah',
    ]);
    expect(TajwidCatalog.lawsForVerse('2:6'), <String>['Ikhfa', 'Ghunnah']);
    expect(TajwidCatalog.lawsForVerse('103:2'), <String>['Ghunnah', 'Ikhfa']);
    expect(TajwidCatalog.lawsForVerse('104:1'), <String>['Idgham Bilaghunnah']);
    expect(TajwidCatalog.lawsForVerse('106:4'), <String>['Ikhfa', 'Ghunnah']);
    expect(TajwidCatalog.lawsForVerse('1:7'), <String>['Mad Lazim']);
    expect(TajwidCatalog.lawsForVerse('999:1'), isEmpty);
    expect(TajwidCatalog.summaryFor('Ghunnah'), isNotNull);
  });

  test('Juz 30 continuation batch is complete and multi-law', () {
    const Set<String> batchIds = <String>{
      '101:1',
      '101:2',
      '101:3',
      '101:4',
      '101:5',
      '101:6',
      '101:8',
      '101:9',
      '101:10',
      '101:11',
      '102:1',
      '102:2',
      '102:3',
      '102:4',
      '102:5',
      '102:6',
      '102:7',
      '104:2',
      '104:3',
      '104:4',
      '104:5',
      '104:6',
      '104:7',
      '104:8',
      '104:9',
      '109:2',
      '109:3',
      '109:4',
      '109:5',
      '110:2',
      '110:3',
      '111:2',
      '111:3',
      '111:4',
      '111:5',
      '112:2',
    };
    final Set<String> present = TajwidCatalog.items
        .map((TajwidItem item) => item.verseId)
        .where(batchIds.contains)
        .toSet();

    expect(present, batchIds);
    expect(TajwidCatalog.lawsForVerse('101:6'), <String>[
      'Ghunnah',
      'Ikhfa',
      'Mad Thabi’i',
    ]);
    expect(TajwidCatalog.lawsForVerse('104:4'), <String>[
      'Ghunnah',
      'Mad Thabi’i',
    ]);
    expect(TajwidCatalog.lawsForVerse('111:5'), <String>[
      'Ghunnah',
      'Mad Thabi’i',
    ]);
    expect(TajwidCatalog.lawsForVerse('112:2'), <String>['Qalqalah']);
  });

  test('Az-Zalzalah and Al-\'Adiyat batch is complete and multi-law', () {
    const Set<String> batchIds = <String>{
      '99:1',
      '99:2',
      '99:3',
      '99:4',
      '99:5',
      '99:6',
      '99:7',
      '99:8',
      '100:1',
      '100:2',
      '100:3',
      '100:4',
      '100:6',
      '100:7',
      '100:8',
      '100:9',
      '100:10',
      '100:11',
      '103:1',
    };
    final Set<String> present = TajwidCatalog.items
        .map((TajwidItem item) => item.verseId)
        .where(batchIds.contains)
        .toSet();

    expect(present, batchIds);
    expect(TajwidCatalog.lawsForVerse('99:6'), <String>[
      'Ghunnah',
      'Idgham Bilaghunnah',
      'Mad Thabi’i',
    ]);
    expect(TajwidCatalog.lawsForVerse('99:3'), <String>[
      'Ikhfa',
      'Mad Thabi’i',
    ]);
    expect(TajwidCatalog.lawsForVerse('100:1'), <String>[
      'Qalqalah',
      'Mad Thabi’i',
    ]);
    expect(TajwidCatalog.lawsForVerse('100:11'), <String>[
      'Ghunnah',
      'Idgham Bilaghunnah',
    ]);
    expect(TajwidCatalog.lawsForVerse('103:1'), <String>['Qalqalah']);

    // 100:5 kini aman dianotasi generator (qalqalah sad bersukun);
    // 108:2 mendapat izhar halqi pada batch audit.
    final Set<String> annotated = TajwidCatalog.items
        .map((TajwidItem item) => item.verseId)
        .toSet();
    expect(annotated, contains('100:5'));
    expect(TajwidCatalog.lawsForVerse('100:5'), <String>['Qalqalah']);
    expect(
      TajwidCatalog.markupFor('100:5', 'فَوَسَطۡنَ بِهِۦ جَمۡعًا'),
      isNotEmpty,
    );
    expect(annotated, contains('108:2'));
  });

  test('Asy-Syarh, At-Tin, and Al-Qadr batch is complete and multi-law', () {
    const Set<String> batchIds = <String>{
      '94:1',
      '94:2',
      '94:3',
      '94:4',
      '94:5',
      '94:6',
      '94:7',
      '94:8',
      '95:1',
      '95:2',
      '95:3',
      '95:4',
      '95:5',
      '95:6',
      '95:7',
      '95:8',
      '97:1',
      '97:2',
      '97:3',
      '97:4',
      '97:5',
    };
    final Set<String> present = TajwidCatalog.items
        .map((TajwidItem item) => item.verseId)
        .where(batchIds.contains)
        .toSet();

    expect(present, batchIds);
    expect(TajwidCatalog.lawsForVerse('94:7'), <String>[
      'Ikhfa',
      'Mad Thabi’i',
      'Qalqalah',
    ]);
    expect(TajwidCatalog.lawsForVerse('95:4'), <String>[
      'Qalqalah',
      'Mad Thabi’i',
      'Ikhfa',
    ]);
    expect(TajwidCatalog.lawsForVerse('95:5'), <String>[
      'Ghunnah',
      'Qalqalah',
      'Mad Thabi’i',
    ]);
    expect(TajwidCatalog.lawsForVerse('97:1'), <String>[
      'Ikhfa',
      'Ghunnah',
      'Mad Thabi’i',
    ]);
    expect(TajwidCatalog.lawsForVerse('97:4'), <String>[
      'Ghunnah',
      'Mad Thabi’i',
      'Ikhfa',
    ]);

    // 108:1 dan 108:3 sudah ada dari batch sebelumnya; 108:2 masuk batch
    // audit dengan izhar halqi (nun sukun bertemu ha).
    expect(TajwidCatalog.lawsForVerse('108:1'), contains('Ghunnah'));
    expect(TajwidCatalog.lawsForVerse('108:2'), <String>['Izhar Halqi']);
    expect(
      TajwidCatalog.markupFor('108:2', 'فَصَلِّ لِرَبِّكَ وَٱنۡحَرۡ'),
      contains('[izhar_halqi]'),
    );
  });

  test('generated batch of 1,000 verses is unique, ordered, and safe', () {
    expect(tajwidGeneratedBatchMarkups, hasLength(1000));
    expect(tajwidGeneratedBatchPrimaryLaw, hasLength(1000));
    expect(
      tajwidGeneratedBatchMarkups.keys.toSet(),
      hasLength(1000),
      reason: 'ID surah:ayah tidak boleh duplikat.',
    );
    expect(
      tajwidGeneratedBatchPrimaryLaw.keys.toSet(),
      tajwidGeneratedBatchMarkups.keys.toSet(),
    );
    expect(tajwidGeneratedBatchMarkups.keys.first, '82:4');
    expect(TajwidCatalog.annotatedVerseIds, hasLength(6220));
    expect(TajwidCatalog.items, hasLength(6220));

    // Sampel: mad lintas kata sebelum alif wasl tidak dipaksakan.
    expect(
      tajwidGeneratedBatchMarkups['82:4'],
      'وَإِذَا ٱلۡقُبُ[mad]و[/mad]رُ بُعۡثِرَتۡ',
    );
    expect(tajwidGeneratedBatchMarkups['83:15'], contains('[idgham]'));
    expect(TajwidCatalog.lawsForVerse('83:32'), contains('Mad Lazim'));
    expect(TajwidCatalog.lawsForVerse('82:5'), contains('Ghunnah'));
    expect(tajwidGeneratedBatchPrimaryLaw.values.toSet(), <String>{
      'Mad Thabi’i',
      'Mad Lazim',
      'Ikhfa',
      'Ghunnah',
      'Idgham Bilaghunnah',
      'Qalqalah',
    });
  });

  test('second generated batch adds Idgham Bighunnah and Iqlab', () {
    expect(tajwidGeneratedBatch3Markups, hasLength(1000));
    expect(tajwidGeneratedBatch3PrimaryLaw, hasLength(1000));
    expect(
      tajwidGeneratedBatch3Markups.keys.toSet(),
      hasLength(1000),
      reason: 'ID surah:ayah tidak boleh duplikat.',
    );
    expect(
      tajwidGeneratedBatch3PrimaryLaw.keys.toSet(),
      tajwidGeneratedBatch3Markups.keys.toSet(),
    );
    expect(tajwidGeneratedBatch3Markups.keys.first, '5:85');
    expect(tajwidGeneratedBatch3Markups.keys.last, '14:3');
    expect(
      tajwidGeneratedBatch3Markups['5:89'],
      contains('[idgham_bighunnah]'),
    );
    expect(tajwidGeneratedBatch3Markups['5:103'], contains('[iqlab]'));
    expect(TajwidCatalog.lawsForVerse('5:89'), contains('Idgham Bighunnah'));
    expect(TajwidCatalog.lawsForVerse('5:103'), contains('Iqlab'));
    expect(
      tajwidGeneratedBatch3PrimaryLaw.values.toSet(),
      containsAll(<String>['Idgham Bighunnah', 'Iqlab']),
    );
    // Penjaga lintas kata tetap aktif pada batch baru.
    expect(
      tajwidGeneratedBatch3Markups['5:85'],
      isNot(contains('إِذَ[mad]اۚ')),
    );
  });

  test('third generated batch adds Mad Badal and Mad Munfasil', () {
    expect(tajwidGeneratedBatch4Markups, hasLength(1000));
    expect(tajwidGeneratedBatch4PrimaryLaw, hasLength(1000));
    expect(
      tajwidGeneratedBatch4Markups.keys.toSet(),
      hasLength(1000),
      reason: 'ID surah:ayah tidak boleh duplikat.',
    );
    expect(
      tajwidGeneratedBatch4PrimaryLaw.keys.toSet(),
      tajwidGeneratedBatch4Markups.keys.toSet(),
    );
    expect(tajwidGeneratedBatch4Markups.keys.first, '14:4');
    expect(tajwidGeneratedBatch4Markups.keys.last, '23:85');
    expect(tajwidGeneratedBatch4Markups['23:10'], contains('[mad_badal]'));
    expect(tajwidGeneratedBatch4Markups['20:26'], contains('[mad_munfasil]'));
    expect(TajwidCatalog.lawsForVerse('23:10'), <String>[
      'Mad Badal',
      'Mad Thabi’i',
    ]);
    expect(TajwidCatalog.lawsForVerse('20:26'), <String>['Mad Munfasil']);
    expect(
      tajwidGeneratedBatch4PrimaryLaw.values.toSet(),
      containsAll(<String>['Mad Badal', 'Mad Munfasil']),
    );
  });

  test('fourth generated batch continues the ordered corpus coverage', () {
    expect(tajwidGeneratedBatch5Markups, hasLength(1000));
    expect(tajwidGeneratedBatch5PrimaryLaw, hasLength(1000));
    expect(
      tajwidGeneratedBatch5Markups.keys.toSet(),
      hasLength(1000),
      reason: 'ID surah:ayah tidak boleh duplikat.',
    );
    expect(
      tajwidGeneratedBatch5PrimaryLaw.keys.toSet(),
      tajwidGeneratedBatch5Markups.keys.toSet(),
    );
    expect(tajwidGeneratedBatch5Markups.keys.first, '23:86');
    expect(tajwidGeneratedBatch5Markups.keys.last, '36:53');
    expect(tajwidGeneratedBatch5Markups['36:2'], contains('[mad_badal]'));
    expect(tajwidGeneratedBatch5Markups['25:56'], contains('[mad_munfasil]'));
    expect(tajwidGeneratedBatch5Markups['28:66'], contains('[iqlab]'));
    expect(
      tajwidGeneratedBatch5Markups['23:98'],
      contains('[idgham_bighunnah]'),
    );
    expect(TajwidCatalog.lawsForVerse('28:66'), contains('Iqlab'));
    expect(TajwidCatalog.lawsForVerse('25:56'), contains('Mad Munfasil'));
    expect(
      tajwidGeneratedBatch5PrimaryLaw.values.toSet(),
      containsAll(<String>[
        'Mad Badal',
        'Mad Munfasil',
        'Iqlab',
        'Idgham Bighunnah',
      ]),
    );
  });

  test(
    'final generated batch completes automated high-confidence coverage',
    () {
      expect(tajwidGeneratedBatch6Markups, hasLength(1892));
      expect(tajwidGeneratedBatch6PrimaryLaw, hasLength(1892));
      expect(
        tajwidGeneratedBatch6Markups.keys.toSet(),
        hasLength(1892),
        reason: 'ID surah:ayah tidak boleh duplikat.',
      );
      expect(
        tajwidGeneratedBatch6PrimaryLaw.keys.toSet(),
        tajwidGeneratedBatch6Markups.keys.toSet(),
      );
      expect(
        tajwidGeneratedBatch6Markups.keys.toSet().intersection(
          tajwidGeneratedBatch5Markups.keys.toSet(),
        ),
        isEmpty,
        reason: 'Batch terakhir tidak boleh menimpa batch sebelumnya.',
      );
      expect(tajwidGeneratedBatch6Markups.keys.first, '36:54');
      expect(tajwidGeneratedBatch6Markups.keys.last, '87:10');
      expect(tajwidGeneratedBatch6Markups['38:1'], contains('[mad_badal]'));
      expect(tajwidGeneratedBatch6Markups['87:4'], contains('[mad_munfasil]'));
      expect(tajwidGeneratedBatch6Markups['86:7'], contains('[iqlab]'));
      expect(
        tajwidGeneratedBatch6Markups['87:10'],
        contains('[idgham_bighunnah]'),
      );
      expect(tajwidGeneratedBatch6Markups['75:27'], contains('[idgham]'));
      expect(tajwidGeneratedBatch6Markups['74:21'], contains('[ghunnah]'));
      expect(tajwidGeneratedBatch6Markups['74:2'], contains('[ikhfa]'));
      expect(tajwidGeneratedBatch6Markups['74:5'], contains('[qalqalah]'));
      expect(tajwidGeneratedBatch6Markups['40:1'], contains('[mad]'));
      expect(TajwidCatalog.lawsForVerse('38:1'), contains('Mad Badal'));
      expect(TajwidCatalog.lawsForVerse('87:4'), contains('Mad Munfasil'));
      expect(TajwidCatalog.lawsForVerse('86:7'), contains('Iqlab'));
      expect(TajwidCatalog.lawsForVerse('40:1'), contains('Mad Lazim'));
      expect(
        TajwidCatalog.lawsForVerse('36:54'),
        containsAll(<String>['Ikhfa', 'Qalqalah', 'Mad Thabi’i']),
      );
      expect(tajwidGeneratedBatch6PrimaryLaw.values.toSet(), <String>{
        'Mad Thabi’i',
        'Mad Lazim',
        'Mad Badal',
        'Mad Munfasil',
        'Ikhfa',
        'Ghunnah',
        'Idgham Bilaghunnah',
        'Idgham Bighunnah',
        'Iqlab',
        'Qalqalah',
      });
    },
  );

  test('manual audit batch lifts 20 previously clean verses safely', () {
    expect(tajwidGeneratedBatch9Markups, hasLength(20));
    expect(tajwidGeneratedBatch9PrimaryLaw, hasLength(20));
    expect(
      tajwidGeneratedBatch9Markups.keys.toSet(),
      hasLength(20),
      reason: 'ID surah:ayah tidak boleh duplikat.',
    );
    expect(
      tajwidGeneratedBatch9PrimaryLaw.keys.toSet(),
      tajwidGeneratedBatch9Markups.keys.toSet(),
    );
    expect(tajwidGeneratedBatch9Markups['77:13'], contains('[qalqalah]'));
    expect(tajwidGeneratedBatch9Markups['53:57'], contains('[mad_badal]'));
    expect(tajwidGeneratedBatch9Markups['92:6'], contains('[mad]'));
    expect(TajwidCatalog.lawsForVerse('77:13'), <String>['Qalqalah']);
    expect(TajwidCatalog.lawsForVerse('53:57'), <String>['Mad Badal']);
    expect(TajwidCatalog.lawsForVerse('92:6'), <String>['Mad Thabi’i']);
    expect(TajwidCatalog.annotatedVerseIds, hasLength(6220));
    expect(TajwidCatalog.items, hasLength(6220));
  });

  test('final audit adds qalqalah kubra on 84:18 and mad munfasil on 74:1', () {
    expect(tajwidGeneratedBatch10Markups, hasLength(2));
    expect(tajwidGeneratedBatch10PrimaryLaw, <String, String>{
      '74:1': 'Mad Munfasil',
      '84:18': 'Qalqalah',
    });
    const String arabic = 'وَٱلۡقَمَرِ إِذَا ٱتَّسَقَ';
    final String markup = tajwidGeneratedBatch10Markups['84:18']!;
    expect(markup, 'وَٱلۡقَمَرِ إِذَا ٱتَّسَ[qalqalah]قَ[/qalqalah]');
    expect(QuranVerse.isValidTajwidMarkup(markup, arabic), isTrue);
    expect(TajwidRuleEngine.stripTags(markup), arabic);
    expect(TajwidCatalog.lawsForVerse('84:18'), <String>['Qalqalah']);
    expect(TajwidCatalog.items, hasLength(6220));
    expect(TajwidCatalog.annotatedVerseIds, hasLength(6220));
  });

  test('every catalog markup reconstructs the active full-corpus verse', () {
    final Object? decoded = jsonDecode(
      File('assets/quran/quran_id.json').readAsStringSync(),
    );
    expect(decoded, isA<Map<String, dynamic>>());
    final Map<String, String> arabicByVerse = <String, String>{};
    for (final Object? rawSurah
        in (decoded! as Map<String, dynamic>)['surahs'] as List<dynamic>) {
      final Map<String, dynamic> surah = rawSurah as Map<String, dynamic>;
      for (final Object? rawAyah in surah['ayahs'] as List<dynamic>) {
        final Map<String, dynamic> ayah = rawAyah as Map<String, dynamic>;
        arabicByVerse['${surah['number']}:${ayah['number']}'] =
            ayah['arabic'] as String;
      }
    }

    expect(TajwidCatalog.items, hasLength(6220));
    for (final TajwidItem item in TajwidCatalog.items) {
      final String? arabic = arabicByVerse[item.verseId];
      expect(arabic, isNotNull, reason: '${item.verseId} harus ada di korpus.');
      final String markup = TajwidCatalog.markupFor(item.verseId, arabic!);
      expect(
        markup,
        isNotEmpty,
        reason: 'Markup ${item.verseId} harus cocok dengan teks aktif.',
      );
      expect(
        QuranVerse.isValidTajwidMarkup(markup, arabic),
        isTrue,
        reason: 'Markup ${item.verseId} tidak boleh mengubah teks.',
      );
    }
  });
}
