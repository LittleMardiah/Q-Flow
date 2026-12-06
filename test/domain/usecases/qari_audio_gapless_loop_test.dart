import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/audio/qari_audio_catalog.dart';
import 'package:q_flow/data/audio/qari_audio_player.dart';
import 'package:q_flow/data/audio/qari_audio_service.dart';
import 'package:q_flow/data/audio/qari_local_audio_store.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';

const QuranVerse _verse1 = QuranVerse(
  id: '1:1',
  juz: 1,
  surah: 'Al-Fatihah',
  surahNumber: 1,
  ayah: 1,
  arabic: 'بِسْمِ اللَّهِ',
  translation: 'Dengan nama Allah.',
);

const QuranVerse _verse2 = QuranVerse(
  id: '1:2',
  juz: 1,
  surah: 'Al-Fatihah',
  surahNumber: 1,
  ayah: 2,
  arabic: 'الْحَمْدُ لِلَّهِ',
  translation: 'Segala puji bagi Allah.',
);

const QuranVerse _verse3 = QuranVerse(
  id: '1:3',
  juz: 1,
  surah: 'Al-Fatihah',
  surahNumber: 1,
  ayah: 3,
  arabic: 'الرَّحْمَٰنِ الرَّحِيمِ',
  translation: 'Yang Maha Pengasih.',
);

QariAudioService _service({
  required List<_FakePlayer> players,
  QariAudioPlayer Function(int index)? factory,
}) {
  return QariAudioService(
    localStore: _FakeStore(),
    resolveAsset: ({required String qariId, required String verseKey}) async =>
        null,
    resolveStreamUrls: ({required String qariId, required QuranVerse verse}) =>
        <String>['https://cdn.example/${verse.audioKey}.mp3'],
    playerFactory: () {
      if (factory != null) {
        return factory(players.length);
      }
      final _FakePlayer player = _FakePlayer();
      players.add(player);
      return player;
    },
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('prefetch loads the next verse early and toggle adopts it without reloading', () async {
    final List<_FakePlayer> players = <_FakePlayer>[];
    final QariAudioService service = _service(players: players);
    addTearDown(service.dispose);

    await service.prefetch(verse: _verse2, qariId: 'qari-alafasy');
    expect(players, hasLength(1));
    expect(players.single.loadedPaths, <String>['https://cdn.example/1:2.mp3']);
    expect(players.single.playCalls, 0);

    final QariAudioResult result = await service.toggle(
      verse: _verse2,
      qariId: 'qari-alafasy',
      qariName: 'Mishari Alafasy',
    );

    expect(result.status, QariAudioStatus.playing);
    expect(service.state.verseId, _verse2.id);
    // Player hasil prefetch dipakai apa adanya: tidak ada factory/load baru.
    expect(players, hasLength(1));
    expect(players.single.loadedPaths, hasLength(1));
    expect(players.single.playCalls, 1);
  });

  test(
    'a new prefetch replaces and disposes the previous prepared source',
    () async {
      final List<_FakePlayer> players = <_FakePlayer>[];
      final QariAudioService service = _service(players: players);
      addTearDown(service.dispose);

      await service.prefetch(verse: _verse1, qariId: 'qari-alafasy');
      await service.prefetch(verse: _verse2, qariId: 'qari-alafasy');
      await service.prefetch(verse: _verse3, qariId: 'qari-alafasy');

      expect(players, hasLength(3));
      expect(players[0].disposed, isTrue);
      expect(players[1].disposed, isTrue);
      expect(players[2].disposed, isFalse);
      expect(players[2].loadedPaths, <String>['https://cdn.example/1:3.mp3']);
    },
  );

  test(
    'prefetch failure is swallowed and normal playback still works',
    () async {
      final List<_FakePlayer> players = <_FakePlayer>[];
      late QariAudioService service;
      service = _service(
        players: players,
        factory: (int index) {
          final _FakePlayer player = _FakePlayer(
            throwOnSetFilePath: index == 0,
          );
          players.add(player);
          return player;
        },
      );
      addTearDown(service.dispose);

      await service.prefetch(verse: _verse1, qariId: 'qari-alafasy');
      expect(players, hasLength(1));
      expect(players.single.disposed, isTrue);
      expect(service.state.status, QariAudioStatus.idle);

      final QariAudioResult result = await service.toggle(
        verse: _verse1,
        qariId: 'qari-alafasy',
        qariName: 'Mishari Alafasy',
      );
      expect(result.status, QariAudioStatus.playing);
      expect(players, hasLength(2));
      expect(players.last.playCalls, 1);
    },
  );

  test(
    'loop one ayah replays the same verse from the prepared player',
    () async {
      final List<_FakePlayer> players = <_FakePlayer>[];
      final QariAudioService service = _service(players: players);
      addTearDown(service.dispose);

      await service.toggle(
        verse: _verse1,
        qariId: 'qari-alafasy',
        qariName: 'Mishari Alafasy',
      );
      expect(players, hasLength(1));

      service.setLoopSingleVerse(true);
      expect(service.loopSingleVerse, isTrue);
      await pumpEventQueue();
      expect(players, hasLength(2));
      expect(players.last.loadedPaths, <String>['https://cdn.example/1:1.mp3']);
      expect(players.last.playCalls, 0);

      players.first.completedController.add(null);
      await pumpEventQueue();
      await pumpEventQueue();

      expect(service.state.status, QariAudioStatus.playing);
      expect(service.state.verseId, _verse1.id);
      expect(players.first.disposed, isTrue);
      expect(players[1].playCalls, 1);

      // Saat loop dimatikan, penyelesaian memakai semantik completed biasa.
      service.setLoopSingleVerse(false);
      players[1].completedController.add(null);
      await pumpEventQueue();
      expect(service.state.status, QariAudioStatus.completed);
    },
  );

  test('stop discards a prepared player that was never played', () async {
    final List<_FakePlayer> players = <_FakePlayer>[];
    final QariAudioService service = _service(players: players);
    addTearDown(service.dispose);

    await service.prefetch(verse: _verse2, qariId: 'qari-alafasy');
    expect(players, hasLength(1));

    await service.stop();
    expect(players.single.disposed, isTrue);
    expect(service.state.status, QariAudioStatus.idle);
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
    return null;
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
  _FakePlayer({this.throwOnSetFilePath = false});

  final bool throwOnSetFilePath;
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
    if (throwOnSetFilePath) {
      throw const FormatException('broken audio');
    }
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
