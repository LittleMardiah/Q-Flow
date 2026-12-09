import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/audio/qari_audio_catalog.dart';
import 'package:q_flow/data/audio/qari_audio_player.dart';
import 'package:q_flow/data/audio/qari_audio_service.dart';
import 'package:q_flow/data/audio/qari_local_audio_store.dart';
import 'package:q_flow/data/audio/surah_download_manager.dart';
import 'package:q_flow/data/repositories/quran_corpus_repository.dart';
import 'package:q_flow/data/repositories/settings_repository_impl.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/domain/entities/settings_model.dart';
import 'package:q_flow/presentation/pages/quran_mushaf_page.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:q_flow/presentation/widgets/main_scaffold.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../widget/db_test_utils.dart';

/// E2E Putaran 88 di atas database + korpus nyata:
/// unduhan surah per Qari lalu pemutaran lokal, preferensi penyembunyian
/// kontrol, serta navigasi rail + kolom baca terbatas di layar lebar.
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

  Future<void> wait(WidgetTester tester, int ms) async {
    await tester.runAsync(
      () => Future<void>.delayed(Duration(milliseconds: ms)),
    );
    // Pump dengan durasi agar animasi sheet/dialog ikut maju, bukan hanya
    // menyelesaikan microtask.
    await tester.pump(const Duration(milliseconds: 120));
  }

  Future<void> waitFor(WidgetTester tester, Finder finder) async {
    final DateTime deadline = DateTime.now().add(const Duration(seconds: 20));
    while (DateTime.now().isBefore(deadline)) {
      await wait(tester, 120);
      if (finder.evaluate().isNotEmpty) {
        return;
      }
    }
    throw TestFailure('Timed out waiting for $finder');
  }

  testWidgets('Unduh Surah dari Play lalu diputar dari berkas lokal', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(430, 950);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final _FakeDownloadStore store = _FakeDownloadStore();
    final SurahDownloadManager downloads = SurahDownloadManager(
      store: store,
      fetch: (Uri uri) async => <int>[5, 5, 5],
    );
    addTearDown(downloads.dispose);
    final QariAudioService audio = QariAudioService(
      localStore: _ManagerStore(downloads),
      resolveAsset: ({
        required String qariId,
        required String verseKey,
      }) async => null,
      resolveStreamUrls: ({
        required String qariId,
        required QuranVerse verse,
      }) => <String>['https://cdn.example/${verse.ayah}.mp3'],
      playerFactory: _FakePlayer.new,
    );
    addTearDown(audio.dispose);

    await pumpRealAsync(
      tester,
      MaterialApp(
        theme: QFlowTheme.light,
        home: QuranMushafPage(
          key: UniqueKey(),
          db: db,
          corpus: corpus,
          settings: const SettingsModel(showTranslation: false),
          downloadManager: downloads,
          initialSurah: 1,
          initialAyah: 1,
          audioService: audio,
        ),
      ),
    );
    await waitFor(
      tester,
      find.byKey(const ValueKey<String>('mushaf-verse-surface-1:1')),
    );

    await tester.tap(find.byKey(const ValueKey<String>('mushaf-seal-1')));
    await waitFor(
      tester,
      find.byKey(const ValueKey<String>('mushaf-offline-choice')),
    );
    await wait(tester, 400);
    expect(find.text('Unduh Surah'), findsOneWidget);
    expect(find.text('Putar Online'), findsOneWidget);

    await tester.tap(
      find.byKey(const ValueKey<String>('mushaf-download-surah')),
    );
    final DateTime deadline = DateTime.now().add(const Duration(seconds: 20));
    while (store.files.length < 7 && DateTime.now().isBefore(deadline)) {
      await wait(tester, 100);
    }
    while (audio.state.status != QariAudioStatus.playing &&
        DateTime.now().isBefore(deadline)) {
      await wait(tester, 100);
    }
    expect(store.files.length, 7);
    expect(audio.state.status, QariAudioStatus.playing);
    expect(
      downloads.isSurahDownloaded('qari-alafasy', 1, totalAyahs: 7),
      isTrue,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'layar lebar: rail, kolom baca <=680, kontrol A-/A+ tersembunyi',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await realAsync<void>(
        tester,
        () => SettingsRepositoryImpl(db).updateSetting(
          SettingsRepositoryImpl.defaultUserId,
          'hideArabicFontControls',
          true,
        ),
      );
      await realAsync<void>(
        tester,
        () => SettingsRepositoryImpl(db).updateSetting(
          SettingsRepositoryImpl.defaultUserId,
          'hideSecondaryShortcuts',
          true,
        ),
      );

      await pumpRealAsync(tester, MaterialApp(home: MainScaffold(db: db)));
      await waitFor(tester, find.byType(NavigationRail));
      expect(find.byType(BottomNavigationBar), findsNothing);
      expect(
        find.byKey(const ValueKey<String>('main-ayn-minus')),
        findsNothing,
      );
      expect(find.byKey(const ValueKey<String>('main-ayn-plus')), findsNothing);

      await tester.tap(find.byKey(const ValueKey<String>('main-nav-quran')));
      await waitFor(
        tester,
        find.byKey(const ValueKey<String>('mushaf-verse-surface-1:1')),
      );
      final Finder column = find.byKey(
        const ValueKey<String>('mushaf-reading-column'),
      );
      expect(column, findsOneWidget);
      expect(tester.getSize(column).width, lessThanOrEqualTo(680));
      expect(
        find.byKey(const ValueKey<String>('mushaf-session-summary')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey<String>('mushaf-bookmark-jump')),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    },
  );
}

class _ManagerStore implements QariLocalAudioStore {
  _ManagerStore(this.manager);

  final SurahDownloadManager manager;

  @override
  Future<String?> findExisting({
    required String qariId,
    required int? surahNumber,
    required String surahName,
    required int ayah,
  }) async {
    if (surahNumber == null) {
      return null;
    }
    return manager.localPathFor(qariId, surahNumber, ayah);
  }

  @override
  Future<String?> cacheAsset(
    QariAudioAsset asset, {
    required String qariId,
    required int? surahNumber,
    required String surahName,
    required int ayah,
  }) async => null;
}

class _FakeDownloadStore implements SurahDownloadStore {
  final Map<String, DownloadedAyahFile> files = <String, DownloadedAyahFile>{};

  @override
  bool get supported => true;

  @override
  Future<List<DownloadedAyahFile>> scan() async =>
      files.values.toList(growable: false);

  @override
  Future<DownloadedAyahFile> saveAyah({
    required String qariId,
    required int surahNumber,
    required int ayah,
    required List<int> bytes,
    required String extension,
  }) async {
    final DownloadedAyahFile file = DownloadedAyahFile(
      qariId: qariId,
      surahNumber: surahNumber,
      ayah: ayah,
      bytes: bytes.length,
      path: '/fake/$qariId/${surahNumber}_$ayah$extension',
    );
    files['$qariId|$surahNumber|$ayah'] = file;
    return file;
  }

  @override
  Future<void> deleteSurah(String qariId, int surahNumber) async {
    files.removeWhere(
      (String key, DownloadedAyahFile file) =>
          file.qariId == qariId && file.surahNumber == surahNumber,
    );
  }

  @override
  Future<void> deleteQari(String qariId) async {
    files.removeWhere(
      (String key, DownloadedAyahFile file) => file.qariId == qariId,
    );
  }
}

class _FakePlayer implements QariAudioPlayer {
  final StreamController<void> completedController =
      StreamController<void>.broadcast();
  final StreamController<Object> errorController =
      StreamController<Object>.broadcast();
  final List<String> loadedPaths = <String>[];
  bool disposed = false;

  @override
  Stream<void> get completed => completedController.stream;

  @override
  Stream<Object> get errors => errorController.stream;

  @override
  Future<void> setFilePath(String path) async {
    loadedPaths.add(path);
  }

  @override
  Future<void> play() async {}

  @override
  Future<void> pause() async {}

  @override
  Future<void> stop() async {}

  @override
  Future<void> dispose() async {
    if (disposed) {
      return;
    }
    disposed = true;
    await completedController.close();
    await errorController.close();
  }
}
