import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/quran_corpus_repository.dart';
import 'package:q_flow/data/repositories/study_repository_impl.dart';
import 'package:q_flow/domain/entities/settings_model.dart';
import 'package:q_flow/presentation/l10n/qflow_l10n.dart';
import 'package:q_flow/presentation/pages/study/quran_study_flow.dart';
import 'package:q_flow/presentation/pages/study/tajwid_study_flow.dart';
import 'package:q_flow/presentation/pages/study/vocabulary_study_flow.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../widget/db_test_utils.dart';

/// Regresi Putaran 82 — sesi di dalam sub-alur Latihan juga harus mengikuti
/// bahasa aktif, bukan hanya layar setup:
/// 1. `QuranStudyFlow`: kontrol sesi (toggle, evaluasi 3 tingkat) dan rekap
///    akhir dalam `en`/`ar`.
/// 2. `VocabularyStudyFlow`: kuis pilihan ganda dalam `en`/`ar`.
/// 3. `TajwidStudyFlow`: kuis identifikasi hukum dalam `en`/`ar`.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Database db;
  late QuranCorpusRepository corpus;

  setUp(() async {
    db = await openTestDatabase();
    corpus = QuranCorpusRepository(db: db);
    await corpus.initialize();
  });

  tearDown(() async {
    await db.close();
  });

  Widget wrap(String lang, Widget child) => MaterialApp(
    theme: QFlowTheme.light,
    home: QFlowL10nScope(
      languageCode: lang,
      child: Scaffold(body: child),
    ),
  );

  for (final String lang in <String>['en', 'ar']) {
    final QFlowL10n l10n = QFlowL10n(lang);

    testWidgets('sesi hafalan & rekap Quran bahasa $lang', (
      WidgetTester tester,
    ) async {
      await pumpAsync(
        tester,
        wrap(
          lang,
          QuranStudyFlow(
            db: db,
            settings: SettingsModel(languageCode: lang),
            repository: null,
            corpus: corpus,
            studyDecks: const <StudyDeckEntry>[],
            onBack: () {},
            onProgressChanged: () {},
          ),
        ),
        dwell: const Duration(milliseconds: 1200),
      );

      final Finder start = find.text(l10n.quranStartSession);
      await tester.scrollUntilVisible(
        start,
        280,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(start);
      await settleAsync(tester);
      await tester.tap(start);
      await settleAsync(tester, dwell: const Duration(milliseconds: 1200));

      // Kontrol sesi memakai bahasa aktif.
      expect(find.text(l10n.quranRecallModeToggle(false)), findsOneWidget);
      expect(find.text(l10n.quranTranslationToggle(true)), findsOneWidget);
      expect(find.textContaining('Mode Hafalan'), findsNothing);

      // Tombol evaluasi 3 tingkat berada di bawah ayat; gulir dulu.
      final Finder strongButton = find.text(l10n.quranScoreStrong);
      await tester.scrollUntilVisible(
        strongButton,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await settleAsync(tester);
      expect(find.text(l10n.quranEvaluationTitle), findsOneWidget);
      expect(find.text(l10n.quranScoreWeak), findsOneWidget);
      expect(find.text(l10n.quranScoreFair), findsOneWidget);
      expect(find.text(l10n.quranScoreStrong), findsOneWidget);

      // Evaluasi seluruh ayat sampai rekap akhir tampil.
      for (int i = 0; i < 12; i++) {
        if (find.text(l10n.quranSessionDone).evaluate().isNotEmpty) {
          break;
        }
        if (strongButton.evaluate().isEmpty) {
          await tester.scrollUntilVisible(
            strongButton,
            300,
            scrollable: find.byType(Scrollable).first,
          );
        }
        await tester.ensureVisible(strongButton);
        await settleAsync(tester);
        await tester.tap(strongButton.first);
        await settleAsync(tester);
      }

      expect(find.text(l10n.quranSessionDone), findsOneWidget);
      expect(find.text(l10n.quranRepeatSession), findsOneWidget);
      expect(find.text(l10n.quranBackToSetup), findsOneWidget);
      expect(find.text('Sesi selesai'), findsNothing);
    });

    testWidgets('kuis kosakata bahasa $lang memakai label aktif', (
      WidgetTester tester,
    ) async {
      await pumpAsync(
        tester,
        wrap(
          lang,
          VocabularyStudyFlow(
            settings: SettingsModel(languageCode: lang),
            repository: null,
            onBack: () {},
            onProgressChanged: () {},
          ),
        ),
        dwell: const Duration(milliseconds: 400),
      );

      final Finder start = find.text(l10n.vocabStartPractice);
      await tester.scrollUntilVisible(
        start,
        260,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(start);
      await settleAsync(tester);
      await tester.tap(start);
      await settleAsync(tester);

      expect(find.text(l10n.vocabModeTitle('wordToMeaning')), findsOneWidget);
      expect(find.text(l10n.vocabModePrompt('wordToMeaning')), findsOneWidget);
      expect(find.text(l10n.vocabEndPractice), findsOneWidget);
      expect(find.textContaining('Soal 1 /'), findsNothing);
    });

    testWidgets('kuis tajwid bahasa $lang memakai label aktif', (
      WidgetTester tester,
    ) async {
      await pumpAsync(
        tester,
        wrap(
          lang,
          TajwidStudyFlow(
            db: db,
            settings: SettingsModel(languageCode: lang),
            corpus: corpus,
            onBack: () {},
          ),
        ),
        dwell: const Duration(milliseconds: 1200),
      );

      final Finder start = find.byKey(
        const ValueKey<String>('tajwid-quiz-start'),
      );
      await tester.scrollUntilVisible(
        start,
        280,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(start);
      await settleAsync(tester);
      await tester.tap(start);
      await settleAsync(tester, dwell: const Duration(milliseconds: 600));

      expect(find.text(l10n.tajwidQuizHeading), findsOneWidget);
      expect(find.text(l10n.tajwidQuizHiddenNote), findsOneWidget);
      expect(find.textContaining('Soal 1 /'), findsNothing);
    });
  }
}
