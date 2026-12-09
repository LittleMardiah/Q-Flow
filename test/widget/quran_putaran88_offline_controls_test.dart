import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/audio/qari_audio_catalog.dart';
import 'package:q_flow/data/audio/qari_audio_player.dart';
import 'package:q_flow/data/audio/qari_audio_service.dart';
import 'package:q_flow/data/audio/qari_local_audio_store.dart';
import 'package:q_flow/data/audio/surah_download_manager.dart';
import 'package:q_flow/data/repositories/quran_corpus_repository.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/domain/entities/settings_model.dart';
import 'package:q_flow/presentation/pages/quran_mushaf_page.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite/sqflite.dart';

import 'db_test_utils.dart';

/// Putaran 88 — dialog Unduh Surah / Putar Online, pemutaran dari unduhan
/// lokal, progres + batal, penyembunyian kontrol Mushaf, dan kolom baca lebar.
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

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 250)),
    );
    for (int i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  Future<void> waitUntil(
    WidgetTester tester,
    bool Function() condition, {
    int attempts = 80,
  }) async {
    for (int i = 0; i < attempts; i++) {
      if (condition()) {
        return;
      }
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 16));
    }
  }

  Future<(QariAudioService, List<_FakePlayer>)> pumpMushaf(
    WidgetTester tester, {
    required SurahDownloadManager manager,
    ValueNotifier<SettingsModel>? live,
    QariLocalAudioStore? localStore,
    double width = 430,
    double height = 950,
  }) async {
    tester.view.physicalSize = Size(width, height);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    final List<_FakePlayer> players = <_FakePlayer>[];
    final QariAudioService audio = QariAudioService(
      localStore: localStore ?? _ManagerStore(manager),
      resolveAsset: ({
        required String qariId,
        required String verseKey,
      }) async => null,
      resolveStreamUrls: ({
        required String qariId,
        required QuranVerse verse,
      }) => <String>['https://cdn.example/${verse.ayah}.mp3'],
      playerFactory: () {
        final _FakePlayer player = _FakePlayer();
        players.add(player);
        return player;
      },
    );
    addTearDown(audio.dispose);
    addTearDown(manager.dispose);
    final SettingsModel settings =
        live?.value ?? const SettingsModel(showTranslation: false);
    await tester.pumpWidget(
      MaterialApp(
        theme: QFlowTheme.light,
        home: QuranMushafPage(
          key: UniqueKey(),
          db: db,
          corpus: corpus,
          settings: settings,
          settingsListenable: live,
          downloadManager: manager,
          initialSurah: 1,
          initialAyah: 1,
          audioService: audio,
        ),
      ),
    );
    await settle(tester);
    return (audio, players);
  }

  testWidgets('belum terunduh: pilih Putar Online = streaming tanpa unduh', (
    WidgetTester tester,
  ) async {
    final _FakeDownloadStore store = _FakeDownloadStore();
    final SurahDownloadManager manager = SurahDownloadManager(
      store: store,
      fetch: (Uri uri) async => <int>[1, 2, 3],
    );
    final (QariAudioService audio, List<_FakePlayer> players) =
        await pumpMushaf(tester, manager: manager);

    await tester.tap(find.byKey(const ValueKey<String>('mushaf-seal-1')));
    await settle(tester);
    expect(
      find.byKey(const ValueKey<String>('mushaf-offline-choice')),
      findsOneWidget,
    );
    expect(find.text('Unduh Surah'), findsOneWidget);
    expect(find.text('Putar Online'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('mushaf-play-online')));
    await settle(tester);

    expect(store.files, isEmpty);
    expect(audio.state.status, QariAudioStatus.playing);
    expect(players.first.loadedPaths.single, startsWith('https://'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Unduh Surah: progres selesai lalu ayat target diputar lokal', (
    WidgetTester tester,
  ) async {
    final _FakeDownloadStore store = _FakeDownloadStore();
    final SurahDownloadManager manager = SurahDownloadManager(
      store: store,
      fetch: (Uri uri) async => <int>[7, 7, 7],
    );
    final (QariAudioService audio, List<_FakePlayer> players) =
        await pumpMushaf(tester, manager: manager);

    await tester.tap(find.byKey(const ValueKey<String>('mushaf-seal-1')));
    await settle(tester);
    await tester.tap(
      find.byKey(const ValueKey<String>('mushaf-download-surah')),
    );
    await tester.pump();
    expect(
      find.byKey(const ValueKey<String>('mushaf-download-progress')),
      findsOneWidget,
    );

    await waitUntil(tester, () => store.files.length >= 7);
    await settle(tester);
    expect(store.files.length, 7);
    expect(audio.state.status, QariAudioStatus.playing);
    expect(players.first.loadedPaths.single, contains('/fake/qari-alafasy/'));
    expect(manager.isSurahDownloaded('qari-alafasy', 1, totalAyahs: 7), isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('batal unduhan menyimpan ayat selesai dan tidak memutar', (
    WidgetTester tester,
  ) async {
    final _FakeDownloadStore store = _FakeDownloadStore();
    final Completer<List<int>> hold = Completer<List<int>>();
    int fetches = 0;
    final SurahDownloadManager manager = SurahDownloadManager(
      store: store,
      fetch: (Uri uri) {
        fetches++;
        // Ayat pertama selesai disimpan; ayat kedua menahan unduhan.
        if (fetches == 2) {
          return hold.future;
        }
        return Future<List<int>>.value(<int>[1, 2]);
      },
    );
    final (QariAudioService audio, _) = await pumpMushaf(
      tester,
      manager: manager,
    );

    await tester.tap(find.byKey(const ValueKey<String>('mushaf-seal-1')));
    await settle(tester);
    await tester.tap(
      find.byKey(const ValueKey<String>('mushaf-download-surah')),
    );
    await tester.pump();
    await waitUntil(tester, () => store.files.isNotEmpty);
    await tester.tap(
      find.byKey(const ValueKey<String>('mushaf-download-cancel')),
    );
    hold.complete(<int>[1, 2]);
    await settle(tester);

    expect(store.files.length, 1);
    expect(audio.state.status, QariAudioStatus.idle);
    expect(find.textContaining('dibatalkan'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('surah sudah terunduh: Play langsung tanpa dialog', (
    WidgetTester tester,
  ) async {
    final _FakeDownloadStore store = _FakeDownloadStore();
    final SurahDownloadManager manager = SurahDownloadManager(
      store: store,
      fetch: (Uri uri) async => <int>[1],
    );
    await manager.loadIndex();
    await manager
        .downloadSurah(
          qariId: 'qari-alafasy',
          surahNumber: 1,
          ayahs: <int>[1, 2, 3, 4, 5, 6, 7],
          urlFor: (int ayah) => 'https://cdn.example/001_$ayah.mp3',
          totalAyahs: 7,
        )
        .done;
    final (QariAudioService audio, List<_FakePlayer> players) =
        await pumpMushaf(tester, manager: manager);

    await tester.tap(find.byKey(const ValueKey<String>('mushaf-seal-1')));
    await settle(tester);

    expect(
      find.byKey(const ValueKey<String>('mushaf-offline-choice')),
      findsNothing,
    );
    expect(audio.state.status, QariAudioStatus.playing);
    expect(players.first.loadedPaths.single, contains('/fake/qari-alafasy/'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('sakelar Setelan menyembunyikan kontrol Mushaf tanpa menghapus', (
    WidgetTester tester,
  ) async {
    final ValueNotifier<SettingsModel> live = ValueNotifier<SettingsModel>(
      const SettingsModel(showTranslation: false),
    );
    addTearDown(live.dispose);
    await pumpMushaf(
      tester,
      manager: SurahDownloadManager(
        store: _FakeDownloadStore(),
        fetch: (Uri uri) async => <int>[1],
      ),
      live: live,
    );

    Finder key(String value) => find.byKey(ValueKey<String>(value));
    expect(key('mushaf-session-summary'), findsOneWidget);
    expect(key('mushaf-bookmark-jump'), findsOneWidget);
    expect(key('mushaf-quick-jump'), findsOneWidget);
    expect(key('mushaf-tajwid-toggle'), findsOneWidget);

    live.value = live.value.copyWith(hideSecondaryShortcuts: true);
    await settle(tester);
    expect(key('mushaf-session-summary'), findsNothing);
    expect(key('mushaf-bookmark-jump'), findsNothing);
    // Kontrol lain tetap utuh (fungsionalitas tidak dihapus).
    expect(key('mushaf-quick-jump'), findsOneWidget);
    expect(key('mushaf-tajwid-toggle'), findsOneWidget);

    live.value = live.value.copyWith(calmMushafMode: true);
    await settle(tester);
    expect(key('mushaf-quick-jump'), findsNothing);
    expect(key('mushaf-tajwid-toggle'), findsNothing);
    expect(key('mushaf-zen-toggle'), findsNothing);
    expect(key('mushaf-surah-picker'), findsOneWidget);
    expect(key('mushaf-reading-column'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('kolom baca dibatasi <=680 dp di layar lebar', (
    WidgetTester tester,
  ) async {
    await pumpMushaf(
      tester,
      manager: SurahDownloadManager(
        store: _FakeDownloadStore(),
        fetch: (Uri uri) async => <int>[1],
      ),
      width: 1280,
      height: 900,
    );
    final Finder column = find.byKey(
      const ValueKey<String>('mushaf-reading-column'),
    );
    expect(column, findsOneWidget);
    expect(tester.getSize(column).width, lessThanOrEqualTo(680));
    expect(tester.takeException(), isNull);
  });
}

/// Store audio yang mengikuti indeks unduhan (mensimulasikan berkas lokal).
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
