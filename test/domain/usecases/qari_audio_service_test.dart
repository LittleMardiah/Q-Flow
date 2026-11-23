import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/audio/qari_audio_catalog.dart';
import 'package:q_flow/data/audio/qari_audio_format.dart';
import 'package:q_flow/data/audio/qari_audio_player.dart';
import 'package:q_flow/data/audio/qari_audio_service.dart';
import 'package:q_flow/data/audio/qari_local_audio_store.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';

const QuranVerse _verse1 = QuranVerse(
  id: 'fatihah-1',
  juz: 1,
  surah: 'Al-Fatihah',
  surahNumber: 1,
  ayah: 1,
  arabic: 'بِسْمِ اللَّهِ',
  translation: 'Dengan nama Allah.',
);

const QuranVerse _verse2 = QuranVerse(
  id: 'baqarah-3',
  juz: 1,
  surah: 'Al-Baqarah',
  surahNumber: 2,
  ayah: 3,
  arabic: 'الَّذِينَ يُؤْمِنُونَ',
  translation: 'Mereka yang beriman.',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('QariAudioCatalog', () {
    test('builds canonical audio keys from sample and full-corpus verses', () {
      expect(_verse1.audioKey, '1:1');
      expect(_verse2.audioKey, '2:3');
      const QuranVerse fullCorpusVerse = QuranVerse(
        id: '103:2',
        juz: 30,
        surah: 'Al-Asr',
        ayah: 2,
        arabic: 'إِنَّ الْإِنسَانَ لَفِي خُسْرٍ',
        translation: 'Sungguh, manusia berada dalam kerugian.',
      );
      expect(fullCorpusVerse.audioKey, '103:2');
    });

    test(
      'bundled manifest is valid and currently has no audio files',
      () async {
        final QariAudioCatalog catalog = QariAudioCatalog();
        expect(await catalog.find(qariId: 'qari-001', verseKey: '1:1'), isNull);
      },
    );

    test('maps canonical surah:ayah to a bundled asset path', () async {
      final QariAudioCatalog catalog = QariAudioCatalog(
        loadManifest: () async => jsonEncode(<String, Object?>{
          'format': 'qflow-qari-audio',
          'version': 1,
          'qaris': <String, Object?>{
            'qari-001': <String, Object?>{
              'files': <String, Object?>{'1:1': 'qari-001/1_1.aac'},
            },
          },
        }),
      );

      final QariAudioAsset? asset = await catalog.find(
        qariId: 'qari-001',
        verseKey: '1:1',
      );

      expect(asset, isNotNull);
      expect(asset!.assetPath, 'assets/audio/qari/qari-001/1_1.aac');
      expect(asset.fileName, '1_1.aac');
    });

    test('rejects unsupported audio formats before playback', () async {
      final QariAudioCatalog catalog = QariAudioCatalog(
        loadManifest: () async => jsonEncode(<String, Object?>{
          'format': 'qflow-qari-audio',
          'version': 1,
          'qaris': <String, Object?>{
            'qari-001': <String, Object?>{
              'files': <String, Object?>{
                '1:1': 'qari-001/1_1.txt',
                '1:2': 'qari-001/1_2.flac',
                '1:3': 'qari-001/1_3.WAV',
              },
            },
          },
        }),
      );

      expect(await catalog.find(qariId: 'qari-001', verseKey: '1:1'), isNull);
      expect(await catalog.find(qariId: 'qari-001', verseKey: '1:2'), isNull);
      final QariAudioAsset? wav = await catalog.find(
        qariId: 'qari-001',
        verseKey: '1:3',
      );
      expect(wav, isNotNull);
      expect(wav!.fileName, '1_3.WAV');
      expect(isSupportedQariAudioPath('qari/1_3.mp3'), isTrue);
      expect(qariAudioExtension('qari/1_3.OGG'), '.ogg');
      expect(isSupportedQariAudioPath('qari/1_3.flac'), isFalse);
    });

    test('rejects traversal, absolute, and unknown verse paths', () async {
      final QariAudioCatalog catalog = QariAudioCatalog(
        loadManifest: () async => jsonEncode(<String, Object?>{
          'format': 'qflow-qari-audio',
          'version': 1,
          'qaris': <String, Object?>{
            'qari-001': <String, Object?>{
              'files': <String, Object?>{
                '1:1': '../outside.aac',
                '1:2': '/etc/passwd',
              },
            },
          },
        }),
      );

      expect(await catalog.find(qariId: 'qari-001', verseKey: '1:1'), isNull);
      expect(await catalog.find(qariId: 'qari-001', verseKey: '1:2'), isNull);
      expect(await catalog.find(qariId: 'qari-001', verseKey: '2:1'), isNull);
    });

    test('rejects an invalid manifest without throwing', () async {
      final QariAudioCatalog catalog = QariAudioCatalog(
        loadManifest: () async => '{"format":"wrong","version":1}',
      );

      expect(await catalog.find(qariId: 'qari-001', verseKey: '1:1'), isNull);
    });

    test(
      'ignores malformed qari entries and still resolves valid ones',
      () async {
        final QariAudioCatalog catalog = QariAudioCatalog(
          loadManifest: () async => jsonEncode(<String, Object?>{
            'format': 'qflow-qari-audio',
            'version': 1,
            'qaris': <String, Object?>{
              'not-a-map': 'broken',
              'missing-files': <String, Object?>{'license': 'CC0'},
              'files-not-a-map': <String, Object?>{
                'files': <Object?>[1, 2],
              },
              'empty-path': <String, Object?>{
                'files': <String, Object?>{'1:1': ''},
              },
              'blank-path': <String, Object?>{
                'files': <String, Object?>{'1:1': '   '},
              },
              'non-string-path': <String, Object?>{
                'files': <String, Object?>{'1:1': 42},
              },
              'qari-001': <String, Object?>{
                'files': <String, Object?>{'1:1': 'qari-001/1_1.aac'},
              },
            },
          }),
        );

        expect(
          await catalog.find(qariId: 'not-a-map', verseKey: '1:1'),
          isNull,
        );
        expect(
          await catalog.find(qariId: 'missing-files', verseKey: '1:1'),
          isNull,
        );
        expect(
          await catalog.find(qariId: 'files-not-a-map', verseKey: '1:1'),
          isNull,
        );
        expect(
          await catalog.find(qariId: 'empty-path', verseKey: '1:1'),
          isNull,
        );
        expect(
          await catalog.find(qariId: 'blank-path', verseKey: '1:1'),
          isNull,
        );
        expect(
          await catalog.find(qariId: 'non-string-path', verseKey: '1:1'),
          isNull,
        );

        final QariAudioAsset? asset = await catalog.find(
          qariId: 'qari-001',
          verseKey: '1:1',
        );
        expect(asset, isNotNull);
        expect(asset!.assetPath, 'assets/audio/qari/qari-001/1_1.aac');
      },
    );

    test('malformed JSON never throws and reports no asset', () async {
      final QariAudioCatalog catalog = QariAudioCatalog(
        loadManifest: () async => '{"format": "qflow-qari-audio",',
      );

      expect(await catalog.find(qariId: 'qari-001', verseKey: '1:1'), isNull);
    });
  });

  group('QariAudioService', () {
    test('exposes a test-only silent WAV fixture', () async {
      final File fixture = File('test/fixtures/audio/silence_0.2s.wav')
          .absolute;
      expect(await fixture.exists(), isTrue);
      expect(await fixture.length(), greaterThan(44));
    });

    test('plays a local file, pauses, resumes, and stops cleanly', () async {
      final String fixturePath = File('test/fixtures/audio/silence_0.2s.wav')
          .absolute
          .path;
      final _FakeLocalStore store = _FakeLocalStore()
        ..existingPath = fixturePath;
      final List<_FakePlayer> players = <_FakePlayer>[];
      int assetLookups = 0;
      final QariAudioService service = QariAudioService(
        localStore: store,
        resolveAsset:
            ({required String qariId, required String verseKey}) async {
              assetLookups++;
              return null;
            },
        playerFactory: () {
          final _FakePlayer player = _FakePlayer();
          players.add(player);
          return player;
        },
      );
      addTearDown(service.dispose);

      final QariAudioResult played = await service.toggle(
        verse: _verse1,
        qariId: 'qari-001',
        qariName: 'Mishari Al-Ajamy',
      );
      expect(played.status, QariAudioStatus.playing);
      expect(service.state.verseId, _verse1.id);
      expect(players, hasLength(1));
      expect(players.single.path, fixturePath);
      expect(players.single.playCalls, 1);
      expect(assetLookups, 0);

      final QariAudioResult paused = await service.toggle(
        verse: _verse1,
        qariId: 'qari-001',
        qariName: 'Mishari Al-Ajamy',
      );
      expect(paused.status, QariAudioStatus.paused);
      expect(players.single.pauseCalls, 1);
      expect(players, hasLength(1));

      final QariAudioResult resumed = await service.toggle(
        verse: _verse1,
        qariId: 'qari-001',
        qariName: 'Mishari Al-Ajamy',
      );
      expect(resumed.status, QariAudioStatus.playing);
      expect(players.single.playCalls, 2);
      expect(players, hasLength(1));

      await service.stop();
      expect(service.state.status, QariAudioStatus.idle);
      expect(players.single.stopCalls, 1);
      expect(players.single.disposed, isTrue);
    });

    test('late pause completion cannot revive state after stop', () async {
      final _FakeLocalStore store = _FakeLocalStore()
        ..existingPath = '/tmp/qari/1_1.aac';
      final _FakePlayer player = _FakePlayer();
      final QariAudioService service = QariAudioService(
        localStore: store,
        resolveAsset: ({
          required String qariId,
          required String verseKey,
        }) async => null,
        playerFactory: () => player,
      );
      addTearDown(service.dispose);

      await service.toggle(
        verse: _verse1,
        qariId: 'qari-001',
        qariName: 'Mishari Al-Ajamy',
      );
      final Completer<void> pauseGate = Completer<void>();
      player.pauseGate = pauseGate;

      final Future<QariAudioResult> paused = service.toggle(
        verse: _verse1,
        qariId: 'qari-001',
        qariName: 'Mishari Al-Ajamy',
      );
      await pumpEventQueue();
      expect(player.pauseCalls, 1);

      await service.stop();
      pauseGate.complete();
      final QariAudioResult result = await paused;

      expect(result.status, QariAudioStatus.idle);
      expect(service.state.status, QariAudioStatus.idle);
      expect(player.disposed, isTrue);
    });

    test('new verse during pending pause discards the stale pause', () async {
      final _FakeLocalStore store = _FakeLocalStore()
        ..existingPath = '/tmp/qari/1_1.aac';
      final List<_FakePlayer> players = <_FakePlayer>[];
      final QariAudioService service = QariAudioService(
        localStore: store,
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

      await service.toggle(
        verse: _verse1,
        qariId: 'qari-001',
        qariName: 'Mishari Al-Ajamy',
      );
      final Completer<void> pauseGate = Completer<void>();
      players.single.pauseGate = pauseGate;

      final Future<QariAudioResult> paused = service.toggle(
        verse: _verse1,
        qariId: 'qari-001',
        qariName: 'Mishari Al-Ajamy',
      );
      await pumpEventQueue();
      expect(players.single.pauseCalls, 1);

      store.existingPath = '/tmp/qari/2_3.aac';
      final Future<QariAudioResult> next = service.toggle(
        verse: _verse2,
        qariId: 'qari-001',
        qariName: 'Mishari Al-Ajamy',
      );
      await pumpEventQueue();
      pauseGate.complete();
      final List<QariAudioResult> results = await Future.wait(
        <Future<QariAudioResult>>[paused, next],
      );

      expect(results.first.status, isNot(QariAudioStatus.paused));
      expect(service.state.verseId, _verse2.id);
      expect(service.state.status, QariAudioStatus.playing);
      expect(players, hasLength(2));
      expect(players.first.disposed, isTrue);
      expect(players.last.path, '/tmp/qari/2_3.aac');
      expect(players.last.playCalls, 1);
    });

    test(
      'stop during loading cancels playback and creates no player',
      () async {
        final Completer<String?> findGate = Completer<String?>();
        final _FakeLocalStore store = _FakeLocalStore()..findGate = findGate;
        int playerFactories = 0;
        final QariAudioService service = QariAudioService(
          localStore: store,
          resolveAsset: ({
            required String qariId,
            required String verseKey,
          }) async => null,
          playerFactory: () {
            playerFactories++;
            return _FakePlayer();
          },
        );
        addTearDown(service.dispose);

        final Future<QariAudioResult> starting = service.toggle(
          verse: _verse1,
          qariId: 'qari-001',
          qariName: 'Mishari Al-Ajamy',
        );
        await pumpEventQueue();
        expect(service.state.status, QariAudioStatus.loading);

        await service.stop();
        findGate.complete('/tmp/qari/1_1.aac');
        final QariAudioResult result = await starting;

        expect(result.status, QariAudioStatus.idle);
        expect(service.state.status, QariAudioStatus.idle);
        expect(playerFactories, 0);
      },
    );

    test('new verse waits for old stop cleanup before playing', () async {
      final _FakeLocalStore store = _FakeLocalStore()
        ..existingPath = '/tmp/qari/1_1.aac';
      final List<_FakePlayer> players = <_FakePlayer>[];
      final QariAudioService service = QariAudioService(
        localStore: store,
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

      await service.toggle(
        verse: _verse1,
        qariId: 'qari-001',
        qariName: 'Mishari Al-Ajamy',
      );
      final Completer<void> stopGate = Completer<void>();
      players.single.stopGate = stopGate;
      final Future<void> stopping = service.stop();
      await pumpEventQueue();

      store.existingPath = '/tmp/qari/2_3.aac';
      final Future<QariAudioResult> next = service.toggle(
        verse: _verse2,
        qariId: 'qari-001',
        qariName: 'Mishari Al-Ajamy',
      );
      await pumpEventQueue();
      expect(players, hasLength(1), reason: 'player baru belum boleh dibuat');

      stopGate.complete();
      await stopping;
      final QariAudioResult result = await next;

      expect(result.status, QariAudioStatus.playing);
      expect(players, hasLength(2));
      expect(players.first.disposed, isTrue);
      expect(players.last.playCalls, 1);
      expect(service.state.verseId, _verse2.id);
    });

    test(
      'playback error stream releases the player and becomes retryable',
      () async {
        final _FakeLocalStore store = _FakeLocalStore()
          ..existingPath = '/tmp/qari/1_1.aac';
        final List<_FakePlayer> players = <_FakePlayer>[];
        final QariAudioService service = QariAudioService(
          localStore: store,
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

        await service.toggle(
          verse: _verse1,
          qariId: 'qari-001',
          qariName: 'Mishari Al-Ajamy',
        );
        players.single.errorController.add(StateError('decoder failure'));
        await pumpEventQueue();

        expect(service.state.status, QariAudioStatus.error);
        expect(service.state.message, contains('Gagal memutar'));
        expect(players.single.disposed, isTrue);

        final QariAudioResult retry = await service.toggle(
          verse: _verse1,
          qariId: 'qari-001',
          qariName: 'Mishari Al-Ajamy',
        );
        expect(retry.status, QariAudioStatus.playing);
        expect(players, hasLength(2));
      },
    );

    test('reports missing audio honestly without creating a player', () async {
      final _FakeLocalStore store = _FakeLocalStore();
      int playerFactories = 0;
      final QariAudioService service = QariAudioService(
        localStore: store,
        resolveAsset: ({
          required String qariId,
          required String verseKey,
        }) async => null,
        playerFactory: () {
          playerFactories++;
          return _FakePlayer();
        },
      );
      addTearDown(service.dispose);

      final QariAudioResult result = await service.toggle(
        verse: _verse1,
        qariId: 'qari-001',
        qariName: 'Mishari Al-Ajamy',
      );

      expect(result.status, QariAudioStatus.missing);
      expect(result.message, contains('belum tersedia'));
      expect(service.state.status, QariAudioStatus.missing);
      expect(playerFactories, 0);
      expect(service.state.verseId, _verse1.id);
    });

    test('treats an empty cached path as missing, not playable', () async {
      final _FakeLocalStore store = _FakeLocalStore()..existingPath = '';
      int playerFactories = 0;
      final QariAudioService service = QariAudioService(
        localStore: store,
        resolveAsset: ({
          required String qariId,
          required String verseKey,
        }) async => null,
        playerFactory: () {
          playerFactories++;
          return _FakePlayer();
        },
      );
      addTearDown(service.dispose);

      final QariAudioResult result = await service.toggle(
        verse: _verse1,
        qariId: 'qari-001',
        qariName: 'Mishari Al-Ajamy',
      );

      expect(result.status, QariAudioStatus.missing);
      expect(service.state.status, QariAudioStatus.missing);
      expect(playerFactories, 0);
    });

    test('storage failure becomes an error state without a player', () async {
      final _FakeLocalStore store = _FakeLocalStore()..throwOnFind = true;
      int playerFactories = 0;
      final QariAudioService service = QariAudioService(
        localStore: store,
        resolveAsset: ({
          required String qariId,
          required String verseKey,
        }) async => null,
        playerFactory: () {
          playerFactories++;
          return _FakePlayer();
        },
      );
      addTearDown(service.dispose);

      final QariAudioResult result = await service.toggle(
        verse: _verse1,
        qariId: 'qari-001',
        qariName: 'Mishari Al-Ajamy',
      );

      expect(result.status, QariAudioStatus.error);
      expect(result.message, contains('Gagal memutar'));
      expect(service.state.status, QariAudioStatus.error);
      expect(service.state.message, contains('rusak atau tidak dapat dibaca'));
      expect(playerFactories, 0);
    });

    test(
      'switching verse disposes the old player before playing new audio',
      () async {
        final _FakeLocalStore store = _FakeLocalStore()
          ..existingPath = '/tmp/qari/1_1.aac';
        final List<_FakePlayer> players = <_FakePlayer>[];
        final QariAudioService service = QariAudioService(
          localStore: store,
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

        await service.toggle(
          verse: _verse1,
          qariId: 'qari-001',
          qariName: 'Mishari Al-Ajamy',
        );
        store.existingPath = '/tmp/qari/2_3.aac';
        final QariAudioResult result = await service.toggle(
          verse: _verse2,
          qariId: 'qari-001',
          qariName: 'Mishari Al-Ajamy',
        );

        expect(result.status, QariAudioStatus.playing);
        expect(players, hasLength(2));
        expect(players.first.disposed, isTrue);
        expect(players.first.stopCalls, 1);
        expect(players.last.path, '/tmp/qari/2_3.aac');
        expect(players.last.playCalls, 1);
        expect(service.state.verseId, _verse2.id);
      },
    );

    test('caches a bundled asset when no local copy exists', () async {
      final _FakeLocalStore store = _FakeLocalStore()
        ..cachedPath = '/tmp/qari/cached_3_1.aac';
      final QariAudioAsset asset = const QariAudioAsset(
        assetPath: 'assets/audio/qari/qari-001/3_1.aac',
        fileName: '3_1.aac',
      );
      final List<_FakePlayer> players = <_FakePlayer>[];
      final QariAudioService service = QariAudioService(
        localStore: store,
        resolveAsset: ({
          required String qariId,
          required String verseKey,
        }) async => asset,
        playerFactory: () {
          final _FakePlayer player = _FakePlayer();
          players.add(player);
          return player;
        },
      );
      addTearDown(service.dispose);

      await service.toggle(
        verse: _verse1,
        qariId: 'qari-001',
        qariName: 'Mishari Al-Ajamy',
      );

      expect(store.cacheCalls, 1);
      expect(store.lastCachedAsset?.assetPath, asset.assetPath);
      expect(players.single.path, '/tmp/qari/cached_3_1.aac');
    });

    test('completion releases the player and becomes replayable', () async {
      final _FakeLocalStore store = _FakeLocalStore()
        ..existingPath = '/tmp/qari/1_1.aac';
      final List<_FakePlayer> players = <_FakePlayer>[];
      final QariAudioService service = QariAudioService(
        localStore: store,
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

      await service.toggle(
        verse: _verse1,
        qariId: 'qari-001',
        qariName: 'Mishari Al-Ajamy',
      );
      players.single.completedController.add(null);
      await pumpEventQueue();

      expect(service.state.status, QariAudioStatus.completed);
      expect(players.single.disposed, isTrue);

      final QariAudioResult replay = await service.toggle(
        verse: _verse1,
        qariId: 'qari-001',
        qariName: 'Mishari Al-Ajamy',
      );
      expect(replay.status, QariAudioStatus.playing);
      expect(players, hasLength(2));
    });

    test(
      'player load failure becomes an error state and is cleaned up',
      () async {
        final _FakeLocalStore store = _FakeLocalStore()
          ..existingPath = '/tmp/qari/broken.aac';
        final _FakePlayer player = _FakePlayer()..throwOnSetFilePath = true;
        final QariAudioService service = QariAudioService(
          localStore: store,
          resolveAsset: ({
            required String qariId,
            required String verseKey,
          }) async => null,
          playerFactory: () => player,
        );
        addTearDown(service.dispose);

        final QariAudioResult result = await service.toggle(
          verse: _verse1,
          qariId: 'qari-001',
          qariName: 'Mishari Al-Ajamy',
        );

        expect(result.status, QariAudioStatus.error);
        expect(result.message, contains('Gagal memutar'));
        expect(service.state.status, QariAudioStatus.error);
        expect(player.disposed, isTrue);
      },
    );

    test('dispose stops playback without leaving an active player', () async {
      final _FakeLocalStore store = _FakeLocalStore()
        ..existingPath = '/tmp/qari/1_1.aac';
      final _FakePlayer player = _FakePlayer();
      final QariAudioService service = QariAudioService(
        localStore: store,
        resolveAsset: ({
          required String qariId,
          required String verseKey,
        }) async => null,
        playerFactory: () => player,
      );

      await service.toggle(
        verse: _verse1,
        qariId: 'qari-001',
        qariName: 'Mishari Al-Ajamy',
      );
      service.dispose();
      await pumpEventQueue();

      expect(player.stopCalls, 1);
      expect(player.disposed, isTrue);
    });
  });
}

class _FakeLocalStore implements QariLocalAudioStore {
  String? existingPath;
  String? cachedPath;
  bool throwOnFind = false;
  Completer<String?>? findGate;
  int cacheCalls = 0;
  QariAudioAsset? lastCachedAsset;

  @override
  Future<String?> findExisting({
    required String qariId,
    required int? surahNumber,
    required String surahName,
    required int ayah,
  }) async {
    if (throwOnFind) {
      throw const FileSystemException('storage unavailable');
    }
    if (findGate != null) {
      return findGate!.future;
    }
    return existingPath;
  }

  @override
  Future<String?> cacheAsset(
    QariAudioAsset asset, {
    required String qariId,
    required int? surahNumber,
    required String surahName,
    required int ayah,
  }) async {
    cacheCalls++;
    lastCachedAsset = asset;
    return cachedPath ?? '/tmp/qari/${asset.fileName}';
  }
}

class _FakePlayer implements QariAudioPlayer {
  final StreamController<void> completedController =
      StreamController<void>.broadcast();
  final StreamController<Object> errorController =
      StreamController<Object>.broadcast();

  String? path;
  bool throwOnSetFilePath = false;
  bool playing = false;
  bool disposed = false;
  int playCalls = 0;
  int pauseCalls = 0;
  int stopCalls = 0;
  Completer<void>? pauseGate;
  Completer<void>? stopGate;

  @override
  Stream<void> get completed => completedController.stream;

  @override
  Stream<Object> get errors => errorController.stream;

  @override
  Future<void> setFilePath(String path) async {
    if (throwOnSetFilePath) {
      throw const FormatException('broken audio');
    }
    this.path = path;
  }

  @override
  Future<void> play() async {
    playCalls++;
    playing = true;
  }

  @override
  Future<void> pause() async {
    pauseCalls++;
    if (pauseGate != null) {
      await pauseGate!.future;
    }
    playing = false;
  }

  @override
  Future<void> stop() async {
    stopCalls++;
    if (stopGate != null) {
      await stopGate!.future;
    }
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
