import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/audio/qari_audio_catalog.dart';
import 'package:q_flow/data/audio/qari_audio_player.dart';
import 'package:q_flow/data/audio/qari_audio_service.dart';
import 'package:q_flow/data/audio/qari_local_audio_store.dart';
import 'package:q_flow/data/audio/qari_profiles.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';

const QuranVerse _verse = QuranVerse(
  id: 'fatihah-1',
  juz: 1,
  surah: 'Al-Fatihah',
  surahNumber: 1,
  ayah: 1,
  arabic: 'بِسْمِ اللَّهِ',
  translation: 'Dengan nama Allah.',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late String fixturePath;

  setUpAll(() {
    fixturePath = File('test/fixtures/audio/silence_0.2s.wav').absolute.path;
  });

  QariAudioService buildService({
    required _Store store,
    required List<_Player> players,
    List<String>? lookups,
  }) {
    return QariAudioService(
      localStore: store,
      resolveAsset: ({required String qariId, required String verseKey}) async {
        lookups?.add('$qariId@$verseKey');
        return null;
      },
      playerFactory: () {
        final _Player player = _Player();
        players.add(player);
        return player;
      },
    );
  }

  group('Two-qari playback switching', () {
    test('switching qari on the same verse starts a fresh player', () async {
      final _Store store = _Store()..existingPath = fixturePath;
      final List<_Player> players = <_Player>[];
      final QariAudioService service = buildService(
        store: store,
        players: players,
      );
      addTearDown(service.dispose);

      final QariAudioResult first = await service.toggle(
        verse: _verse,
        qariId: QariProfiles.alafasy.id,
        qariName: QariProfiles.alafasy.name,
      );
      expect(first.status, QariAudioStatus.playing);
      expect(service.state.qariId, 'qari-alafasy');
      expect(players, hasLength(1));

      final QariAudioResult second = await service.toggle(
        verse: _verse,
        qariId: QariProfiles.maher.id,
        qariName: QariProfiles.maher.name,
      );
      expect(second.status, QariAudioStatus.playing);
      expect(service.state.qariId, 'qari-maher');
      expect(service.state.verseId, _verse.id);
      expect(players, hasLength(2));
      expect(players.first.stopCalls, 1);
      expect(players.first.disposed, isTrue);
      expect(players.last.playCalls, 1);
    });

    test('switching back and forth leaves one active player', () async {
      final _Store store = _Store()..existingPath = fixturePath;
      final List<_Player> players = <_Player>[];
      final QariAudioService service = buildService(
        store: store,
        players: players,
      );
      addTearDown(service.dispose);

      for (final QariProfile profile in <QariProfile>[
        QariProfiles.alafasy,
        QariProfiles.maher,
        QariProfiles.alafasy,
        QariProfiles.maher,
      ]) {
        final QariAudioResult result = await service.toggle(
          verse: _verse,
          qariId: profile.id,
          qariName: profile.name,
        );
        expect(result.status, QariAudioStatus.playing);
        expect(service.state.qariId, profile.id);
      }

      expect(players, hasLength(4));
      expect(players.where((_Player p) => !p.disposed), hasLength(1));
      expect(players.last.disposed, isFalse);
      expect(
        players.take(3).every((_Player p) => p.disposed),
        isTrue,
        reason: 'setiap pergantian Qari membuang player lama',
      );
    });

    test('paused audio of another qari is not resumed but replaced', () async {
      final _Store store = _Store()..existingPath = fixturePath;
      final List<_Player> players = <_Player>[];
      final QariAudioService service = buildService(
        store: store,
        players: players,
      );
      addTearDown(service.dispose);

      await service.toggle(
        verse: _verse,
        qariId: QariProfiles.alafasy.id,
        qariName: QariProfiles.alafasy.name,
      );
      final QariAudioResult paused = await service.toggle(
        verse: _verse,
        qariId: QariProfiles.alafasy.id,
        qariName: QariProfiles.alafasy.name,
      );
      expect(paused.status, QariAudioStatus.paused);
      expect(players.single.pauseCalls, 1);

      final QariAudioResult switched = await service.toggle(
        verse: _verse,
        qariId: QariProfiles.maher.id,
        qariName: QariProfiles.maher.name,
      );
      expect(switched.status, QariAudioStatus.playing);
      expect(players, hasLength(2));
      expect(players.last.playCalls, 1);
      expect(players.first.disposed, isTrue);
    });

    test('same qari and verse still pauses instead of restarting', () async {
      final _Store store = _Store()..existingPath = fixturePath;
      final List<_Player> players = <_Player>[];
      final QariAudioService service = buildService(
        store: store,
        players: players,
      );
      addTearDown(service.dispose);

      await service.toggle(
        verse: _verse,
        qariId: QariProfiles.maher.id,
        qariName: QariProfiles.maher.name,
      );
      final QariAudioResult paused = await service.toggle(
        verse: _verse,
        qariId: QariProfiles.maher.id,
        qariName: QariProfiles.maher.name,
      );
      expect(paused.status, QariAudioStatus.paused);
      expect(players, hasLength(1));
    });

    test(
      'missing audio names the requested qari and never fakes playback',
      () async {
        final _Store store = _Store()..existingPath = null;
        final List<_Player> players = <_Player>[];
        final List<String> lookups = <String>[];
        final QariAudioService service = buildService(
          store: store,
          players: players,
          lookups: lookups,
        );
        addTearDown(service.dispose);

        final QariAudioResult result = await service.toggle(
          verse: _verse,
          qariId: QariProfiles.maher.id,
          qariName: QariProfiles.maher.name,
        );

        expect(result.status, QariAudioStatus.missing);
        expect(result.message, contains('Maher Al Muaiqly'));
        expect(result.message, contains(_verse.reference));
        expect(lookups, <String>['qari-maher@1:1']);
        expect(players, isEmpty);
        expect(service.state.status, QariAudioStatus.missing);
        expect(service.state.qariId, 'qari-maher');
      },
    );

    test('legacy qari ids keep working beside the official profiles', () async {
      final _Store store = _Store()..existingPath = fixturePath;
      final List<_Player> players = <_Player>[];
      final QariAudioService service = buildService(
        store: store,
        players: players,
      );
      addTearDown(service.dispose);

      final QariAudioResult legacy = await service.toggle(
        verse: _verse,
        qariId: 'qari-001',
        qariName: 'Mishari Al-Ajamy',
      );
      expect(legacy.status, QariAudioStatus.playing);
      final QariAudioResult official = await service.toggle(
        verse: _verse,
        qariId: QariProfiles.alafasy.id,
        qariName: QariProfiles.alafasy.name,
      );
      expect(official.status, QariAudioStatus.playing);
      expect(service.state.qariId, 'qari-alafasy');
      expect(players, hasLength(2));
    });
  });

  group('Rapid switching safety', () {
    test('overlapping qari switches resolve to the newest request', () async {
      final _Store store = _Store()..existingPath = fixturePath;
      final List<_Player> players = <_Player>[];
      final QariAudioService service = buildService(
        store: store,
        players: players,
      );
      addTearDown(service.dispose);

      final Future<QariAudioResult> first = service.toggle(
        verse: _verse,
        qariId: QariProfiles.alafasy.id,
        qariName: QariProfiles.alafasy.name,
      );
      final Future<QariAudioResult> second = service.toggle(
        verse: _verse,
        qariId: QariProfiles.maher.id,
        qariName: QariProfiles.maher.name,
      );
      final Future<QariAudioResult> third = service.toggle(
        verse: _verse,
        qariId: QariProfiles.alafasy.id,
        qariName: QariProfiles.alafasy.name,
      );
      final List<QariAudioResult> results = await Future.wait<QariAudioResult>(
        <Future<QariAudioResult>>[first, second, third],
      );

      expect(results.last.status, QariAudioStatus.playing);
      expect(service.state.qariId, 'qari-alafasy');
      expect(service.state.status, QariAudioStatus.playing);
      expect(players.where((_Player p) => !p.disposed), hasLength(1));
    });

    test(
      'dispose during pending qari switch leaves no playing state',
      () async {
        final _Store store = _Store();
        final Completer<String?> gate = Completer<String?>();
        store.findGate = gate;
        final List<_Player> players = <_Player>[];
        final QariAudioService service = buildService(
          store: store,
          players: players,
        );

        final Future<QariAudioResult> pending = service.toggle(
          verse: _verse,
          qariId: QariProfiles.maher.id,
          qariName: QariProfiles.maher.name,
        );
        await pumpEventQueue();
        service.dispose();
        gate.complete(fixturePath);

        final QariAudioResult result = await pending;
        expect(result.status, isNot(QariAudioStatus.playing));
        expect(players.where((_Player p) => p.playCalls > 0), isEmpty);
      },
    );
  });
}

class _Store implements QariLocalAudioStore {
  String? existingPath;
  Completer<String?>? findGate;
  int cacheCalls = 0;

  @override
  Future<String?> findExisting({
    required String qariId,
    required int? surahNumber,
    required String surahName,
    required int ayah,
  }) {
    final Completer<String?>? gate = findGate;
    if (gate != null) {
      return gate.future;
    }
    return Future<String?>.value(existingPath);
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
    return '/tmp/qari/${asset.fileName}';
  }
}

class _Player implements QariAudioPlayer {
  final StreamController<void> _completed = StreamController<void>.broadcast();
  final StreamController<Object> _errors = StreamController<Object>.broadcast();

  String? path;
  bool disposed = false;
  int playCalls = 0;
  int pauseCalls = 0;
  int stopCalls = 0;

  @override
  Stream<void> get completed => _completed.stream;

  @override
  Stream<Object> get errors => _errors.stream;

  @override
  Future<void> setFilePath(String path) async {
    this.path = path;
  }

  @override
  Future<void> play() async {
    playCalls++;
  }

  @override
  Future<void> pause() async {
    pauseCalls++;
  }

  @override
  Future<void> stop() async {
    stopCalls++;
  }

  @override
  Future<void> dispose() async {
    if (disposed) {
      return;
    }
    disposed = true;
    await _completed.close();
    await _errors.close();
  }
}
