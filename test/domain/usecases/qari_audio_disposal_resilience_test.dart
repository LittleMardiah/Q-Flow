import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/audio/qari_audio_catalog.dart';
import 'package:q_flow/data/audio/qari_audio_player.dart';
import 'package:q_flow/data/audio/qari_audio_service.dart';
import 'package:q_flow/data/audio/qari_local_audio_store.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';

const QuranVerse _verse = QuranVerse(
  id: '1:1',
  juz: 1,
  surah: 'Al-Fatihah',
  surahNumber: 1,
  ayah: 1,
  arabic: 'بِسْمِ اللَّهِ',
  translation: 'Dengan nama Allah.',
);

const String _qariName = 'Mishari Al-Ajamy';

/// Skenario worst-case di sekitar batas hidup service:
/// - permintaan masih menunggu berkas saat stop/dispose,
/// - event lama (completed/error) datang setelah player dilepas,
/// - kegagalan cleanup tidak boleh membuat exception tak tertangani.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'stop during a pending lookup aborts without creating a player',
    () async {
      final Completer<String?> gate = Completer<String?>();
      final List<_FakePlayer> players = <_FakePlayer>[];
      final QariAudioService service = _service(
        store: _GatedStore(gate),
        players: players,
      );
      addTearDown(service.dispose);

      final Future<QariAudioResult> pending = service.toggle(
        verse: _verse,
        qariId: 'qari-001',
        qariName: _qariName,
      );
      await pumpEventQueue();
      expect(service.state.status, QariAudioStatus.loading);

      await service.stop();
      expect(service.state.status, QariAudioStatus.idle);

      // Berkas baru ditemukan setelah pengguna sudah menekan henti.
      gate.complete('/tmp/qari/1_1.aac');
      final QariAudioResult result = await pending;
      await pumpEventQueue();

      expect(result.status, isNot(QariAudioStatus.loading));
      expect(
        players,
        isEmpty,
        reason: 'permintaan yang dibatalkan tidak boleh membuat player',
      );
      expect(service.state.status, QariAudioStatus.idle);
    },
  );

  test(
    'dispose during a pending lookup never notifies or leaks a player',
    () async {
      final Completer<String?> gate = Completer<String?>();
      final List<_FakePlayer> players = <_FakePlayer>[];
      final QariAudioService service = _service(
        store: _GatedStore(gate),
        players: players,
      );
      int notifications = 0;
      service.addListener(() => notifications++);

      final Future<QariAudioResult> pending = service.toggle(
        verse: _verse,
        qariId: 'qari-001',
        qariName: _qariName,
      );
      await pumpEventQueue();
      expect(notifications, greaterThan(0));

      service.dispose();
      final int afterDispose = notifications;
      gate.complete('/tmp/qari/1_1.aac');
      final QariAudioResult result = await pending;
      await pumpEventQueue();

      expect(players, isEmpty);
      expect(result.status, isNot(QariAudioStatus.loading));
      expect(
        notifications,
        afterDispose,
        reason: 'state tidak boleh berubah setelah service dibuang',
      );

      // Service yang sudah dibuang menjawab dengan error yang jelas, bukan
      // exception atau status loading menggantung.
      final QariAudioResult late = await service.toggle(
        verse: _verse,
        qariId: 'qari-001',
        qariName: _qariName,
      );
      expect(late.status, QariAudioStatus.error);
      expect(late.message, contains('ditutup'));
      expect(players, isEmpty);
    },
  );

  test('late completion after stop cannot resurrect playback state', () async {
    final List<_FakePlayer> players = <_FakePlayer>[];
    final QariAudioService service = _service(
      store: _FakeStore('/tmp/qari/1_1.aac'),
      players: players,
    );
    addTearDown(service.dispose);

    await service.toggle(
      verse: _verse,
      qariId: 'qari-001',
      qariName: _qariName,
    );
    expect(service.state.status, QariAudioStatus.playing);

    await service.stop();
    final _FakePlayer player = players.single;

    // Event dari player yang sudah dilepas (mis. decoder tertinggal) harus
    // diabaikan, bukan mengubah indikator menjadi "Putar Ulang".
    player.emitCompleted();
    player.emitError(StateError('late decoder failure'));
    await pumpEventQueue();

    expect(service.state.status, QariAudioStatus.idle);
    expect(player.disposed, isTrue);
  });

  test('cleanup failures still yield a retryable error state', () async {
    final List<_FakePlayer> players = <_FakePlayer>[];
    final QariAudioService service = QariAudioService(
      localStore: _FakeStore('/tmp/qari/1_1.aac'),
      resolveAsset: ({
        required String qariId,
        required String verseKey,
      }) async => null,
      playerFactory: () {
        final _FakePlayer player = _FakePlayer(
          failCleanup: true,
          errorOnPlay: true,
        );
        players.add(player);
        return player;
      },
    );
    addTearDown(service.dispose);

    final QariAudioResult first = await service.toggle(
      verse: _verse,
      qariId: 'qari-001',
      qariName: _qariName,
    );
    await pumpEventQueue();

    expect(first.status, isNot(QariAudioStatus.playing));
    expect(service.state.status, QariAudioStatus.error);
    expect(players.single.disposed, isTrue);

    // stop/dispose yang melempar tidak boleh memblokir percobaan berikutnya.
    final QariAudioResult retry = await service.toggle(
      verse: _verse,
      qariId: 'qari-001',
      qariName: _qariName,
    );
    await pumpEventQueue();
    expect(players, hasLength(2));
    expect(retry.status, isNot(QariAudioStatus.playing));
    expect(service.state.status, QariAudioStatus.error);
  });

  test(
    'asynchronous playback error releases the player and stays retryable',
    () async {
      final List<_FakePlayer> players = <_FakePlayer>[];
      final QariAudioService service = _service(
        store: _FakeStore('/tmp/qari/1_1.aac'),
        players: players,
      );
      addTearDown(service.dispose);

      await service.toggle(
        verse: _verse,
        qariId: 'qari-001',
        qariName: _qariName,
      );
      expect(service.state.status, QariAudioStatus.playing);

      players.single.emitError(StateError('stream decoder failure'));
      await pumpEventQueue();

      expect(service.state.status, QariAudioStatus.error);
      expect(service.state.message, contains('Gagal memutar'));
      expect(players.single.disposed, isTrue);

      final QariAudioResult retry = await service.toggle(
        verse: _verse,
        qariId: 'qari-001',
        qariName: _qariName,
      );
      expect(retry.status, QariAudioStatus.playing);
      expect(players, hasLength(2));
      expect(players.last.disposed, isFalse);
    },
  );
}

QariAudioService _service({
  required QariLocalAudioStore store,
  required List<_FakePlayer> players,
}) {
  return QariAudioService(
    localStore: store,
    resolveAsset: ({required String qariId, required String verseKey}) async =>
        null,
    playerFactory: () {
      final _FakePlayer player = _FakePlayer();
      players.add(player);
      return player;
    },
  );
}

class _FakeStore implements QariLocalAudioStore {
  _FakeStore(this.path);

  final String? path;

  @override
  Future<String?> findExisting({
    required String qariId,
    required int? surahNumber,
    required String surahName,
    required int ayah,
  }) async {
    return path;
  }

  @override
  Future<String?> cacheAsset(
    QariAudioAsset asset, {
    required String qariId,
    required int? surahNumber,
    required String surahName,
    required int ayah,
  }) async {
    return path;
  }
}

class _GatedStore extends _FakeStore {
  _GatedStore(this.gate) : super(null);

  final Completer<String?> gate;

  @override
  Future<String?> findExisting({
    required String qariId,
    required int? surahNumber,
    required String surahName,
    required int ayah,
  }) {
    return gate.future;
  }
}

class _FakePlayer implements QariAudioPlayer {
  _FakePlayer({this.failCleanup = false, this.errorOnPlay = false});

  final bool failCleanup;
  final bool errorOnPlay;
  final StreamController<void> _completed = StreamController<void>.broadcast();
  final StreamController<Object> _errors = StreamController<Object>.broadcast();

  bool disposed = false;

  @override
  Stream<void> get completed => _completed.stream;

  @override
  Stream<Object> get errors => _errors.stream;

  void emitCompleted() {
    if (!_completed.isClosed) {
      _completed.add(null);
    }
  }

  void emitError(Object error) {
    if (!_errors.isClosed) {
      _errors.add(error);
    }
  }

  @override
  Future<void> setFilePath(String path) async {}

  @override
  Future<void> play() async {
    if (errorOnPlay) {
      emitError(StateError('instant decoder failure'));
    }
  }

  @override
  Future<void> pause() async {}

  @override
  Future<void> stop() async {
    if (failCleanup) {
      throw StateError('stop failed');
    }
  }

  @override
  Future<void> dispose() async {
    if (disposed) {
      return;
    }
    disposed = true;
    if (failCleanup) {
      throw StateError('dispose failed');
    }
    await _completed.close();
    await _errors.close();
  }
}
