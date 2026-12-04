import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/corpus/tajwid_catalog.dart';
import 'package:q_flow/data/corpus/tajwid_generated_batch_7.dart';
import 'package:q_flow/data/corpus/tajwid_generated_batch_8.dart';
import 'package:q_flow/data/corpus/tajwid_rule_engine.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';

void main() {
  group('Izhar Halqi', () {
    test('detects nun sukun before all six throat letters', () {
      const List<String> samples = <String>[
        'مِنۡ أَ',
        'مِنۡ هُ',
        'مِنۡ عَ',
        'مِنۡ حَ',
        'مِنۡ غَ',
        'مِنۡ خَ',
      ];
      for (final String arabic in samples) {
        final TajwidGeneratedVerse result = TajwidRuleEngine.generate(arabic);
        expect(result.laws, contains('Izhar Halqi'), reason: arabic);
        expect(result.markup, contains('[izhar_halqi]'), reason: arabic);
        expect(
          TajwidRuleEngine.stripTags(result.markup),
          arabic,
          reason: arabic,
        );
      }
    });

    test('detects tanwin before throat letters without claiming ikhfa', () {
      for (final String arabic in <String>['شَيۡءٍ خَ', 'عَذَابٌ إِلَىٰ']) {
        final TajwidGeneratedVerse result = TajwidRuleEngine.generate(arabic);
        expect(result.laws, contains('Izhar Halqi'), reason: arabic);
        expect(result.laws, isNot(contains('Ikhfa')), reason: arabic);
      }
    });

    test('does not use izhar for ikhfa, idgham, or iqlab targets', () {
      for (final String arabic in <String>['مِن تَ', 'مِن لَ', 'مِن بَ']) {
        final TajwidGeneratedVerse result = TajwidRuleEngine.generate(arabic);
        expect(result.laws, isNot(contains('Izhar Halqi')), reason: arabic);
      }
    });
  });

  group('Ikhfa Syafawi', () {
    test('detects bare and marked mim sakinah before ba', () {
      for (final String arabic in <String>[
        'عَلَيۡهِم بِ',
        'لَهُم بِ',
        'عَلَيۡهِم بَ',
      ]) {
        final TajwidGeneratedVerse result = TajwidRuleEngine.generate(arabic);
        expect(result.laws, contains('Ikhfa Syafawi'), reason: arabic);
        expect(result.markup, contains('[ikhfa_syafawi]'), reason: arabic);
        expect(
          TajwidRuleEngine.stripTags(result.markup),
          arabic,
          reason: arabic,
        );
      }
    });

    test('does not mix syafawi with iqlab or nun rules', () {
      final TajwidGeneratedVerse iqlab = TajwidRuleEngine.generate('مِن بَ');
      final TajwidGeneratedVerse other = TajwidRuleEngine.generate('لَهُم تَ');
      expect(iqlab.laws, contains('Iqlab'));
      expect(iqlab.laws, isNot(contains('Ikhfa Syafawi')));
      expect(other.laws, isNot(contains('Ikhfa Syafawi')));
    });
  });

  group('Fatha + superscript alef', () {
    test('validates exactly twelve previously-clean corpus verses', () {
      final Map<String, dynamic> corpus = jsonDecode(
        File('assets/quran/quran_id.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      final Map<String, String> arabicById = <String, String>{};
      for (final Object? rawSurah in corpus['surahs'] as List<dynamic>) {
        final Map<String, dynamic> surah = rawSurah as Map<String, dynamic>;
        for (final Object? rawAyah in surah['ayahs'] as List<dynamic>) {
          final Map<String, dynamic> ayah = rawAyah as Map<String, dynamic>;
          arabicById['${surah['number']}:${ayah['number']}'] =
              ayah['arabic'] as String;
        }
      }

      const Set<String> expected = <String>{
        '20:5',
        '51:3',
        '51:4',
        '55:1',
        '55:60',
        '77:2',
        '77:4',
        '77:5',
        '77:26',
        '78:29',
        '78:32',
        '79:5',
      };
      for (final String id in expected) {
        final String arabic = arabicById[id]!;
        final TajwidGeneratedVerse result = TajwidRuleEngine.generate(arabic);
        expect(result.laws, contains('Mad Thabi’i'), reason: id);
        expect(result.markup, contains('[mad]'), reason: id);
        expect(TajwidRuleEngine.stripTags(result.markup), arabic, reason: id);
        expect(arabic.contains('\u0670'), isTrue, reason: id);
      }
    });

    test('still skips word-final alef before alif wasl', () {
      final TajwidGeneratedVerse result = TajwidRuleEngine.generate(
        'هَٰذَا ٱلَّذِي',
      );
      expect(result.markup, '[mad]هَٰ[/mad]ذَا ٱلَّذِي');
      expect(result.markup, isNot(contains('ذَ[mad]ا[/mad] ٱل')));
    });
  });

  test('batch 7 adds 18 validated verses and both new laws', () {
    expect(tajwidGeneratedBatch7Markups, hasLength(18));
    expect(tajwidGeneratedBatch7PrimaryLaw, hasLength(18));
    expect(
      tajwidGeneratedBatch7Markups.keys.toSet(),
      tajwidGeneratedBatch7PrimaryLaw.keys.toSet(),
    );
    expect(TajwidCatalog.items, hasLength(6220));
    expect(TajwidCatalog.annotatedVerseIds, hasLength(6220));
    expect(TajwidCatalog.lawsForVerse('108:2'), <String>['Izhar Halqi']);
    expect(TajwidCatalog.lawsForVerse('88:22'), <String>['Ikhfa Syafawi']);
    expect(TajwidCatalog.lawsForVerse('78:29'), <String>[
      'Izhar Halqi',
      'Mad Thabi’i',
    ]);
    expect(TajwidCatalog.summaryFor('Izhar Halqi'), isNotNull);
    expect(TajwidCatalog.summaryFor('Ikhfa Syafawi'), isNotNull);
    expect(
      QuranVerse.isValidTajwidMarkup(
        tajwidGeneratedBatch7Markups['88:22']!,
        'لَّسۡتَ عَلَيۡهِم بِمُصَيۡطِرٍ',
      ),
      isTrue,
    );
  });

  group('Tanwin + alif orthographic bridge', () {
    test('uses the next word as target after tanwin and silent alif', () {
      for (final MapEntry<String, String> entry in <String, String>{
        'عُذۡرًا أَوۡ': 'Izhar Halqi',
        'عِنَبٗا وَ': 'Idgham Bighunnah',
        'صَفّٗا صَ': 'Ikhfa',
        'عَآئِلٗا فَ': 'Ikhfa',
      }.entries) {
        final TajwidGeneratedVerse result = TajwidRuleEngine.generate(
          entry.key,
        );
        expect(result.laws, contains(entry.value), reason: entry.key);
        expect(
          TajwidRuleEngine.stripTags(result.markup),
          entry.key,
          reason: entry.key,
        );
      }
    });

    test('does not bridge when the alif is followed inside the same word', () {
      final TajwidGeneratedVerse result = TajwidRuleEngine.generate('عَذَابًا');
      expect(result.markup, isNot(contains('[izhar_halqi]')));
      expect(result.markup, isNot(contains('[ikhfa]')));
    });
  });

  test('batch 8 adds four bridge verses without duplicate ids', () {
    expect(tajwidGeneratedBatch8Markups, hasLength(4));
    expect(tajwidGeneratedBatch8PrimaryLaw, hasLength(4));
    expect(
      tajwidGeneratedBatch8Markups.keys.toSet(),
      tajwidGeneratedBatch8PrimaryLaw.keys.toSet(),
    );
    expect(TajwidCatalog.items, hasLength(6220));
    expect(TajwidCatalog.annotatedVerseIds, hasLength(6220));
    expect(TajwidCatalog.lawsForVerse('77:6'), <String>['Izhar Halqi']);
    expect(TajwidCatalog.lawsForVerse('80:28'), <String>['Idgham Bighunnah']);
    expect(TajwidCatalog.lawsForVerse('89:22'), <String>['Ikhfa']);
    expect(TajwidCatalog.lawsForVerse('93:8'), <String>['Ikhfa']);
  });
}
