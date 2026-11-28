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
  id: '2:3',
  juz: 1,
  surah: 'Al-Baqarah',
  surahNumber: 2,
  ayah: 3,
  arabic: 'الَّذِينَ يُؤْمِنُونَ',
  translation: 'Mereka yang beriman.',
);

const String _qariName = 'Mishari Al-Ajamy';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'rapid alternating play requests keep exactly one live player',
    () async {
      final List<_FakePlayer> players = <_FakePlayer>[];
      final QariAudioService service = _service(
        players: players,
        store: _FakeStore(existingPath: '/tmp/qari/1_1.aac'),
      );
      addTearDown(service.dispose);

      // 20 permintaan dipicu tanpa menunggu satu pun selesai: meniru ketukan
      // cepat pada tombol murottal/ayat sebelum status loading sempat tampil.
      final List<Future<QariAudioResult>> requests = <Future<QariAudioResult>>[
        for (int i = 0; i < 20; i++)
          service.toggle(
            verse: i.isEven ? _verse1 : _verse2,
            qariId: 'qari-001',
            qariName: _qariName,
          ),
      ];
      final List<QariAudioResult> results = await Future.wait(requests);

      expect(
        results.where(
          (QariAudioResult r) => r.status == QariAudioStatus.playing,
        ),
        hasLength(1),
      );
      expect(service.state.status, QariAudioStatus.playing);
      expect(
        service.state.verseId,
        _verse2.id,
        reason: 'permintaan terakhir menang',
      );
      expect(
        players.where((_FakePlayer player) => !player.disposed),
        hasLength(1),
        reason: 'hanya satu player yang boleh hidup',
      );
      expect(players.last.disposed, isFalse);
    },
  );

  test('rapid stop requests are idempotent and stop the player once', () async {
    final List<_FakePlayer> players = <_FakePlayer>[];
    final QariAudioService service = _service(
      players: players,
      store: _FakeStore(existingPath: '/tmp/qari/1_1.aac'),
    );
    addTearDown(service.dispose);

    await service.toggle(
      verse: _verse1,
      qariId: 'qari-001',
      qariName: _qariName,
    );
    expect(service.state.status, QariAudioStatus.playing);

    await Future.wait(<Future<void>>[
      for (int i = 0; i < 10; i++) service.stop(),
    ]);

    expect(players.single.stopCalls, 1);
    expect(players.single.disposed, isTrue);
    expect(service.state.status, QariAudioStatus.idle);

    // Service tetap dapat dipakai setelah badai stop.
    final QariAudioResult replay = await service.toggle(
      verse: _verse2,
      qariId: 'qari-001',
      qariName: _qariName,
    );
    expect(replay.status, QariAudioStatus.playing);
    expect(players, hasLength(2));
  });

  test('instant completion during play never reports a dead player', () async {
    final List<_FakePlayer> players = <_FakePlayer>[];
    final QariAudioService service = _service(
      players: players,
      store: _FakeStore(existingPath: '/tmp/qari/1_1.aac'),
      completeOnPlay: true,
    );
    addTearDown(service.dispose);

    final QariAudioResult result = await service.toggle(
      verse: _verse1,
      qariId: 'qari-001',
      qariName: _qariName,
    );
    await pumpEventQueue();

    expect(result.status, isNot(QariAudioStatus.playing));
    expect(service.state.status, QariAudioStatus.completed);
    expect(players.single.disposed, isTrue);

    // Indikator selesai harus bisa diputar ulang tanpa player hantu.
    final QariAudioResult replay = await service.toggle(
      verse: _verse1,
      qariId: 'qari-001',
      qariName: _qariName,
    );
    await pumpEventQueue();
    expect(replay.status, isNot(QariAudioStatus.playing));
    expect(service.state.status, QariAudioStatus.completed);
  });

  test(
    'synchronous playback error during play leaves a retryable state',
    () async {
      final List<_FakePlayer> players = <_FakePlayer>[];
      final QariAudioService service = _service(
        players: players,
        store: _FakeStore(existingPath: '/tmp/qari/1_1.aac'),
        errorOnPlay: true,
      );
      addTearDown(service.dispose);

      final QariAudioResult result = await service.toggle(
        verse: _verse1,
        qariId: 'qari-001',
        qariName: _qariName,
      );
      await pumpEventQueue();

      expect(result.status, isNot(QariAudioStatus.playing));
      expect(service.state.status, QariAudioStatus.error);
      expect(service.state.message, contains('Gagal memutar'));
      expect(players.single.disposed, isTrue);

      final QariAudioResult retry = await service.toggle(
        verse: _verse1,
        qariId: 'qari-001',
        qariName: _qariName,
      );
      await pumpEventQueue();
      expect(retry.status, isNot(QariAudioStatus.playing));
      expect(service.state.status, QariAudioStatus.error);
      expect(
        players,
        hasLength(2),
        reason: 'setiap percobaan memakai player baru',
      );
    },
  );

  test('repeated missing-audio requests never create a player', () async {
    final List<_FakePlayer> players = <_FakePlayer>[];
    final QariAudioService service = _service(
      players: players,
      store: _FakeStore(),
    );
    addTearDown(service.dispose);

    // Berturut-turut: setiap permintaan harus melaporkan missing secara jujur
    // beserta ayat yang diminta, bukan status ayat lama.
    for (int i = 0; i < 8; i++) {
      final QuranVerse verse = i.isEven ? _verse1 : _verse2;
      final QariAudioResult result = await service.toggle(
        verse: verse,
        qariId: 'qari-001',
        qariName: _qariName,
      );
      expect(result.status, QariAudioStatus.missing);
      expect(service.state.verseId, verse.id);
      expect(service.state.status, QariAudioStatus.missing);
    }
    expect(
      players,
      isEmpty,
      reason: 'berkas tidak ada tidak boleh membuat player',
    );

    // Burst tanpa await: hanya permintaan terakhir yang menentukan status.
    await Future.wait(<Future<QariAudioResult>>[
      for (int i = 0; i < 8; i++)
        service.toggle(
          verse: i.isEven ? _verse1 : _verse2,
          qariId: 'qari-001',
          qariName: _qariName,
        ),
    ]);
    expect(service.state.status, QariAudioStatus.missing);
    expect(service.state.verseId, _verse2.id);
    expect(players, isEmpty);

    await service.stop();
    expect(service.state.status, QariAudioStatus.idle);
    expect(players, isEmpty);
  });
}

QariAudioService _service({
  required List<_FakePlayer> players,
  required _FakeStore store,
  bool completeOnPlay = false,
  bool errorOnPlay = false,
}) {
  return QariAudioService(
    localStore: store,
    resolveAsset: ({required String qariId, required String verseKey}) async =>
        null,
    playerFactory: () {
      final _FakePlayer player = _FakePlayer(
        completeOnPlay: completeOnPlay,
        errorOnPlay: errorOnPlay,
      );
      players.add(player);
      return player;
    },
  );
}

class _FakeStore implements QariLocalAudioStore {
  _FakeStore({this.existingPath});

  String? existingPath;

  @override
  Future<String?> findExisting({
    required String qariId,
    required int? surahNumber,
    required String surahName,
    required int ayah,
  }) async {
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
    return null;
  }
}

class _FakePlayer implements QariAudioPlayer {
  _FakePlayer({this.completeOnPlay = false, this.errorOnPlay = false});

  final bool completeOnPlay;
  final bool errorOnPlay;
  final StreamController<void> _completed = StreamController<void>.broadcast();
  final StreamController<Object> _errors = StreamController<Object>.broadcast();

  int playCalls = 0;
  int pauseCalls = 0;
  int stopCalls = 0;
  bool disposed = false;

  @override
  Stream<void> get completed => _completed.stream;

  @override
  Stream<Object> get errors => _errors.stream;

  @override
  Future<void> setFilePath(String path) async {}

  @override
  Future<void> play() async {
    playCalls++;
    // Event dikirim saat play() dipanggil: handler service dapat berjalan
    // sebelum Future play() selesai (audio sangat pendek / decoder gagal).
    if (completeOnPlay) {
      _completed.add(null);
    }
    if (errorOnPlay) {
      _errors.add(StateError('instant decoder failure'));
    }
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
