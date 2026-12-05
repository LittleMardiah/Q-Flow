import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/quran_corpus_repository.dart';
import 'package:q_flow/domain/entities/settings_model.dart';
import 'package:q_flow/presentation/l10n/qflow_l10n.dart';
import 'package:q_flow/presentation/pages/quran_mushaf_page.dart';
import 'package:q_flow/presentation/pages/study/general_search_flow.dart';
import 'package:q_flow/presentation/pages/study/vocabulary_study_flow.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:q_flow/presentation/widgets/main_scaffold.dart';
import 'package:q_flow/presentation/widgets/quran_study_widgets.dart';

/// Regresi Putaran 79:
/// 1. Korpus penuh Bahasa Inggris (`assets/quran/quran_en.json`, 6.236 ayat)
///    dimuat secara lazy dan pencarian lintas bahasa (`Surga`, `Heaven`,
///    `Neraka`, `Hell`, dan kata Arab bebas harakat `جنة`) bekerja akurat pada
///    korpus penuh tanpa banner peringatan sampel.
/// 2. Keseragaman font Arab `Amiri` (`QFlowArabicTypography`) pada
///    `VocabularyStudyFlow` selaras dengan `QuranMushafPage`.
/// 3. Tombol pintasan `⚙ Setelan` responsif dari berbagai tab.
/// 4. Pengayaan mikro info tanda waqaf tampil pada bottom sheet aksi ayat
///    untuk ayat bertanda waqaf (mis. `2:2`).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<String> loadIdAsset() =>
      File(QuranCorpusRepository.assetPath).readAsString();
  Future<String> loadEnAsset() =>
      File(QuranCorpusRepository.englishAssetPath).readAsString();

  group(
    'Putaran 79 — korpus EN lazy & pencarian lintas bahasa (6.236 ayat)',
    () {
      test('aset quran_en.json lengkap 6.236 ayat dan pencarian lintas bahasa akurat', () async {
        final QuranCorpusRepository repo = QuranCorpusRepository(
          db: null,
          loadAssetJson: loadIdAsset,
          loadEnglishAssetJson: loadEnAsset,
          loadFullCorpusFromAsset: true,
        );
        await repo.initialize();
        expect(repo.hasFullCorpus, isTrue);

        final Map<String, String> enMap = await repo
            .ensureEnglishTranslations();
        expect(enMap.length, QuranCorpusRepository.expectedAyahs);
        expect(
          enMap['1:1'],
          'In the name of Allah, Most Gracious, Most Merciful.',
        );

        for (final String query in <String>[
          'Surga',
          'Heaven',
          'Neraka',
          'Hell',
          'جنة',
        ]) {
          final QuranSearchPage page = await repo.searchPage(
            query,
            pageSize: 6,
            languageCode: 'en',
          );
          expect(
            page.total,
            greaterThan(20),
            reason:
                'Kueri lintas bahasa "$query" seharusnya menemukan > 20 ayat',
          );
          expect(page.verses, isNotEmpty);
        }
      });

      testWidgets(
        'GeneralSearchFlow bahasa EN & AR tidak menampilkan peringatan sampel dan menemukan hasil "Heaven"',
        (WidgetTester tester) async {
          final QuranCorpusRepository repo = QuranCorpusRepository(
            db: null,
            loadAssetJson: loadIdAsset,
            loadEnglishAssetJson: loadEnAsset,
            loadFullCorpusFromAsset: true,
          );
          await tester.runAsync(repo.initialize);
          await tester.runAsync(repo.ensureEnglishTranslations);

          await tester.pumpWidget(
            MaterialApp(
              theme: QFlowTheme.light,
              home: QFlowL10nScope(
                languageCode: 'en',
                child: Scaffold(
                  body: GeneralSearchFlow(
                    db: null,
                    repository: null,
                    corpus: repo,
                    settings: const SettingsModel(languageCode: 'en'),
                    onBack: () {},
                    onDeckCreated: () {},
                  ),
                ),
              ),
            ),
          );
          await tester.pump();
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 60)),
          );
          await tester.pump();

          expect(find.text('Search Quran Keywords'), findsOneWidget);
          expect(find.textContaining('Full corpus not loaded'), findsNothing);

          await tester.enterText(find.byType(TextField).first, 'Heaven');
          await tester.pump(const Duration(milliseconds: 350));
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 60)),
          );
          await tester.pump();

          expect(find.textContaining('Full corpus not loaded'), findsNothing);
          expect(find.textContaining('Al-Baqarah'), findsWidgets);
        },
      );
    },
  );

  group('Putaran 79 — keseragaman font Amiri di VocabularyStudyFlow', () {
    testWidgets('teks Arab pada VocabularyStudyFlow memakai font Amiri', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: QFlowTheme.light,
          home: QFlowL10nScope(
            languageCode: 'id',
            child: Scaffold(
              body: VocabularyStudyFlow(
                settings: const SettingsModel(),
                repository: null,
                onBack: () {},
                onProgressChanged: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final Iterable<Text> rtlTexts = tester
          .widgetList<Text>(find.byType(Text))
          .where((Text t) => t.textDirection == TextDirection.rtl);
      expect(rtlTexts, isNotEmpty);
      for (final Text t in rtlTexts) {
        expect(t.style?.fontFamily, QFlowArabicTypography.fontFamily);
      }
    });
  });

  group('Putaran 79 — responsivitas Settings & info tanda waqaf Mushaf', () {
    testWidgets(
      'tombol Settings selalu responsif saat berpindah dari Home, Quran, Latihan, dan Review',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: QFlowTheme.light,
            home: const MainScaffold(db: null),
          ),
        );
        await tester.pump();

        for (final String navKey in <String>[
          'main-nav-quran',
          'main-nav-study',
          'main-nav-review',
          'main-nav-home',
        ]) {
          await tester.tap(find.byKey(ValueKey<String>(navKey)));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 220));

          await tester.tap(
            find.byKey(const ValueKey<String>('main-settings-shortcut')),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 220));
          expect(find.text('APPEARANCE'), findsOneWidget);
        }
      },
    );

    testWidgets(
      'bottom sheet aksi ayat menampilkan info tanda waqaf pada Surah Al-Baqarah ayat 2',
      (WidgetTester tester) async {
        final QuranCorpusRepository repo = QuranCorpusRepository(
          db: null,
          loadAssetJson: loadIdAsset,
          loadEnglishAssetJson: loadEnAsset,
          loadFullCorpusFromAsset: true,
        );
        await tester.runAsync(repo.initialize);
        await tester.runAsync(repo.ensureEnglishTranslations);

        await tester.pumpWidget(
          MaterialApp(
            theme: QFlowTheme.light,
            home: QFlowL10nScope(
              languageCode: 'id',
              child: QuranMushafPage(
                db: null,
                corpus: repo,
                initialSurah: 2,
                initialAyah: 2,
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

        final Finder menu22 = find.byKey(
          const ValueKey<String>('mushaf-verse-menu-2:2'),
        );
        await tester.scrollUntilVisible(
          menu22,
          160,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(menu22);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey<String>('mushaf-action-waqf-info')),
          findsOneWidget,
        );
        expect(find.textContaining('Mu’anaqah'), findsOneWidget);
      },
    );
  });
}
