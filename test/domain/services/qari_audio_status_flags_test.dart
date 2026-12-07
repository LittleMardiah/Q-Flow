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

/// Putaran 85 — status ringan pemutar audio: sumber fallback, streaming,
/// prefetch berhasil/gagal, dan reset saat Stop. Semua getter ini yang dipakai
/// indikator UI (`mushaf-audio-status`) tanpa mengubah `QariAudioState`.
void main() {
  test('sumber kandidat kedua ditandai fallback dan streaming', () async {
    final QariAudioService service = QariAudioService(
      localStore: _EmptyStore(),
      resolveAsset: ({
        required String qariId,
        required String verseKey,
      }) async => null,
      resolveStreamUrls:
          ({required String qariId, required QuranVerse verse}) => <String>[
            'https://cdn-a.example/${verse.ayah}.mp3',
            'https://cdn-b.example/${verse.ayah}.mp3',
          ],
      playerFactory: () => _FakePlayer(failFirstCdn: true),
    );
    addTearDown(service.dispose);

    expect(service.usingFallbackSource, isFalse);
    expect(service.streaming, isFalse);

    final QariAudioResult result = await service.toggle(
      verse: _verse1,
      qariId: 'qari-test',
      qariName: 'Qari Uji',
    );

    expect(result.status, QariAudioStatus.playing);
    expect(service.activeSourceIndex, 1);
    expect(service.usingFallbackSource, isTrue);
    expect(service.streaming, isTrue);

    await service.stop();
    expect(service.activeSourceIndex, 0);
    expect(service.usingFallbackSource, isFalse);
    expect(service.streaming, isFalse);
    expect(service.prefetchFailed, isFalse);
    expect(service.prefetching, isFalse);
  });

  test('prefetch gagal ditandai tanpa mengubah pemutaran aktif', () async {
    final QariAudioService service = QariAudioService(
      localStore: _EmptyStore(),
      resolveAsset: ({
        required String qariId,
        required String verseKey,
      }) async => null,
      resolveStreamUrls:
          ({required String qariId, required QuranVerse verse}) => <String>[
            'https://cdn-a.example/${verse.ayah}.mp3',
            'https://cdn-b.example/${verse.ayah}.mp3',
          ],
      playerFactory: () => _FakePlayer(failFirstCdn: true),
    );
    addTearDown(service.dispose);

    await service.toggle(
      verse: _verse1,
      qariId: 'qari-test',
      qariName: 'Qari Uji',
    );
    expect(service.state.status, QariAudioStatus.playing);

    await service.prefetch(verse: _verse2, qariId: 'qari-test');

    expect(service.prefetching, isFalse);
    expect(service.prefetchFailed, isTrue);
    // Prefetch adalah optimisasi: status putar ayat aktif tidak berubah.
    expect(service.state.status, QariAudioStatus.playing);
    expect(service.state.verseId, '1:1');
  });

  test(
    'prefetch berhasil menandai siap dan memakai player tersimpan',
    () async {
      final List<_FakePlayer> players = <_FakePlayer>[];
      final QariAudioService service = QariAudioService(
        localStore: _EmptyStore(),
        resolveAsset: ({
          required String qariId,
          required String verseKey,
        }) async => null,
        resolveStreamUrls: ({
          required String qariId,
          required QuranVerse verse,
        }) => <String>['https://cdn-a.example/${verse.ayah}.mp3'],
        playerFactory: () {
          final _FakePlayer player = _FakePlayer();
          players.add(player);
          return player;
        },
      );
      addTearDown(service.dispose);

      await service.prefetch(verse: _verse2, qariId: 'qari-test');

      expect(service.prefetching, isFalse);
      expect(service.prefetchFailed, isFalse);
      expect(players, hasLength(1));

      final QariAudioResult result = await service.toggle(
        verse: _verse2,
        qariId: 'qari-test',
        qariName: 'Qari Uji',
      );

      expect(result.status, QariAudioStatus.playing);
      expect(service.state.verseId, '1:2');
      // Player hasil prefetch dipakai ulang, bukan membuat player baru.
      expect(players, hasLength(1));
      expect(players.single.loadedPaths, <String>[
        'https://cdn-a.example/2.mp3',
      ]);
    },
  );
}

class _EmptyStore implements QariLocalAudioStore {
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
  _FakePlayer({this.failFirstCdn = false});

  final bool failFirstCdn;
  final StreamController<void> _completed = StreamController<void>.broadcast();
  final StreamController<Object> _errors = StreamController<Object>.broadcast();
  final List<String> loadedPaths = <String>[];
  bool disposed = false;

  @override
  Stream<void> get completed => _completed.stream;

  @override
  Stream<Object> get errors => _errors.stream;

  @override
  Future<void> setFilePath(String path) async {
    if (failFirstCdn && path.contains('cdn-a')) {
      throw StateError('cdn-a unreachable');
    }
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
    await _completed.close();
    await _errors.close();
  }
}
