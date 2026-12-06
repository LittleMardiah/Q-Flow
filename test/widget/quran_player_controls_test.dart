import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/audio/qari_audio_catalog.dart';
import 'package:q_flow/data/audio/qari_audio_player.dart';
import 'package:q_flow/data/audio/qari_audio_service.dart';
import 'package:q_flow/data/audio/qari_local_audio_store.dart';
import 'package:q_flow/data/repositories/quran_corpus_repository.dart';
import 'package:q_flow/data/repositories/quran_memorization_store.dart';
import 'package:q_flow/domain/entities/settings_model.dart';
import 'package:q_flow/presentation/pages/quran_mushaf_page.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:sqflite/sqflite.dart';

import 'db_test_utils.dart';

/// Widget test Putaran 83 — pemutar mini ala Spotify di Mushaf.
///
/// Menguji tombol Play/Pause, ayat sebelumnya/berikutnya, pindah surah
/// `<<`/`>>`, Loop 1 Ayat, prefetch transisi antar-ayat, lompat ke posisi
/// terakhir, dan penanda ayat ringan berbasis SQLite.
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

  Future<QariAudioService> pumpMushaf(
    WidgetTester tester, {
    required List<_FakePlayer> players,
  }) async {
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
          db: db,
          corpus: corpus,
          settings: const SettingsModel(),
          audioService: service,
        ),
      ),
    );
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    for (int i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
    return service;
  }

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    for (int i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  testWidgets(
    'play/pause, prev/next ayah memakai player prefetch, dan pindah surah',
    (WidgetTester tester) async {
      final List<_FakePlayer> players = <_FakePlayer>[];
      final QariAudioService service = await pumpMushaf(
        tester,
        players: players,
      );

      await tester.tap(find.byKey(const ValueKey<String>('mushaf-seal-1')));
      await settle(tester);

      expect(
        find.byKey(const ValueKey<String>('mushaf-audio-island')),
        findsOneWidget,
      );
      expect(service.state.status, QariAudioStatus.playing);
      // Player aktif + ayat 2 yang sudah dimuat lebih awal.
      expect(players, hasLength(2));
      expect(players.first.playCalls, 1);
      expect(players[1].loadedPaths, hasLength(1));
      expect(players[1].playCalls, 0);

      await tester.tap(
        find.byKey(const ValueKey<String>('mushaf-audio-playpause')),
      );
      await settle(tester);
      expect(service.state.status, QariAudioStatus.paused);
      expect(players.first.pauseCalls, 1);

      await tester.tap(
        find.byKey(const ValueKey<String>('mushaf-audio-playpause')),
      );
      await settle(tester);
      expect(service.state.status, QariAudioStatus.playing);
      expect(players.first.playCalls, 2);

      // Ayat berikutnya memakai player hasil prefetch tanpa membuat player baru.
      await tester.tap(
        find.byKey(const ValueKey<String>('mushaf-audio-next-ayah')),
      );
      await settle(tester);
      expect(service.state.verseId, '1:2');
      expect(service.state.status, QariAudioStatus.playing);
      expect(players[1].playCalls, 1);
      // Ayat 3 sudah disiapkan untuk transisi berikutnya.
      expect(players.last.loadedPaths, hasLength(1));
      expect(players.last.playCalls, 0);
      final Text islandLabel = tester.widget<Text>(
        find.byKey(const ValueKey<String>('mushaf-audio-island-label')),
      );
      expect(islandLabel.data, contains('Al-Fatihah : 2'));

      await tester.tap(
        find.byKey(const ValueKey<String>('mushaf-audio-prev-ayah')),
      );
      await settle(tester);
      expect(service.state.verseId, '1:1');
      expect(service.state.status, QariAudioStatus.playing);

      // `>>` langsung memuat surah berikutnya tanpa membuka dropdown.
      await tester.tap(
        find.byKey(const ValueKey<String>('mushaf-audio-next-surah')),
      );
      await settle(tester);
      expect(service.state.status, QariAudioStatus.idle);
      expect(
        find.byKey(const ValueKey<String>('mushaf-audio-island')),
        findsNothing,
      );
      final DropdownButtonFormField<int> picker = tester
          .widget<DropdownButtonFormField<int>>(
            find.byKey(const ValueKey<String>('mushaf-surah-picker')),
          );
      expect(picker.initialValue, 2);
    },
  );

  testWidgets('Loop 1 Ayat memutar ulang ayat yang sama tanpa pindah ayat', (
    WidgetTester tester,
  ) async {
    final List<_FakePlayer> players = <_FakePlayer>[];
    final QariAudioService service = await pumpMushaf(tester, players: players);

    await tester.tap(find.byKey(const ValueKey<String>('mushaf-seal-1')));
    await settle(tester);
    expect(service.state.verseId, '1:1');
    expect(service.loopSingleVerse, isFalse);

    await tester.tap(find.byKey(const ValueKey<String>('mushaf-audio-loop')));
    await settle(tester);
    expect(service.loopSingleVerse, isTrue);
    // Prefetch ayat 2 diganti prefetch ayat 1 untuk pengulangan.
    final int preparedIndex = players.length - 1;
    expect(players[preparedIndex].loadedPaths, hasLength(1));

    players.first.completedController.add(null);
    await settle(tester);

    expect(service.state.status, QariAudioStatus.playing);
    expect(service.state.verseId, '1:1');
    expect(players[preparedIndex].playCalls, 1);
    expect(players.first.disposed, isTrue);
  });

  testWidgets('lompat ke posisi terakhir dan penanda ayat tersimpan lokal', (
    WidgetTester tester,
  ) async {
    final List<_FakePlayer> players = <_FakePlayer>[];
    await pumpMushaf(tester, players: players);

    // Posisi terakhir: pindah ke ayat 5 lalu kembali lewat aksi cepat.
    await tester.tap(find.byKey(const ValueKey<String>('mushaf-rail-5')));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey<String>('mushaf-rail-3')));
    await settle(tester);

    await tester.tap(find.byKey(const ValueKey<String>('mushaf-resume-last')));
    await settle(tester);
    final QuranLastPosition? resumed = await tester
        .runAsync<QuranLastPosition?>(
          () => QuranMemorizationStore(db).lastPosition(),
        );
    expect(resumed?.verseId, '1:3');

    // Tandai ayat lewat lembar aksi, lalu buka daftar penanda.
    await tester.tap(
      find.byKey(const ValueKey<String>('mushaf-verse-menu-1:1')),
    );
    await settle(tester);
    expect(
      find.byKey(const ValueKey<String>('mushaf-action-bookmark')),
      findsOneWidget,
    );
    await tester.tap(
      find.byKey(const ValueKey<String>('mushaf-action-bookmark')),
    );
    await settle(tester);

    final bool bookmarked =
        await tester.runAsync<bool>(
          () => QuranMemorizationStore(db).isBookmarked('1:1'),
        ) ??
        false;
    expect(bookmarked, isTrue);

    await tester.tap(
      find.byKey(const ValueKey<String>('mushaf-bookmark-jump')),
    );
    await settle(tester);
    expect(
      find.byKey(const ValueKey<String>('mushaf-bookmarks-sheet')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('mushaf-bookmark-item-1:1')),
      findsOneWidget,
    );
  });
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
  int pauseCalls = 0;
  int stopCalls = 0;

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
    pauseCalls++;
    playing = false;
  }

  @override
  Future<void> stop() async {
    stopCalls++;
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
