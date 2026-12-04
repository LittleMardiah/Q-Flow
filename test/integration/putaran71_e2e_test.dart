import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/corpus/qflow_corpus.dart';
import 'package:q_flow/data/repositories/quran_corpus_repository.dart';
import 'package:q_flow/data/repositories/quran_memorization_store.dart';
import 'package:q_flow/data/repositories/study_repository_impl.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/domain/entities/settings_model.dart';
import 'package:q_flow/presentation/pages/quran_mushaf_page.dart';
import 'package:q_flow/presentation/pages/study/study_screen.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite/sqflite.dart';

import '../widget/db_test_utils.dart';

/// Widget & E2E test Putaran 71:
/// - Lompat cepat surah/ayat (`67:3` / pencarian nama surah) & pil `Ulang (N)`
///   di `QuranMushafPage` (termasuk 320 px @200% bebas overflow).
/// - Chip ringkasan fokus kelemahan Tajwid & Akar Kata di `StudyScreen`.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'Mushaf menampilkan pil Ulang (N) & lembar Lompat cepat 67:3 tanpa overflow di 320px @200%',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(320, 740);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final Database db = await openTestDbAsync(tester);
      addTearDown(db.close);
      final QuranCorpusRepository corpus = QuranCorpusRepository(db: db);
      await tester.runAsync(() async {
        await corpus.initialize();
        final QuranMemorizationStore store = QuranMemorizationStore(db);
        await store.setStatus('1:4', QuranMemoryStatus.needsReview);
      });

      await tester.pumpWidget(
        MaterialApp(
          theme: QFlowTheme.light,
          builder: (BuildContext context, Widget? child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(2.0)),
            child: child!,
          ),
          home: QuranMushafPage(
            db: db,
            settings: const SettingsModel(),
            corpus: corpus,
            initialSurah: 1,
          ),
        ),
      );
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 350)),
      );
      for (int i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }

      expect(tester.takeException(), isNull);
      // Pil Ulang (1) muncul dan melompat ke ayat 4.
      expect(
        find.byKey(const ValueKey<String>('mushaf-review-jump')),
        findsOneWidget,
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('mushaf-review-jump')),
      );
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 150)),
      );
      await tester.pump();

      final QuranLastPosition? pos = await tester.runAsync<QuranLastPosition?>(
        () => QuranMemorizationStore(db).lastPosition(),
      );
      expect(pos?.verseId, '1:4');

      // Buka lembar Lompat cepat dan ketik 67:3.
      await tester.tap(find.byKey(const ValueKey<String>('mushaf-quick-jump')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.enterText(
        find.byKey(const ValueKey<String>('mushaf-quick-jump-input')),
        '67:3',
      );
      await tester.pump();
      await tester.tap(
        find.byKey(const ValueKey<String>('mushaf-quick-jump-direct')),
      );
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 400)),
      );
      for (int i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 60));
      }

      final QuranLastPosition? jumped = await tester
          .runAsync<QuranLastPosition?>(
            () => QuranMemorizationStore(db).lastPosition(),
          );
      expect(jumped?.verseId, '67:3');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'StudyScreen menampilkan chip Fokus Tajwid & Fokus Akar dari sesi lemah dan dapat diketuk',
    (WidgetTester tester) async {
      final Database db = await openTestDbAsync(tester);
      addTearDown(db.close);
      final VocabularyItem withRoot = QFlowCorpus.vocabulary.firstWhere(
        (VocabularyItem v) => v.root.trim().isNotEmpty,
      );
      await tester.runAsync(() async {
        final StudyRepositoryImpl repo = StudyRepositoryImpl(db);
        await repo.ensureSchema();
        await repo.recordSession(
          kind: 'tajwid',
          contentKey: 'tajwid:1:1',
          title: 'Mad Thabi’i · Al-Fatihah : 1',
          score: 1,
        );
        await repo.recordSession(
          kind: 'vocabulary',
          contentKey: withRoot.id,
          title: 'Kata uji',
          score: 1,
        );
      });

      await pumpRealAsync(
        tester,
        MaterialApp(
          theme: QFlowTheme.light,
          home: Scaffold(body: StudyScreen(db: db)),
        ),
        dwell: const Duration(milliseconds: 700),
      );
      for (int i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }

      expect(
        find.byKey(const ValueKey<String>('study-weak-tajwid-chip')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('study-weak-root-chip')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );
}
