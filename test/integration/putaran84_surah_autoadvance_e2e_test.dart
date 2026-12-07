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

import '../widget/db_test_utils.dart';

/// E2E Putaran 84 — transisi murottal antar surah: akhir surah memutar ayat 1
/// surah berikutnya, dan akhir surah 114 berhenti rapi tanpa loop.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 600)),
    );
    for (int i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  testWidgets(
    'akhir surah lanjut ke 2:1 lalu berhenti rapi di akhir surah 114',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(420, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      final Database db = await openTestDbAsync(tester);
      addTearDown(db.close);
      final QuranCorpusRepository corpus =
          await realAsync<QuranCorpusRepository>(tester, () async {
            final QuranCorpusRepository repo = QuranCorpusRepository(db: db);
            await repo.initialize();
            return repo;
          });

      Future<QariAudioService> pumpPage({
        required List<_FakePlayer> players,
        required int surah,
        required int ayah,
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
        await pumpRealAsync(
          tester,
          MaterialApp(
            theme: QFlowTheme.light,
            home: QuranMushafPage(
              key: UniqueKey(),
              db: db,
              corpus: corpus,
              settings: const SettingsModel(showTranslation: false),
              initialSurah: surah,
              initialAyah: ayah,
              audioService: service,
            ),
          ),
          dwell: const Duration(milliseconds: 700),
        );
        await settle(tester);
        return service;
      }

      final List<_FakePlayer> players = <_FakePlayer>[];
      final QariAudioService service = await pumpPage(
        players: players,
        surah: 1,
        ayah: 7,
      );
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
      expect(
        find.byKey(const ValueKey<String>('mushaf-verse-surface-2:1')),
        findsOneWidget,
      );

      final List<_FakePlayer> lastPlayers = <_FakePlayer>[];
      final QariAudioService lastService = await pumpPage(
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

  @override
  Stream<void> get completed => completedController.stream;

  @override
  Stream<Object> get errors => errorController.stream;

  @override
  Future<void> setFilePath(String path) async {}

  @override
  Future<void> play() async {}

  @override
  Future<void> pause() async {}

  @override
  Future<void> stop() async {}

  @override
  Future<void> dispose() async {
    await completedController.close();
    await errorController.close();
  }
}
