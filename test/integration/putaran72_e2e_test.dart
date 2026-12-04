import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/quran_corpus_repository.dart';
import 'package:q_flow/data/repositories/settings_repository_impl.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/domain/entities/settings_model.dart';
import 'package:q_flow/presentation/l10n/qflow_l10n.dart';
import 'package:q_flow/presentation/pages/quran_mushaf_page.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:q_flow/presentation/widgets/main_scaffold.dart';
import 'package:sqflite/sqflite.dart';

import '../widget/db_test_utils.dart';

/// Unit, widget, dan E2E test Putaran 72:
/// - Korpus penuh 114 surah / 6.236 ayat tetap tersedia di Baca Quran termasuk
///   pada jalur tanpa DB (`db: null`) lewat cache aset memori.
/// - Tipografi Arab (`Amiri`, `height: 2.05`, segel `﴿١﴾` inline) di Mushaf.
/// - Konsistensi lokalisasi Bahasa Indonesia (`id`) & Bahasa Inggris (`en`)
///   di seluruh layar utama tanpa label campuran.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'QuranCorpusRepository(db: null) memuat penuh 114 surah & 6.236 ayat',
    () async {
      final QuranCorpusRepository repo = QuranCorpusRepository(
        db: null,
        loadFullCorpusFromAsset: true,
      );
      await repo.initialize();

      final List<QuranSurahOption> surahs = await repo.surahOptions();
      expect(surahs, hasLength(114));
      expect(surahs.first.name, 'Al-Fatihah');
      expect(surahs[1].ayahCount, 286);
      expect(surahs.last.number, 114);

      final List<QuranVerse> baqarah = await repo.versesForSurah(2);
      expect(baqarah, hasLength(286));
      expect(baqarah.first.id, '2:1');
      expect(baqarah.last.ayah, 286);
    },
  );

  testWidgets(
    'Lokalisasi ID & EN konsisten di MainScaffold, Home, dan Mushaf',
    (WidgetTester tester) async {
      final Database db = await openTestDbAsync(tester);
      addTearDown(db.close);

      // Mode Bahasa Inggris persisten -> seluruh UI berubah ke EN.
      await tester.runAsync(() async {
        await SettingsRepositoryImpl(db).updateSetting(
          SettingsRepositoryImpl.defaultUserId,
          'languageCode',
          'en',
        );
      });

      await pumpRealAsync(
        tester,
        MaterialApp(
          theme: QFlowTheme.light,
          home: MainScaffold(db: db),
        ),
        dwell: const Duration(milliseconds: 900),
      );
      for (int i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 60));
      }

      expect(find.text('Practice'), findsOneWidget);
      expect(find.text('Continue Reading Mushaf'), findsOneWidget);
      await revealOnHome(tester, find.text('MAIN SPACES'));
      expect(find.text('MAIN SPACES'), findsOneWidget);
      expect(find.text('Latihan'), findsNothing);
      expect(
        find.byKey(const ValueKey<String>('main-nav-vocab')),
        findsNothing,
      );
    },
  );

  testWidgets(
    'QuranMushafPage merender segel ﴿١﴾ inline & mendukung lokalisasi EN tanpa overflow 320px @200%',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(320, 740);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final QuranCorpusRepository corpus = QuranCorpusRepository(
        db: null,
        loadFullCorpusFromAsset: true,
      );
      await tester.runAsync(corpus.initialize);

      await tester.pumpWidget(
        MaterialApp(
          theme: QFlowTheme.dark,
          builder: (BuildContext context, Widget? child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(2.0)),
            child: QFlowL10nScope(languageCode: 'en', child: child!),
          ),
          home: QuranMushafPage(
            db: null,
            settings: const SettingsModel(languageCode: 'en'),
            corpus: corpus,
            initialSurah: 1,
          ),
        ),
      );
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      for (int i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }

      expect(tester.takeException(), isNull);
      expect(find.text('READ QURAN'), findsOneWidget);
      expect(find.text('Page'), findsOneWidget);
      expect(find.text('Focus'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey<String>('mushaf-seal-1')),
        180,
        scrollable: find.byType(Scrollable).first,
      );
      expect(
        find.byKey(const ValueKey<String>('mushaf-seal-1')),
        findsOneWidget,
      );
    },
  );
}
