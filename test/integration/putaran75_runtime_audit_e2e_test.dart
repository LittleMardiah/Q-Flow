import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/corpus/tajwid_catalog.dart';
import 'package:q_flow/data/repositories/quran_corpus_repository.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/domain/entities/settings_model.dart';
import 'package:q_flow/domain/entities/tajwid_law_config.dart';
import 'package:q_flow/presentation/l10n/qflow_l10n.dart';
import 'package:q_flow/presentation/pages/stats_screen.dart';
import 'package:q_flow/presentation/pages/study/general_search_flow.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:q_flow/presentation/widgets/main_scaffold.dart';
import 'package:q_flow/presentation/widgets/quran_study_widgets.dart';

/// Regresi Putaran 75:
/// 1. Korpus penuh 6.236 ayat via memori (tanpa SQLite / target Web) untuk
///    pencarian "Surga" pada GeneralSearchFlow tanpa pesan fallback sampel.
/// 2. StatsScreen pada mode Web (`db: null, allowEmptyWhenNoDb: true`) tampil
///    aman tanpa pesan error, dan memiliki AppBar saat di-push.
/// 3. Tombol pintasan Settings & Stats pada MainScaffold responsif lintas tab.
/// 4. Pemetaan 10 hukum Tajwid lengkap dan anotasi Al-Fatihah 1:1..1:7 utuh.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<String> loadAssetFromDisk() {
    return File(QuranCorpusRepository.assetPath).readAsString();
  }

  group('Putaran 75 — korpus penuh memori (tanpa SQLite / Web)', () {
    test('mencari "Surga" di 6.236 ayat tanpa jatuh ke sampel', () async {
      final QuranCorpusRepository repo = QuranCorpusRepository(
        db: null,
        loadAssetJson: loadAssetFromDisk,
        loadFullCorpusFromAsset: true,
      );
      await repo.initialize();

      expect(repo.hasFullCorpus, isTrue);
      expect(repo.error, isNull);
      expect(await repo.totalVerses(), QuranCorpusRepository.expectedAyahs);
      expect((await repo.surahOptions()).length, 114);
      expect((await repo.juzOptions()).length, 30);

      final QuranSearchPage page = await repo.searchPage('Surga', pageSize: 10);
      expect(page.total, greaterThan(50));
      expect(page.verses, isNotEmpty);
      expect(
        page.verses.every(
          (QuranVerse v) => v.translation.toLowerCase().contains('surga'),
        ),
        isTrue,
      );

      final QuranVerse? kursiy = await repo.verseById('2:255');
      expect(kursiy, isNotNull);
      expect(kursiy!.surahNumber, 2);
      expect(kursiy.ayah, 255);
    });

    testWidgets(
      'GeneralSearchFlow menampilkan hasil "Surga" dari korpus penuh tanpa peringatan sampel',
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
              child: Scaffold(
                body: GeneralSearchFlow(
                  db: null,
                  repository: null,
                  corpus: repo,
                  settings: const SettingsModel(),
                  onBack: () {},
                  onDeckCreated: () {},
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump();

        expect(find.textContaining('Korpus penuh belum termuat'), findsNothing);

        await tester.enterText(find.byType(TextField).first, 'Surga');
        await tester.pump(const Duration(milliseconds: 350));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump();

        expect(find.textContaining('Korpus penuh belum termuat'), findsNothing);
        expect(find.textContaining('Al-Baqarah : 25'), findsWidgets);
      },
    );
  });

  group('Putaran 75 — StatsScreen, Settings & MainScaffold', () {
    testWidgets(
      'StatsScreen dengan allowEmptyWhenNoDb tidak menampilkan error saat db null',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: QFlowL10nScope(
              languageCode: 'id',
              child: const StatsScreen(db: null, allowEmptyWhenNoDb: true),
            ),
          ),
        );
        await tester.pump();
        await tester.pump();

        expect(
          find.text('Gagal memuat statistik. Silakan coba lagi.'),
          findsNothing,
        );
        expect(
          find.text(
            'Belum ada data ulasan. Mulai belajar untuk melihat progres Anda.',
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'StatsScreen menampilkan AppBar dengan tombol kembali saat di-push',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: QFlowL10nScope(
              languageCode: 'id',
              child: Builder(
                builder: (BuildContext context) {
                  return Scaffold(
                    body: TextButton(
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const StatsScreen(
                              db: null,
                              allowEmptyWhenNoDb: true,
                            ),
                          ),
                        );
                      },
                      child: const Text('Buka Stats'),
                    ),
                  );
                },
              ),
            ),
          ),
        );

        await tester.tap(find.text('Buka Stats'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        expect(find.byType(AppBar), findsOneWidget);
        expect(find.byType(BackButton), findsOneWidget);
      },
    );

    testWidgets(
      'pintasan Settings dan Stats pada MainScaffold tetap responsif lintas tab',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: QFlowTheme.light,
            home: const MainScaffold(db: null),
          ),
        );
        await tester.pump();

        await tester.tap(
          find.byKey(const ValueKey<String>('main-settings-shortcut')),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        expect(find.text('Setelan'), findsWidgets);

        await tester.tap(
          find.byKey(const ValueKey<String>('main-stats-shortcut')),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        expect(find.text('Statistik'), findsWidgets);

        await tester.tap(
          find.byKey(const ValueKey<String>('main-settings-shortcut')),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        expect(find.text('APPEARANCE'), findsOneWidget);
      },
    );
  });

  group('Putaran 75 — audit cakupan Tajwid & 10 hukum', () {
    test('seluruh TajwidRule aktif terpetakan ke kunci 10 hukum Model 6', () {
      final Set<String> knownKeys = TajwidLawConfig.all
          .map((TajwidLawConfig c) => c.key)
          .toSet();
      for (final TajwidRule rule in TajwidRule.values) {
        if (rule == TajwidRule.none) continue;
        final String? key = TajwidLawRules.keyFor(rule);
        expect(key, isNotNull, reason: 'Aturan $rule belum terpetakan');
        expect(knownKeys, contains(key));
      }
    });

    test(
      'Al-Fatihah 1:1..1:7 memiliki anotasi Tajwid menyeluruh dan valid',
      () async {
        final QuranCorpusRepository repo = QuranCorpusRepository(
          db: null,
          loadAssetJson: loadAssetFromDisk,
          loadFullCorpusFromAsset: true,
        );
        await repo.initialize();
        final List<QuranVerse> fatihah = await repo.versesForSurah(1);
        expect(fatihah, hasLength(7));

        for (final QuranVerse verse in fatihah) {
          expect(verse.tajwidMarkup, isNotEmpty, reason: '${verse.id} kosong');
          final List<TajwidSegment> colored = verse.tajwidSegments
              .where((TajwidSegment s) => s.rule != TajwidRule.none)
              .toList();
          expect(colored.length, greaterThanOrEqualTo(2), reason: verse.id);
        }

        // Ayat 1:7 mencakup beberapa segmen Mad (termasuk Mad Lazim).
        final QuranVerse ayah7 = fatihah[6];
        final List<TajwidSegment> ayah7Colored = ayah7.tajwidSegments
            .where((TajwidSegment s) => s.rule != TajwidRule.none)
            .toList();
        expect(ayah7Colored.length, greaterThanOrEqualTo(5));
        expect(
          TajwidCatalog.verifiedLawsForVerse(ayah7.audioKey, ayah7.arabic),
          contains('Mad Lazim'),
        );
      },
    );
  });
}
