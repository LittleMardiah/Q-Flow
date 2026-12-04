import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/audio/qari_audio_catalog.dart';
import 'package:q_flow/data/audio/qari_audio_player.dart';
import 'package:q_flow/data/audio/qari_audio_service.dart';
import 'package:q_flow/data/audio/qari_local_audio_store.dart';
import 'package:q_flow/data/repositories/backup_repository_impl.dart';
import 'package:q_flow/data/repositories/quran_corpus_repository.dart';
import 'package:q_flow/data/repositories/settings_repository_impl.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/domain/entities/settings_model.dart';
import 'package:q_flow/presentation/pages/quran_mushaf_page.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:q_flow/presentation/widgets/main_scaffold.dart';
import 'package:q_flow/presentation/widgets/quran_study_widgets.dart';
import 'package:sqflite/sqflite.dart';

import '../widget/db_test_utils.dart';

class _FakeQariPlayer implements QariAudioPlayer {
  final StreamController<void> _completed = StreamController<void>.broadcast();
  final StreamController<Object> _errors = StreamController<Object>.broadcast();
  int playCalls = 0;
  int stopCalls = 0;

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

class _FakeLocalAudioStore implements QariLocalAudioStore {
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

/// E2E Model 6 — sinkronisasi real-time antar-tab (Settings -> Home & Mushaf),
/// Qari Audio Island + TickerMode auto-stop, granular 10-law Tajwid muting &
/// spotlight, serta Backup & Restore atomik preferensi Model 6.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'Mushaf Audio Island memutar Qari dari segel ﴿١﴾ dan berhenti otomatis saat TickerMode nonaktif',
    (WidgetTester tester) async {
      final Database db = await openTestDbAsync(tester);
      addTearDown(db.close);
      final QuranCorpusRepository corpus = QuranCorpusRepository(db: db);
      await tester.runAsync(corpus.initialize);

      final _FakeQariPlayer player = _FakeQariPlayer();
      final QariAudioService audio = QariAudioService(
        localStore: _FakeLocalAudioStore(),
        playerFactory: () => player,
      );
      addTearDown(audio.dispose);

      final ValueNotifier<bool> tabVisible = ValueNotifier<bool>(true);
      addTearDown(tabVisible.dispose);

      await tester.pumpWidget(
        MaterialApp(
          theme: QFlowTheme.light,
          home: ValueListenableBuilder<bool>(
            valueListenable: tabVisible,
            builder: (BuildContext context, bool visible, Widget? child) {
              return TickerMode(enabled: visible, child: child!);
            },
            child: QuranMushafPage(
              db: db,
              settings: const SettingsModel(),
              corpus: corpus,
              audioService: audio,
              initialSurah: 1,
            ),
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

      // Ketuk segel ayat 1 -> Audio Island tampil.
      await tester.tap(find.byKey(const ValueKey<String>('mushaf-seal-1')));
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump();

      expect(player.playCalls, 1);
      expect(
        find.byKey(const ValueKey<String>('mushaf-audio-island')),
        findsOneWidget,
      );
      expect(find.textContaining('Mishary Rashid Alafasy'), findsWidgets);

      // Pindah tab (TickerMode=false) -> audio wajib berhenti otomatis.
      tabVisible.value = false;
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump();

      expect(player.stopCalls, greaterThanOrEqualTo(1));
      expect(audio.state.status, QariAudioStatus.idle);
      expect(
        find.byKey(const ValueKey<String>('mushaf-audio-island')),
        findsNothing,
      );
    },
  );

  testWidgets(
    'Mematikan satu hukum Tajwid menghilangkan warna & ketuk penjelasan secara real-time',
    (WidgetTester tester) async {
      const QuranVerse verse = QuranVerse(
        id: '67:3',
        surah: 'Al-Mulk',
        ayah: 3,
        juz: 29,
        arabic: 'سَبْعَ مِن تَفَٰوُتٍ',
        translation: 'Tujuh langit tanpa ketidakseimbangan.',
        tajwidMarkup:
            'سَ[qalqalah]بْ[/qalqalah]عَ مِ[ikhfa]ن تَ[/ikhfa]فَٰوُتٍ',
      );

      final ValueNotifier<Set<TajwidRule>> muted =
          ValueNotifier<Set<TajwidRule>>(const <TajwidRule>{});
      addTearDown(muted.dispose);

      await tester.pumpWidget(
        MaterialApp(
          theme: QFlowTheme.light,
          home: Scaffold(
            body: ValueListenableBuilder<Set<TajwidRule>>(
              valueListenable: muted,
              builder: (_, Set<TajwidRule> mutedRules, _) => QuranArabicText(
                verse: verse,
                showTajwid: true,
                fontSize: 30,
                mutedRules: mutedRules,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      List<TextSpan> spans() {
        final RichText rich = tester.widget<RichText>(find.byType(RichText));
        final List<TextSpan> leaves = <TextSpan>[];
        void collect(InlineSpan span) {
          if (span is TextSpan) {
            if (span.children == null || span.children!.isEmpty) {
              leaves.add(span);
            } else {
              for (final InlineSpan child in span.children!) {
                collect(child);
              }
            }
          }
        }

        collect(rich.text);
        return leaves;
      }

      // Awal: Qalqalah & Ikhfa keduanya berwarna & punya recognizer.
      expect(spans()[1].recognizer, isNotNull);
      expect(spans()[3].recognizer, isNotNull);
      final Color baseColor = spans()[0].style!.color!;
      expect(spans()[1].style!.color, isNot(baseColor));
      expect(spans()[3].style!.color, isNot(baseColor));

      // Matikan Ikhfa saja -> Ikhfa kembali netral & tanpa recognizer;
      // Qalqalah tetap berwarna & dapat diketuk.
      muted.value = TajwidLawRules.mutedFor(const <String, bool>{
        'ikhfa': false,
        'qalqalah': true,
      });
      await tester.pump();

      expect(spans()[1].recognizer, isNotNull);
      expect(spans()[1].style!.color, isNot(baseColor));
      expect(spans()[3].recognizer, isNull);
      expect(spans()[3].style!.color, baseColor);
    },
  );

  testWidgets(
    'MainScaffold memuat preferensi Model 6 persisten saat startup (Qari & 10 hukum Tajwid)',
    (WidgetTester tester) async {
      final Database db = await openTestDbAsync(tester);
      addTearDown(db.close);

      await tester.runAsync(() async {
        final SettingsRepositoryImpl repo = SettingsRepositoryImpl(db);
        await repo.updateSetting(
          SettingsRepositoryImpl.defaultUserId,
          'qariId',
          'qari-maher',
        );
        await repo.updateSetting(
          SettingsRepositoryImpl.defaultUserId,
          'tajwidLawToggles',
          <String, bool>{
            ...const SettingsModel().tajwidLawToggles,
            'ikhfa': false,
            'qalqalah': false,
          },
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

      expect(find.text('8/10'), findsWidgets);
      expect(find.textContaining('Maher Al Muaiqly'), findsWidgets);
    },
  );

  test(
    'Backup & Restore JSON mempertahankan preferensi Model 6 secara atomik',
    () async {
      final Database sourceDb = await openTestDatabase();
      final Database targetDb = await openTestDatabase();
      addTearDown(() async {
        await sourceDb.close();
        await targetDb.close();
      });

      final SettingsRepositoryImpl sourceRepo = SettingsRepositoryImpl(
        sourceDb,
      );
      await sourceRepo.updateSetting(
        SettingsRepositoryImpl.defaultUserId,
        'qariId',
        'qari-maher',
      );
      await sourceRepo.updateSetting(
        SettingsRepositoryImpl.defaultUserId,
        'model6ThemeMode',
        'dark',
      );
      await sourceRepo.updateSetting(
        SettingsRepositoryImpl.defaultUserId,
        'arabicFontSize',
        36.0,
      );
      await sourceRepo.updateSetting(
        SettingsRepositoryImpl.defaultUserId,
        'tajwidLawToggles',
        <String, bool>{
          ...const SettingsModel().tajwidLawToggles,
          'ikhfa': false,
          'iqlab': false,
        },
      );

      final String snapshot = await BackupRepositoryImpl(sourceDb)
          .exportBackupJson();
      await BackupRepositoryImpl(targetDb).restoreFromJson(snapshot);

      final SettingsModel restored = await SettingsRepositoryImpl(targetDb)
          .getSettings(SettingsRepositoryImpl.defaultUserId);
      expect(restored.qariId, 'qari-maher');
      expect(restored.model6ThemeMode, 'dark');
      expect(restored.arabicFontSize, 36.0);
      expect(restored.tajwidLawToggles['ikhfa'], isFalse);
      expect(restored.tajwidLawToggles['iqlab'], isFalse);
      expect(restored.tajwidLawToggles['qalqalah'], isTrue);
    },
  );
}
