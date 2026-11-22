import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/corpus/tajwid_catalog.dart';
import 'package:q_flow/data/corpus/tajwid_rule_engine.dart';

void main() {
  group('TajwidRuleEngine rules', () {
    test('detects ghunnah on noon and meem with shadda', () {
      final TajwidGeneratedVerse noon = TajwidRuleEngine.generate('إِنَّ');
      final TajwidGeneratedVerse meem = TajwidRuleEngine.generate('ثُمَّ');

      expect(noon.laws, contains('Ghunnah'));
      expect(noon.markup, 'إِ[ghunnah]نَّ[/ghunnah]');
      expect(meem.laws, contains('Ghunnah'));
      expect(meem.markup, 'ثُ[ghunnah]مَّ[/ghunnah]');
    });

    test('detects ikhfa for bare and marked noon sakinah plus tanwin', () {
      for (final String arabic in <String>[
        'مِن طَعَامٍ',
        'مِن ضَرِيعٖ',
        'أَنزَلۡنَٰهُ',
        'مَن شَآءَ',
      ]) {
        final TajwidGeneratedVerse result = TajwidRuleEngine.generate(arabic);
        expect(result.laws, contains('Ikhfa'), reason: arabic);
        expect(
          TajwidRuleEngine.stripTags(result.markup),
          arabic,
          reason: arabic,
        );
      }
    });

    test('detects idgham bilaghunnah for noon and tanwin before lam/ra', () {
      for (final String arabic in <String>[
        'مِن رَّبِّهِمۡ',
        'أَن لَّن',
        'شَيۡطَٰنٖ رَّجِيمٖ',
      ]) {
        final TajwidGeneratedVerse result = TajwidRuleEngine.generate(arabic);
        expect(result.laws, contains('Idgham Bilaghunnah'), reason: arabic);
        expect(
          TajwidRuleEngine.stripTags(result.markup),
          arabic,
          reason: arabic,
        );
      }
    });

    test('detects idgham bighunnah only across word boundaries', () {
      for (final String arabic in <String>[
        'مَن يَعۡمَلۡ',
        'مِن وَلِيّٖ',
        'مِن نِّعۡمَةٖ',
        'مِن مَّآءٖ',
      ]) {
        final TajwidGeneratedVerse result = TajwidRuleEngine.generate(arabic);
        expect(result.laws, contains('Idgham Bighunnah'), reason: arabic);
        expect(result.markup, contains('[idgham_bighunnah]'), reason: arabic);
        expect(
          TajwidRuleEngine.stripTags(result.markup),
          arabic,
          reason: arabic,
        );
      }
      // Satu kata: izhar mutlak, bukan idgham bighunnah.
      expect(
        TajwidRuleEngine.generate('دُنۡيَا').laws,
        isNot(contains('Idgham Bighunnah')),
      );
    });

    test('detects iqlab for noon sakinah and tanwin before ba', () {
      for (final String arabic in <String>[
        'مِن بَعۡدِ',
        'أَنبِئۡهُم',
        'عَلِيمٌ بِذَاتِ',
      ]) {
        final TajwidGeneratedVerse result = TajwidRuleEngine.generate(arabic);
        expect(result.laws, contains('Iqlab'), reason: arabic);
        expect(result.markup, contains('[iqlab]'), reason: arabic);
        expect(
          TajwidRuleEngine.stripTags(result.markup),
          arabic,
          reason: arabic,
        );
      }
    });

    test('detects qalqalah sughra and mad thabi i', () {
      final TajwidGeneratedVerse qalqalah = TajwidRuleEngine.generate('قَدۡ');
      final TajwidGeneratedVerse mad = TajwidRuleEngine.generate('قَالَ');

      expect(qalqalah.laws, <String>['Qalqalah']);
      expect(qalqalah.markup, 'قَ[qalqalah]دۡ[/qalqalah]');
      expect(mad.laws, <String>['Mad Thabi’i']);
      expect(mad.markup, 'قَ[mad]ا[/mad]لَ');
    });

    test('detects mad lazim only in safe maddah contexts', () {
      final TajwidGeneratedVerse muqattaat = TajwidRuleEngine.generate('الٓمٓ');
      // Korpus memakai alef + maddah terdekomposisi (U+0627 U+0653).
      final TajwidGeneratedVerse lazim = TajwidRuleEngine.generate(
        'ضَا\u0653لّٗا',
      );
      // Waw bermaddah pada teks Utsmani tidak dipaksakan menjadi mad lazim.
      final TajwidGeneratedVerse ambiguous = TajwidRuleEngine.generate(
        'يَلۡبَثُوٓاْ',
      );

      expect(muqattaat.laws, contains('Mad Lazim'));
      expect(lazim.laws, contains('Mad Lazim'));
      expect(ambiguous.laws, isNot(contains('Mad Lazim')));
    });

    test('detects mad badal only with a matching hamza vowel', () {
      for (final String arabic in <String>[
        'ءَامَنُوا',
        'أُوْلَٰٓئِكَ',
        'إِيمَٰن',
      ]) {
        final TajwidGeneratedVerse result = TajwidRuleEngine.generate(arabic);
        expect(result.laws, contains('Mad Badal'), reason: arabic);
        expect(result.markup, contains('[mad_badal]'), reason: arabic);
        expect(
          TajwidRuleEngine.stripTags(result.markup),
          arabic,
          reason: arabic,
        );
      }
      // Harakat hamza tidak cocok: أَوْ dan أَيُّ bukan mad badal.
      expect(
        TajwidRuleEngine.generate('أَوْ').laws,
        isNot(contains('Mad Badal')),
      );
      expect(
        TajwidRuleEngine.generate('أَيُّ').laws,
        isNot(contains('Mad Badal')),
      );
      // Hamza di kata sebelumnya, bukan kata yang sama.
      expect(
        TajwidRuleEngine.generate('مَآ أَنزَلَ').laws,
        isNot(contains('Mad Badal')),
      );
    });

    test('detects mad munfasil only across a word before hamza', () {
      for (final String arabic in <String>['مَآ أَنزَلَ', 'فِيٓ أَنفُسِكُم']) {
        final TajwidGeneratedVerse result = TajwidRuleEngine.generate(arabic);
        expect(result.laws, contains('Mad Munfasil'), reason: arabic);
        expect(result.markup, contains('[mad_munfasil]'), reason: arabic);
        expect(
          TajwidRuleEngine.stripTags(result.markup),
          arabic,
          reason: arabic,
        );
      }
      // Hamza dalam kata yang sama bukan munfasil (mad wajib/muttasil).
      expect(
        TajwidRuleEngine.generate('جَآءَ').laws,
        isNot(contains('Mad Munfasil')),
      );
      // Kata berikutnya bukan hamza.
      expect(
        TajwidRuleEngine.generate('مَآ بَشَرٞ').laws,
        isNot(contains('Mad Munfasil')),
      );
    });

    test('does not elongate a word-final mad before alif wasl', () {
      // "wa-idhal-qubur", bukan "wa-idhaa al-qubur": alef elided saat wasl.
      // Fatha + alef superscript pada هَٰ tetap mad, tetapi alef akhir ذَا
      // tidak boleh ditandai karena bertemu alif wasl.
      final TajwidGeneratedVerse wasl = TajwidRuleEngine.generate(
        'هَٰذَا ٱلَّذِي',
      );
      expect(wasl.markup, '[mad]هَٰ[/mad]ذَا ٱلَّذِي');
      expect(wasl.markup, isNot(contains('ذَ[mad]ا[/mad] ٱل')));
      // Mad sebelum hamza awal kata = munfasil, bukan thabi'i.
      expect(
        TajwidRuleEngine.generate('أَنَا أُحۡيِۦ').laws,
        isNot(contains('Mad Thabi’i')),
      );
      // Kontrol: sebelum kata biasa, mad tetap sah.
      final TajwidGeneratedVerse control = TajwidRuleEngine.generate(
        'هَٰذَا خَيۡرٞ',
      );
      expect(control.markup, contains('[mad]'));
    });

    test('skips patterns that are not high confidence', () {
      // Izhar halqi sekarang didukung secara eksplisit.
      expect(
        TajwidRuleEngine.generate('أَنۡعَمۡتَ').laws,
        contains('Izhar Halqi'),
      );
      // Mad di akhir ayat adalah mad aridh, bukan thabi i.
      expect(
        TajwidRuleEngine.generate('يَدۡعُو').laws,
        isNot(contains('Mad Thabi’i')),
      );
      // Tanwin bertemu hamza adalah izhar halqi, bukan ikhfa/idgham.
      expect(
        TajwidRuleEngine.generate('عَذَابٌ إِلَىٰ').laws,
        isNot(contains('Ikhfa')),
      );
      expect(
        TajwidRuleEngine.generate('عَذَابٌ إِلَىٰ').laws,
        contains('Izhar Halqi'),
      );
      // Nun + ya/waw lintas kata adalah idgham bighunnah, bukan
      // bilaghunnah; keduanya tidak boleh tertukar.
      expect(
        TajwidRuleEngine.generate('مَن يَعۡمَلۡ').laws,
        isNot(contains('Idgham Bilaghunnah')),
      );
    });

    test('rejects markup that shifts the original text', () {
      const String arabic = 'قَالَ';
      expect(
        TajwidRuleEngine.isValidMarkup('قَ[mad]ا[/mad]لِ', arabic),
        isFalse,
      );
      expect(
        TajwidRuleEngine.isValidMarkup('قَ[mad]ا[/mad]لَ', arabic),
        isTrue,
      );
      expect(TajwidRuleEngine.isValidMarkup(arabic, arabic), isFalse);
    });
  });

  group('TajwidRuleEngine corpus sweep', () {
    test('every generated markup reconstructs the full corpus verse', () {
      final Map<String, dynamic> corpus = jsonDecode(
        File('assets/quran/quran_id.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      int scanned = 0;
      int withTags = 0;
      final Set<String> seen = <String>{};
      final RegExp openTag = RegExp(r'\[([a-z_]+)\]');
      final RegExp closeTag = RegExp(r'\[/([a-z_]+)\]');

      for (final Object? rawSurah in corpus['surahs'] as List<dynamic>) {
        final Map<String, dynamic> surah = rawSurah as Map<String, dynamic>;
        for (final Object? rawAyah in surah['ayahs'] as List<dynamic>) {
          final Map<String, dynamic> ayah = rawAyah as Map<String, dynamic>;
          final String verseId = '${surah['number']}:${ayah['number']}';
          final String arabic = ayah['arabic'] as String;
          final TajwidGeneratedVerse result = TajwidRuleEngine.generate(arabic);
          scanned++;
          if (result.isEmpty) {
            continue;
          }
          withTags++;
          expect(
            TajwidRuleEngine.stripTags(result.markup),
            arabic,
            reason: verseId,
          );
          expect(result.markup, isNot(arabic), reason: verseId);
          expect(result.tagCount, greaterThan(0), reason: verseId);
          final List<String> opens = openTag
              .allMatches(result.markup)
              .map((RegExpMatch m) => m.group(1)!)
              .toList();
          final List<String> closes = closeTag
              .allMatches(result.markup)
              .map((RegExpMatch m) => m.group(1)!)
              .toList();
          expect(closes, opens, reason: verseId);
          expect(opens.length, result.tagCount, reason: verseId);
          for (final String law in result.laws) {
            seen.add(law);
          }
        }
      }

      expect(scanned, 6236);
      // Aturan tambahan (izhar halqi, ikhfa syafawi, fatha + alef
      // superscript, dan jembatan tanwin-alif) mengangkat cakupan
      // generator menjadi 6.190 ayat.
      expect(withTags, 6190);
      expect(scanned - withTags, 46);
      expect(
        seen,
        containsAll(<String>[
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
        ]),
      );
    });

    test('existing catalog ids are canonical and exposed for skipping', () {
      final Set<String> annotated = TajwidCatalog.annotatedVerseIds;
      expect(annotated, isNotEmpty);
      for (final String verseId in annotated) {
        expect(RegExp(r'^\d+:\d+$').hasMatch(verseId), isTrue);
      }
    });
  });
}
