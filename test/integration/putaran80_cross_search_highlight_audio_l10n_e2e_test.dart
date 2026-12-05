import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/audio/qari_audio_catalog.dart';
import 'package:q_flow/data/audio/qari_audio_player.dart';
import 'package:q_flow/data/audio/qari_audio_service.dart';
import 'package:q_flow/data/audio/qari_local_audio_store.dart';
import 'package:q_flow/data/repositories/quran_corpus_repository.dart';
import 'package:q_flow/domain/entities/settings_model.dart';
import 'package:q_flow/presentation/l10n/qflow_l10n.dart';
import 'package:q_flow/presentation/pages/quran_mushaf_page.dart';
import 'package:q_flow/presentation/pages/stats_screen.dart';
import 'package:q_flow/presentation/pages/study/general_search_flow.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:q_flow/presentation/widgets/main_scaffold.dart';
import 'package:q_flow/presentation/widgets/quran_study_widgets.dart';

/// Regresi Putaran 80:
/// 1. Pencarian lintas bahasa penuh untuk konsep `Surga/Heaven/Paradise`,
///    `Neraka/Hell`, `Maut/Death`, `Istana/Palace`, dan kata Arab bebas harakat.
/// 2. Penebalan kata kunci pada terjemahan sekaligus potongan kata Arab,
///    dengan tipografi `Amiri` yang sama seperti Mushaf.
/// 3. Tombol `⚙ Setelan` tetap dapat ditekan pada layar sempit & teks besar.
/// 4. Auto-advance murottal ke ayat berikutnya, tetap hormat pada Stop.
/// 5. Lokalisasi `id` bebas istilah mentah `FSRS` di UI.

class _AdvancePlayer implements QariAudioPlayer {
  final StreamController<void> _completed = StreamController<void>.broadcast();
  final StreamController<Object> _errors = StreamController<Object>.broadcast();
  int playCalls = 0;
  int stopCalls = 0;

  Future<void> finish() async => _completed.add(null);

  Future<void> fail() async => _errors.add(StateError('decode failed'));

  @override
  Stream<void> get completed => _completed.stream;

  @override
  Stream<Object> get errors => _errors.stream;

  @override
  Future<void> setFilePath(String path) async {}

  @override
  Future<void> play() async {
    playCalls++;
  }

  @override
  Future<void> pause() async {}

  @override
  Future<void> stop() async {
    stopCalls++;
  }

  @override
  Future<void> dispose() async {
    await _completed.close();
    await _errors.close();
  }
}

class _FakeStore implements QariLocalAudioStore {
  @override
  Future<String?> findExisting({
    required String qariId,
    required int? surahNumber,
    required String surahName,
    required int ayah,
  }) async {
    return '/fake/$qariId/${surahNumber ?? 1}_$ayah.mp3';
  }

  @override
  Future<String?> cacheAsset(
    QariAudioAsset asset, {
    required String qariId,
    required int? surahNumber,
    required String surahName,
    required int ayah,
  }) async {
    return '/fake/$qariId/${surahNumber ?? 1}_$ayah.mp3';
  }
}

bool _hasArabic(String text) => RegExp(r'[\u0621-\u064A]').hasMatch(text);

Future<void> _expectHighlights(
  WidgetTester tester, {
  required bool requireArabic,
}) async {
  final Iterable<RichText> richTexts = tester.widgetList<RichText>(
    find.byType(RichText),
  );
  bool hasBoldTranslation = false;
  bool hasBoldArabic = false;
  bool hasAmiri = false;
  for (final RichText rich in richTexts) {
    final String plain = rich.text.toPlainText();
    final bool plainHasArabic = _hasArabic(plain);
    void inspect(InlineSpan span) {
      if (span is! TextSpan) {
        return;
      }
      final String? family = span.style?.fontFamily;
      if (family == QFlowArabicTypography.fontFamily) {
        hasAmiri = true;
      }
      if (plainHasArabic) {
        expect(
          family,
          isNot('serif'),
          reason:
              'Teks Arab hasil pencarian tidak boleh memakai font '
              'serif lama',
        );
      }
      final String? text = span.text;
      if (text != null &&
          text.trim().isNotEmpty &&
          span.style?.fontWeight == FontWeight.w800) {
        if (_hasArabic(text)) {
          hasBoldArabic = true;
        } else if (!plainHasArabic) {
          hasBoldTranslation = true;
        }
      }
      for (final InlineSpan child in span.children ?? const <InlineSpan>[]) {
        inspect(child);
      }
    }

    inspect(rich.text);
  }

  expect(
    hasAmiri,
    isTrue,
    reason: 'Pratinjau ayat harus memakai tipografi Amiri',
  );
  if (requireArabic) {
    expect(
      hasBoldArabic,
      isTrue,
      reason: 'Potongan kata Arab yang berpadanan harus ditebalkan',
    );
  }
  expect(
    hasBoldTranslation,
    isTrue,
    reason: 'Kata terjemahan yang berpadanan harus ditebalkan',
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<String> loadIdAsset() =>
      File(QuranCorpusRepository.assetPath).readAsString();
  Future<String> loadEnAsset() =>
      File(QuranCorpusRepository.englishAssetPath).readAsString();

  Future<QuranCorpusRepository> buildCorpus() async {
    final QuranCorpusRepository repo = QuranCorpusRepository(
      db: null,
      loadAssetJson: loadIdAsset,
      loadEnglishAssetJson: loadEnAsset,
      loadFullCorpusFromAsset: true,
    );
    await repo.initialize();
    // Pramuat korpus Inggris di luar fake-async widget test agar pencarian
    // lintas bahasa tidak bergantung pada I/O nyata saat `pump`.
    await repo.ensureEnglishTranslations();
    return repo;
  }

  group('Putaran 80 — pencarian lintas bahasa korpus penuh', () {
    test(
      'konsep Surga/Heaven/Neraka/Hell/Maut/Death/Istana ditemukan',
      () async {
        final QuranCorpusRepository repo = await buildCorpus();
        expect(repo.hasFullCorpus, isTrue);

        const Map<String, int> minimumTotal = <String, int>{
          'Surga': 20,
          'Heaven': 20,
          'Paradise': 3,
          'Neraka': 20,
          'Hell': 20,
          'Maut': 20,
          'Death': 20,
          'Istana': 5,
          'Palace': 5,
          'جنة': 20,
          'الموت': 20,
        };
        for (final MapEntry<String, int> entry in minimumTotal.entries) {
          for (final String language in <String>['id', 'en']) {
            final QuranSearchPage page = await repo.searchPage(
              entry.key,
              pageSize: 6,
              languageCode: language,
            );
            expect(
              page.total,
              greaterThanOrEqualTo(entry.value),
              reason:
                  'Kueri "${entry.key}" (lang=$language) mengembalikan '
                  '${page.total} ayat',
            );
            expect(page.verses, isNotEmpty);
          }
        }
      },
    );

    test('"Maut" dan "Death" berbagi himpunan ayat lintas bahasa', () async {
      final QuranCorpusRepository repo = await buildCorpus();
      final QuranSearchPage maut = await repo.searchPage('Maut', pageSize: 100);
      final QuranSearchPage death = await repo.searchPage(
        'Death',
        pageSize: 100,
      );
      final Set<String> mautIds = maut.verses.map((verse) => verse.id).toSet();
      final Set<String> deathIds = death.verses
          .map((verse) => verse.id)
          .toSet();
      expect(mautIds.intersection(deathIds), isNotEmpty);
      expect(maut.total, greaterThan(6));
    });
  });

  group('Putaran 80 — bold terjemahan + kata Arab & tipografi Amiri', () {
    Future<void> pumpSearch(
      WidgetTester tester,
      QuranCorpusRepository repo,
      ThemeData theme,
      String query,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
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
        () => Future<void>.delayed(const Duration(milliseconds: 80)),
      );
      await tester.pump();
      await tester.enterText(find.byType(TextField).first, query);
      await tester.pump(const Duration(milliseconds: 350));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 120)),
      );
      await tester.pump();
      await tester.pump();
    }

    for (final MapEntry<String, ThemeData> themeEntry in <String, ThemeData>{
      'Sunlit Sand': QFlowTheme.light,
      'Basalt Night': QFlowTheme.dark,
    }.entries) {
      testWidgets(
        'tema ${themeEntry.key}: kata terjemahan & kata Arab ditebalkan dengan Amiri',
        (WidgetTester tester) async {
          final QuranCorpusRepository repo =
              await tester.runAsync(buildCorpus) as QuranCorpusRepository;
          // `Heaven` menguji padanan lintas bahasa pada terjemahan, `Maut`
          // menjamin jangkar Arab (`الموت`/`موت`) muncul di halaman hasil.
          for (final String query in <String>['Heaven', 'Maut']) {
            await pumpSearch(tester, repo, themeEntry.value, query);
            expect(find.text('Buka Ayat →'), findsWidgets);
            await _expectHighlights(tester, requireArabic: query == 'Maut');
          }
        },
      );
    }
  });

  group('Putaran 80 — tombol Setelan responsif di layar sempit', () {
    testWidgets('Setelan dapat dibuka dari semua tab pada 360px & teks 1.4x', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(360, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.4)),
          child: MaterialApp(
            theme: QFlowTheme.light,
            home: const MainScaffold(db: null),
          ),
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
        await tester.pump(const Duration(milliseconds: 240));

        final Finder settings = find.byKey(
          const ValueKey<String>('main-settings-shortcut'),
        );
        expect(settings, findsOneWidget);
        final Rect rect = tester.getRect(settings);
        expect(rect.right, lessThanOrEqualTo(360));
        expect(rect.width, greaterThanOrEqualTo(40));

        await tester.tap(settings);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 240));
        expect(find.text('APPEARANCE'), findsOneWidget);
      }
    });
  });

  group('Putaran 80 — auto-advance murottal & Stop', () {
    testWidgets('ayat 1 selesai otomatis lanjut ke ayat 2, Stop kembali idle', (
      WidgetTester tester,
    ) async {
      final QuranCorpusRepository repo =
          await tester.runAsync(buildCorpus) as QuranCorpusRepository;
      final _AdvancePlayer player = _AdvancePlayer();
      final QariAudioService audio = QariAudioService(
        localStore: _FakeStore(),
        playerFactory: () => player,
      );
      addTearDown(audio.dispose);

      await tester.pumpWidget(
        MaterialApp(
          theme: QFlowTheme.light,
          home: QuranMushafPage(
            db: null,
            corpus: repo,
            settings: const SettingsModel(),
            audioService: audio,
            initialSurah: 1,
          ),
        ),
      );
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await tester.pump();

      await tester.tap(find.byKey(const ValueKey<String>('mushaf-seal-1')));
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 80)),
      );
      await tester.pump();
      expect(player.playCalls, 1);

      await tester.runAsync(player.finish);
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 120)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));

      expect(audio.state.verseId, '1:2');
      expect(audio.state.status, QariAudioStatus.playing);
      expect(player.playCalls, 2);

      await tester.tap(find.byKey(const ValueKey<String>('mushaf-audio-stop')));
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 60)),
      );
      expect(audio.state.status, QariAudioStatus.idle);
    });

    testWidgets('error pemutaran tidak auto-advance dan tidak nyangkut', (
      WidgetTester tester,
    ) async {
      final QuranCorpusRepository repo =
          await tester.runAsync(buildCorpus) as QuranCorpusRepository;
      final _AdvancePlayer player = _AdvancePlayer();
      final QariAudioService audio = QariAudioService(
        localStore: _FakeStore(),
        playerFactory: () => player,
      );
      addTearDown(audio.dispose);

      await tester.pumpWidget(
        MaterialApp(
          theme: QFlowTheme.dark,
          home: QuranMushafPage(
            db: null,
            corpus: repo,
            settings: const SettingsModel(),
            audioService: audio,
            initialSurah: 1,
          ),
        ),
      );
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await tester.pump();

      await tester.tap(find.byKey(const ValueKey<String>('mushaf-seal-1')));
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 80)),
      );
      await tester.pump();
      expect(audio.state.status, QariAudioStatus.playing);

      await tester.runAsync(player.fail);
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 120)),
      );
      await tester.pump();

      expect(audio.state.status, QariAudioStatus.error);
      expect(audio.state.verseId, '1:1');
      expect(player.playCalls, 1);
      expect(tester.takeException(), isNull);
    });
  });

  group('Putaran 80 — lokalisasi id & istilah FSRS', () {
    test(
      'string id tidak menyisakan istilah mentah FSRS / empty-state Inggris',
      () {
        const QFlowL10n id = QFlowL10n('id');
        expect(id.statsTabs, <String>[
          'Ringkasan',
          'Belajar',
          'Retensi',
          'Faktor Kemudahan',
          'Rentetan',
        ]);
        expect(id.statsEmptyMessage.contains('No review data'), isFalse);
        expect(id.statsErrorMessage.contains('Failed'), isFalse);
        expect(id.statsRetentionTitle.contains('Retention Rate'), isFalse);
        expect(id.statsForecastTitle.contains('Forecast'), isFalse);
        expect(id.statsCurrentStreak.contains('Streak'), isFalse);
        expect(id.homeEmptyDecks.contains('No decks yet'), isFalse);
        expect(id.homeEmptyDecks, startsWith('Belum ada dek'));
        expect(id.titleReview.contains('FSRS'), isFalse);
        expect(id.metricFsrsQueue.contains('FSRS'), isFalse);
        expect(id.settingsFsrsTitle.contains('FSRS'), isFalse);
        expect(id.settingsFsrsTitle, 'Jadwal Ulang');
        expect(id.tutorialSlide2Body.contains('FSRS'), isFalse);
      },
    );

    testWidgets('StatsScreen id menampilkan label Indonesia tanpa "Overview"', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: QFlowTheme.light,
          home: QFlowL10nScope(
            languageCode: 'id',
            child: const StatsScreen(db: null, allowEmptyWhenNoDb: true),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Ringkasan'), findsOneWidget);
      expect(find.text('Faktor Kemudahan'), findsOneWidget);
      expect(find.text('Overview'), findsNothing);
      expect(find.textContaining('No review data'), findsNothing);
      expect(
        find.text(
          'Belum ada data ulasan. Mulai belajar untuk melihat progres Anda.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('UI Mushaf tidak menampilkan istilah mentah "FSRS"', (
      WidgetTester tester,
    ) async {
      final QuranCorpusRepository repo =
          await tester.runAsync(buildCorpus) as QuranCorpusRepository;
      await tester.pumpWidget(
        MaterialApp(
          theme: QFlowTheme.light,
          home: QFlowL10nScope(
            languageCode: 'id',
            child: QuranMushafPage(
              db: null,
              corpus: repo,
              settings: const SettingsModel(),
              initialSurah: 1,
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 120)),
      );
      await tester.pump();

      for (final Text text in tester.widgetList<Text>(find.byType(Text))) {
        expect(text.data ?? '', isNot(contains('FSRS')));
      }
      for (final RichText rich in tester.widgetList<RichText>(
        find.byType(RichText),
      )) {
        expect(rich.text.toPlainText(), isNot(contains('FSRS')));
      }
    });
  });
}
