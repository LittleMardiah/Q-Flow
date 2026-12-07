import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/audio/qari_audio_catalog.dart';
import 'package:q_flow/data/audio/qari_audio_player.dart';
import 'package:q_flow/data/audio/qari_audio_service.dart';
import 'package:q_flow/data/audio/qari_local_audio_store.dart';
import 'package:q_flow/data/repositories/quran_corpus_repository.dart';
import 'package:q_flow/domain/entities/settings_model.dart';
import 'package:q_flow/presentation/pages/quran_mushaf_page.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite/sqflite.dart';

import 'db_test_utils.dart';

/// Widget test Putaran 84 — kenyamanan menyimak di `QuranMushafPage`:
/// auto-scroll Center Focus, sorotan ayat aktif, padding aman di atas mini
/// player, serta lanjut otomatis ke ayat 1 surah berikutnya (dan batas aman
/// akhir surah 114).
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
      () => Future<void>.delayed(const Duration(milliseconds: 450)),
    );
    for (int i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  Future<QariAudioService> pumpMushaf(
    WidgetTester tester, {
    required List<_FakePlayer> players,
    int surah = 1,
    int ayah = 1,
  }) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    final QariAudioService service = QariAudioService(
      localStore: _FakeStore(),
      resolveAsset: ({
        required String qariId,
        required String verseKey,
      }) async => null,
      playerFactory: () {
        final _FakePlayer player = _FakePlayer();
        players.add(player);
        return player;
      },
    );
    addTearDown(service.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: QFlowTheme.light,
        home: QuranMushafPage(
          // Key unik agar pump kedua membangun State baru, bukan memakai ulang
          // state surah/ayat dari pump sebelumnya.
          key: UniqueKey(),
          db: db,
          corpus: corpus,
          settings: const SettingsModel(showTranslation: false),
          initialSurah: surah,
          initialAyah: ayah,
          audioService: service,
        ),
      ),
    );
    await settle(tester);
    return service;
  }

  Rect verseRect(WidgetTester tester, String id) {
    return tester.getRect(
      find.byKey(ValueKey<String>('mushaf-verse-surface-$id')),
    );
  }

  Rect flowRect(WidgetTester tester) {
    return tester.getRect(find.byKey(const ValueKey<String>('mushaf-flow')));
  }

  EdgeInsets flowPadding(WidgetTester tester) {
    final ListView flow = tester.widget<ListView>(
      find.byKey(const ValueKey<String>('mushaf-flow')),
    );
    return flow.padding! as EdgeInsets;
  }

  BoxDecoration? surfaceDecoration(WidgetTester tester, String id) {
    final Container surface = tester.widget<Container>(
      find.byKey(ValueKey<String>('mushaf-verse-surface-$id')),
    );
    return surface.decoration as BoxDecoration?;
  }

  testWidgets(
    'ayat aktif digulir ke tengah viewport, disorot, dan daftar punya ruang aman',
    (WidgetTester tester) async {
      final List<_FakePlayer> players = <_FakePlayer>[];
      final QariAudioService service = await pumpMushaf(
        tester,
        players: players,
        surah: 2,
      );

      // Center Focus lewat lompat eksplisit ke ayat 60.
      await tester.tap(find.byKey(const ValueKey<String>('mushaf-quick-jump')));
      await settle(tester);
      await tester.enterText(
        find.byKey(const ValueKey<String>('mushaf-quick-jump-input')),
        '2:60',
      );
      await tester.pump();
      await tester.tap(
        find.byKey(const ValueKey<String>('mushaf-quick-jump-direct')),
      );
      await settle(tester);
      await settle(tester);

      final Rect viewport = flowRect(tester);
      final Rect centered = verseRect(tester, '2:60');
      expect(
        viewport.contains(centered.center),
        isTrue,
        reason: 'ayat aktif harus terlihat di viewport',
      );
      expect(
        (centered.center.dy - viewport.center.dy).abs(),
        lessThan(80),
        reason: 'ayat aktif harus berada di sekitar tengah viewport',
      );

      // Ayat aktif disorot; tetangganya tidak.
      final BoxDecoration activeDecoration = surfaceDecoration(tester, '2:60')!;
      expect(activeDecoration.color, isNotNull);
      expect(activeDecoration.border, isNotNull);

      // Mini player belum aktif: padding bawah normal (28).
      expect(flowPadding(tester), const EdgeInsets.only(bottom: 28));

      // Mulai memutar ayat 60.
      await tester.tap(find.byKey(const ValueKey<String>('mushaf-seal-60')));
      await settle(tester);
      expect(service.state.status, QariAudioStatus.playing);
      expect(service.state.verseId, '2:60');
      expect(
        find.byKey(const ValueKey<String>('mushaf-now-playing-2:60')),
        findsOneWidget,
      );

      // Mini player aktif: padding bawah naik agar ayat terakhir tidak
      // tertutup kontrol pemutar.
      expect(flowPadding(tester).bottom, greaterThanOrEqualTo(100));

      // Selesai ayat 60 -> otomatis ke ayat 61 dan Center Focus mengikuti.
      players.first.completedController.add(null);
      await settle(tester);
      expect(service.state.verseId, '2:61');
      expect(service.state.status, QariAudioStatus.playing);

      final Rect viewportAfter = flowRect(tester);
      final Rect next = verseRect(tester, '2:61');
      expect(
        (next.center.dy - viewportAfter.center.dy).abs(),
        lessThan(90),
        reason: 'auto-scroll harus mengikuti ayat 61 ke tengah',
      );
      expect(surfaceDecoration(tester, '2:61')?.border, isNotNull);
      expect(
        find.byKey(const ValueKey<String>('mushaf-now-playing-2:60')),
        findsNothing,
      );

      // Gulir manual tidak melempar exception dan tidak direbut auto-scroll.
      await tester.drag(
        find.byKey(const ValueKey<String>('mushaf-flow')),
        const Offset(0, -220),
      );
      await tester.pump(const Duration(milliseconds: 300));
      // Biarkan jendela tahan-gulir-manual (700 ms) selesai agar tidak ada
      // Timer tertinggal di akhir test.
      await tester.pump(const Duration(milliseconds: 800));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'akhir surah otomatis memutar ayat 1 surah berikutnya, berhenti rapi di 114',
    (WidgetTester tester) async {
      final List<_FakePlayer> players = <_FakePlayer>[];
      final QariAudioService service = await pumpMushaf(
        tester,
        players: players,
        surah: 1,
        ayah: 7,
      );

      // Ayat 7 Al-Fatihah adalah ayat terakhir surah.
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey<String>('mushaf-seal-7')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey<String>('mushaf-seal-7')));
      await settle(tester);
      expect(service.state.verseId, '1:7');

      players.first.completedController.add(null);
      await settle(tester);
      await settle(tester);

      expect(service.state.verseId, '2:1');
      expect(service.state.status, QariAudioStatus.playing);
      // Picker bisa sudah tergulir keluar pohon; island pemutar tetap
      // menunjukkan surah baru yang sedang diputar.
      final Text island = tester.widget<Text>(
        find.byKey(const ValueKey<String>('mushaf-audio-island-label')),
      );
      expect(island.data, contains('Al-Baqarah'));
      expect(
        find.byKey(const ValueKey<String>('mushaf-verse-surface-2:1')),
        findsOneWidget,
      );
      expect(surfaceDecoration(tester, '2:1')?.border, isNotNull);

      // Batas aman: surah 114 ayat terakhir berhenti dengan status completed.
      final List<_FakePlayer> lastPlayers = <_FakePlayer>[];
      final QariAudioService lastService = await pumpMushaf(
        tester,
        players: lastPlayers,
        surah: 114,
        ayah: 6,
      );
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey<String>('mushaf-seal-6')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey<String>('mushaf-seal-6')));
      await settle(tester);
      expect(lastService.state.verseId, '114:6');

      lastPlayers.first.completedController.add(null);
      await settle(tester);
      await settle(tester);

      expect(lastService.state.status, QariAudioStatus.completed);
      expect(lastService.state.verseId, '114:6');
      // Picker bisa sudah tergulir keluar pohon saat ayat 6 dipusatkan;
      // island pemutar tetap menampilkan surah terakhir yang diputar.
      final Text lastIsland = tester.widget<Text>(
        find.byKey(const ValueKey<String>('mushaf-audio-island-label')),
      );
      expect(lastIsland.data, contains('An-Nas'));
      expect(find.textContaining('surah terakhir'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}

class _FakeStore implements QariLocalAudioStore {
  @override
  Future<String?> findExisting({
    required String qariId,
    required int? surahNumber,
    required String surahName,
    required int ayah,
  }) async {
    return '/tmp/qari/${surahNumber}_$ayah.aac';
  }

  @override
  Future<String?> cacheAsset(
    QariAudioAsset asset, {
    required String qariId,
    required int? surahNumber,
    required String surahName,
    required int ayah,
  }) async {
    return null;
  }
}

class _FakePlayer implements QariAudioPlayer {
  final StreamController<void> completedController =
      StreamController<void>.broadcast();
  final StreamController<Object> errorController =
      StreamController<Object>.broadcast();
  final List<String> loadedPaths = <String>[];

  bool disposed = false;
  bool playing = false;
  int playCalls = 0;

  @override
  Stream<void> get completed => completedController.stream;

  @override
  Stream<Object> get errors => errorController.stream;

  @override
  Future<void> setFilePath(String path) async {
    loadedPaths.add(path);
  }

  @override
  Future<void> play() async {
    playCalls++;
    playing = true;
  }

  @override
  Future<void> pause() async {
    playing = false;
  }

  @override
  Future<void> stop() async {
    playing = false;
  }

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
