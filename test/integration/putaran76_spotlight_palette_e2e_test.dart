import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/quran_corpus_repository.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/domain/entities/settings_model.dart';
import 'package:q_flow/domain/entities/tajwid_law_config.dart';
import 'package:q_flow/presentation/l10n/qflow_l10n.dart';
import 'package:q_flow/presentation/pages/quran_mushaf_page.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:q_flow/presentation/widgets/quran_study_widgets.dart';

/// Regresi Putaran 76:
/// 1. Interaksi pil hukum Tajwid di Baca Quran menampilkan banner Mode Sorot
///    yang jelas (termasuk saat 0 ayat cocok) beserta tombol "Tampilkan Semua".
/// 2. Palet 10 hukum Tajwid (Sunlit Sand & Basalt Night) unik antar-hukum,
///    selaras dengan TajwidLawConfig, dan memisahkan rona Mad Thabi'i vs
///    Mad Far'i secara tegas (>= 20 derajat).
/// 3. Pewarnaan per-huruf pemicu lintas surah pada korpus penuh terverifikasi.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<String> loadAssetFromDisk() {
    return File(QuranCorpusRepository.assetPath).readAsString();
  }

  group('Putaran 76 — interaksi spotlight Tajwid di Baca Quran', () {
    testWidgets(
      'mengetuk pil hukum menampilkan banner Mode Sorot dan tombol Tampilkan Semua',
      (WidgetTester tester) async {
        final QuranCorpusRepository repo = QuranCorpusRepository(
          db: null,
          loadAssetJson: loadAssetFromDisk,
          loadFullCorpusFromAsset: true,
        );
        await tester.runAsync(repo.initialize);

        await tester.pumpWidget(
          MaterialApp(
            theme: QFlowTheme.light,
            home: QFlowL10nScope(
              languageCode: 'id',
              child: QuranMushafPage(
                db: null,
                corpus: repo,
                settings: const SettingsModel(),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 80)),
        );
        await tester.pump();

        expect(
          find.byKey(const ValueKey<String>('mushaf-spotlight-banner')),
          findsNothing,
        );

        // Ketuk Ikhfa Haqiqi pada Al-Fatihah (0 ayat Ikhfa di surah ini).
        await tester.tap(
          find.byKey(const ValueKey<String>('mushaf-law-ikhfa')),
        );
        await tester.pump();

        expect(
          find.byKey(const ValueKey<String>('mushaf-spotlight-banner')),
          findsOneWidget,
        );
        expect(find.textContaining('Mode Sorot: Ikhfa Haqiqi'), findsOneWidget);
        expect(find.textContaining('tidak ada di surah ini'), findsOneWidget);
        expect(find.text('Tampilkan Semua'), findsOneWidget);

        // Ketuk Tampilkan Semua untuk menormalkan sorotan.
        await tester.tap(
          find.byKey(const ValueKey<String>('mushaf-spotlight-reset')),
        );
        await tester.pump();

        expect(
          find.byKey(const ValueKey<String>('mushaf-spotlight-banner')),
          findsNothing,
        );
      },
    );
  });

  group('Putaran 76 — pembedaan warna 10 hukum Tajwid', () {
    test('seluruh 10 hukum punya warna unik dan selaras antara TajwidPalette & TajwidLawConfig', () {
      for (final ThemeData theme in <ThemeData>[
        QFlowTheme.light,
        QFlowTheme.dark,
      ]) {
        final ColorScheme scheme = theme.colorScheme;
        final bool dark = scheme.brightness == Brightness.dark;
        final Set<int> uniqueColors = <int>{};
        for (final TajwidLawConfig law in TajwidLawConfig.all) {
          final Color expected = dark ? law.colorDark : law.colorLight;
          uniqueColors.add(expected.toARGB32());
          final Set<TajwidRule> rules = TajwidLawRules.rulesForKey(law.key);
          expect(rules, isNotEmpty, reason: '${law.key} tidak punya rule');
          for (final TajwidRule rule in rules) {
            expect(
              TajwidPalette.colorFor(scheme, rule),
              expected,
              reason:
                  'Warna ${law.key} ($rule) tidak sinkron di ${scheme.brightness}',
            );
          }
        }
        expect(
          uniqueColors.length,
          TajwidLawConfig.all.length,
          reason: 'Ada warna duplikat di tema ${scheme.brightness}',
        );
      }
    });

    test('Mad Thabi’i dan Mad Far’i memiliki pemisahan rona HSV >= 20 derajat', () {
      for (final ThemeData theme in <ThemeData>[
        QFlowTheme.light,
        QFlowTheme.dark,
      ]) {
        final ColorScheme scheme = theme.colorScheme;
        final HSVColor thabii = HSVColor.fromColor(
          TajwidPalette.colorFor(scheme, TajwidRule.mad),
        );
        final HSVColor fari = HSVColor.fromColor(
          TajwidPalette.colorFor(scheme, TajwidRule.madMunfasil),
        );
        final double diff = (thabii.hue - fari.hue).abs();
        final double circularDiff = diff > 180 ? 360 - diff : diff;
        expect(
          circularDiff,
          greaterThanOrEqualTo(20.0),
          reason:
              'Rona Mad Thabi’i (${thabii.hue.toStringAsFixed(1)}°) dan '
              'Mad Far’i (${fari.hue.toStringAsFixed(1)}°) terlalu dekat di ${scheme.brightness}',
        );
      }
    });
  });

  group('Putaran 76 — cakupan anotasi lintas surah', () {
    test(
      'berbagai hukum Tajwid muncul akurat di beberapa surah korpus penuh',
      () async {
        final QuranCorpusRepository repo = QuranCorpusRepository(
          db: null,
          loadAssetJson: loadAssetFromDisk,
          loadFullCorpusFromAsset: true,
        );
        await repo.initialize();

        final List<String> sampleIds = <String>[
          '1:1',
          '2:3',
          '2:5',
          '105:4',
          '112:3',
          '114:1',
        ];
        final Set<TajwidRule> seenRules = <TajwidRule>{};
        for (final String id in sampleIds) {
          final QuranVerse? verse = await repo.verseById(id);
          expect(verse, isNotNull, reason: 'Ayat $id tidak ditemukan');
          for (final TajwidSegment seg in verse!.tajwidSegments) {
            if (seg.rule != TajwidRule.none) {
              seenRules.add(seg.rule);
            }
          }
        }
        expect(
          seenRules,
          containsAll(<TajwidRule>[
            TajwidRule.mad,
            TajwidRule.ghunnah,
            TajwidRule.qalqalah,
            TajwidRule.ikhfa,
            TajwidRule.idgham,
          ]),
        );
      },
    );
  });
}
