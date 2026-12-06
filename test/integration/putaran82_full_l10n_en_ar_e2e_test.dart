import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/quran_corpus_repository.dart';
import 'package:q_flow/data/repositories/study_repository_impl.dart';
import 'package:q_flow/domain/entities/settings_model.dart';
import 'package:q_flow/presentation/l10n/qflow_l10n.dart';
import 'package:q_flow/presentation/pages/home_screen.dart';
import 'package:q_flow/presentation/pages/quran_mushaf_page.dart';
import 'package:q_flow/presentation/pages/review_hub_screen.dart';
import 'package:q_flow/presentation/pages/study/quran_study_flow.dart';
import 'package:q_flow/presentation/pages/study/study_screen.dart';
import 'package:q_flow/presentation/pages/study/tajwid_study_flow.dart';
import 'package:q_flow/presentation/pages/study/vocabulary_study_flow.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';

/// Regresi Putaran 82 — audit lokalisasi penuh 3 bahasa (`id`, `en`, `ar`):
/// 1. `HomeScreen` hero & metrik tidak menyisakan string Indonesia di `en`/`ar`.
/// 2. `StudyScreen` (Practice Hub) + 3 kartu deck terlokalisasi di `en`/`ar`.
/// 3. Sub-alur `QuranStudyFlow`, `VocabularyStudyFlow`, dan `TajwidStudyFlow`
///    terlokalisasi di `en`/`ar`.
/// 4. `ReviewHubScreen` empty-state terlokalisasi di `en`/`ar`.
/// 5. `QuranMushafPage` mode `ar` (`العربية`) tidak membocorkan terjemahan
///    Bahasa Indonesia di bawah ayat Arab.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<String> loadIdAsset() =>
      File(QuranCorpusRepository.assetPath).readAsString();
  Future<String> loadEnAsset() =>
      File(QuranCorpusRepository.englishAssetPath).readAsString();

  group('Putaran 82 — HomeScreen & ReviewHubScreen (en & ar)', () {
    for (final String lang in <String>['en', 'ar']) {
      testWidgets('HomeScreen bahasa $lang bebas teks hero Indonesia', (
        WidgetTester tester,
      ) async {
        final ValueNotifier<SettingsModel> settings =
            ValueNotifier<SettingsModel>(SettingsModel(languageCode: lang));
        addTearDown(settings.dispose);

        await tester.pumpWidget(
          MaterialApp(
            theme: QFlowTheme.light,
            home: QFlowL10nScope(
              languageCode: lang,
              child: Scaffold(
                body: HomeScreen(db: null, settingsListenable: settings),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('Mulai istiqomah hari ini'), findsNothing);
        expect(find.textContaining('Deck aktif'), findsNothing);
        expect(find.textContaining('Kartu due'), findsNothing);
        expect(find.textContaining('Sesi selesai'), findsNothing);

        // Teks hero benar-benar hadir dalam bahasa aktif, bukan kosong.
        final QFlowL10n expected = QFlowL10n(lang);
        expect(find.text(expected.homeHeroTitle), findsOneWidget);
        expect(find.text(expected.homeHeroDeckActive), findsOneWidget);
        expect(find.text(expected.homeHeroCardsDue), findsOneWidget);
        expect(find.text(expected.homeHeroSessionsDone), findsOneWidget);
        expect(find.text(expected.homeHeroStreakStart), findsOneWidget);
      });

      testWidgets('ReviewHubScreen bahasa $lang bebas empty-state Indonesia', (
        WidgetTester tester,
      ) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: QFlowTheme.light,
            home: QFlowL10nScope(
              languageCode: lang,
              child: const Scaffold(body: ReviewHubScreen(db: null)),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.textContaining('Belum ada deck untuk di-review'),
          findsNothing,
        );
        final QFlowL10n expected = QFlowL10n(lang);
        expect(find.text(expected.reviewHubEmptyTitle), findsOneWidget);
        expect(find.text(expected.reviewHubEmptyBody), findsOneWidget);
      });
    }
  });

  group('Putaran 82 — StudyScreen & 3 sub-alur Latihan (en & ar)', () {
    for (final String lang in <String>['en', 'ar']) {
      testWidgets('StudyScreen hub bahasa $lang bebas teks Indonesia', (
        WidgetTester tester,
      ) async {
        final ValueNotifier<SettingsModel> settings =
            ValueNotifier<SettingsModel>(SettingsModel(languageCode: lang));
        addTearDown(settings.dispose);

        await tester.pumpWidget(
          MaterialApp(
            theme: QFlowTheme.light,
            home: QFlowL10nScope(
              languageCode: lang,
              child: Scaffold(
                body: StudyScreen(db: null, settingsListenable: settings),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('Mulai satu ayat hari ini'), findsNothing);
        expect(find.textContaining('Kosakata Arab per topik'), findsNothing);
        expect(find.textContaining('Jalur pilih ayat'), findsNothing);

        final QFlowL10n expected = QFlowL10n(lang);
        expect(find.text(expected.studyHubHeading), findsOneWidget);
        expect(find.text(expected.studyHeroStartTitle), findsOneWidget);
        expect(find.text(expected.deckQuranTitle), findsOneWidget);
        expect(find.text(expected.deckQuranDesc), findsOneWidget);
        expect(find.text(expected.deckQuranCount), findsOneWidget);
        expect(find.text(expected.deckVocabDesc), findsOneWidget);
        expect(find.text(expected.deckTajwidDesc), findsOneWidget);
      });

      testWidgets('QuranStudyFlow setup bahasa $lang bebas label Indonesia', (
        WidgetTester tester,
      ) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: QFlowTheme.light,
            home: QFlowL10nScope(
              languageCode: lang,
              child: Scaffold(
                body: QuranStudyFlow(
                  db: null,
                  settings: SettingsModel(languageCode: lang),
                  repository: null,
                  studyDecks: const <StudyDeckEntry>[],
                  onBack: () {},
                  onProgressChanged: () {},
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(find.text('Setup & Sesi Hafalan'), findsNothing);
        expect(find.text('Mulai Sesi Hafalan'), findsNothing);
        expect(find.text(QFlowL10n(lang).quranSetupTitle), findsOneWidget);
      });

      testWidgets('VocabularyStudyFlow bahasa $lang bebas label Indonesia', (
        WidgetTester tester,
      ) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: QFlowTheme.light,
            home: QFlowL10nScope(
              languageCode: lang,
              child: Scaffold(
                body: VocabularyStudyFlow(
                  settings: SettingsModel(languageCode: lang),
                  repository: null,
                  onBack: () {},
                  onProgressChanged: () {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Kosakata Bahasa Arab'), findsNothing);
        expect(find.text('Filter kategori'), findsNothing);
        final QFlowL10n expected = QFlowL10n(lang);
        expect(find.text(expected.vocabTitle), findsOneWidget);
        expect(find.text(expected.vocabFilterCategory), findsOneWidget);
        expect(find.text(expected.vocabPracticeMode), findsOneWidget);
        expect(
          find.text(expected.vocabCategoryLabel('Ibadah')),
          findsOneWidget,
        );
      });

      testWidgets('TajwidStudyFlow bahasa $lang bebas label Indonesia', (
        WidgetTester tester,
      ) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: QFlowTheme.light,
            home: QFlowL10nScope(
              languageCode: lang,
              child: Scaffold(
                body: TajwidStudyFlow(
                  db: null,
                  settings: SettingsModel(languageCode: lang),
                  onBack: () {},
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(find.text('Hukum Bacaan & Mode Tes'), findsNothing);
        expect(find.text('Filter Hukum Tajwid'), findsNothing);
        expect(find.text(QFlowL10n(lang).tajwidSetupTitle), findsOneWidget);
      });
    }
  });

  group('Putaran 82 — reaktif saat bahasa diganti tanpa restart', () {
    testWidgets('StudyScreen hub berganti id → en → ar secara reaktif', (
      WidgetTester tester,
    ) async {
      final ValueNotifier<SettingsModel> settings =
          ValueNotifier<SettingsModel>(const SettingsModel());
      addTearDown(settings.dispose);
      final ValueNotifier<String> language = ValueNotifier<String>('id');
      addTearDown(language.dispose);

      Widget build() => MaterialApp(
        theme: QFlowTheme.light,
        home: ValueListenableBuilder<String>(
          valueListenable: language,
          builder: (BuildContext context, String code, _) => QFlowL10nScope(
            languageCode: code,
            child: Scaffold(
              body: StudyScreen(db: null, settingsListenable: settings),
            ),
          ),
        ),
      );

      await tester.pumpWidget(build());
      await tester.pumpAndSettle();
      expect(
        find.text(const QFlowL10n('id').studyHeroStartTitle),
        findsOneWidget,
      );

      language.value = 'en';
      await tester.pumpAndSettle();
      expect(
        find.text(const QFlowL10n('en').studyHeroStartTitle),
        findsOneWidget,
      );
      expect(
        find.text(const QFlowL10n('id').studyHeroStartTitle),
        findsNothing,
      );

      language.value = 'ar';
      await tester.pumpAndSettle();
      expect(
        find.text(const QFlowL10n('ar').studyHeroStartTitle),
        findsOneWidget,
      );
      expect(
        find.text(const QFlowL10n('en').studyHeroStartTitle),
        findsNothing,
      );
    });
  });

  group('Putaran 82 — QuranMushafPage mode Bahasa Arab (ar)', () {
    testWidgets(
      'mode ar tidak menampilkan terjemahan Indonesia di bawah ayat Arab',
      (WidgetTester tester) async {
        final QuranCorpusRepository repo = QuranCorpusRepository(
          db: null,
          loadAssetJson: loadIdAsset,
          loadEnglishAssetJson: loadEnAsset,
          loadFullCorpusFromAsset: true,
        );
        await tester.runAsync(repo.initialize);

        await tester.pumpWidget(
          MaterialApp(
            theme: QFlowTheme.light,
            home: QFlowL10nScope(
              languageCode: 'ar',
              child: QuranMushafPage(
                db: null,
                corpus: repo,
                settings: const SettingsModel(
                  languageCode: 'ar',
                  showTranslation: true,
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 80)),
        );
        await tester.pump();

        // Kontrol Mushaf tampil dalam Bahasa Arab.
        expect(find.text('صفحة'), findsOneWidget);
        expect(find.text('تركيز'), findsOneWidget);

        // Tidak ada terjemahan Bahasa Indonesia yang bocor di mode Arab.
        expect(
          find.byKey(const ValueKey<String>('mushaf-translation-1:1')),
          findsNothing,
        );
        expect(find.textContaining('Dengan nama Allah'), findsNothing);
      },
    );
  });
}
