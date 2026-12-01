import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../domain/entities/qflow_content.dart';
import 'qari_audio_catalog.dart';
import 'qari_audio_player.dart';
import 'qari_local_audio_store.dart';

enum QariAudioStatus {
  idle,
  loading,
  playing,
  paused,
  completed,
  missing,
  error,
}

@immutable
class QariAudioState {
  final String? verseId;
  final String? qariId;
  final QariAudioStatus status;
  final String? message;

  const QariAudioState({
    this.verseId,
    this.qariId,
    this.status = QariAudioStatus.idle,
    this.message,
  });
}

@immutable
class QariAudioResult {
  final QariAudioStatus status;
  final String? message;

  const QariAudioResult(this.status, [this.message]);
}

typedef QariAssetLookup = Future<QariAudioAsset?> Function({
  required String qariId,
  required String verseKey,
});

/// Satu pemilik playback Qari untuk satu layar.
///
/// - Hanya ada satu player aktif; memulai ayat lain menghentikan dan membuang
///   player lama terlebih dahulu.
/// - Future `play()` tidak ditunggu sampai audio selesai.
/// - Penyelesaian/kesalahan dinormalisasi menjadi state yang dapat dibaca UI.
/// - Berkas yang tidak ada tidak pernah diganti audio palsu.
class QariAudioService extends ChangeNotifier {
  QariAudioService({
    QariAssetLookup? resolveAsset,
    QariLocalAudioStore? localStore,
    QariAudioPlayer Function()? playerFactory,
  }) : _resolveAsset = resolveAsset ?? QariAudioCatalog().find,
       _localStore = localStore ?? FileQariLocalAudioStore(),
       _playerFactory = playerFactory ?? JustAudioQariPlayer.new;

  final QariAssetLookup _resolveAsset;
  final QariLocalAudioStore _localStore;
  final QariAudioPlayer Function() _playerFactory;

  QariAudioState _state = const QariAudioState();
  QariAudioState get state => _state;

  QariAudioPlayer? _player;
  Future<void>? _releaseFuture;
  StreamSubscription<void>? _completionSubscription;
  StreamSubscription<Object>? _errorSubscription;
  int _token = 0;
  bool _disposed = false;

  Future<QariAudioResult> toggle({
    required QuranVerse verse,
    required String qariId,
    required String qariName,
  }) async {
    if (_disposed) {
      return const QariAudioResult(
        QariAudioStatus.error,
        'Pemutar audio sudah ditutup.',
      );
    }
    final QariAudioState current = _state;
    // Pergantian Qari pada ayat yang sama adalah pemutaran baru, bukan
    // pause/resume. Tanpa membandingkan qariId, audio Qari lama akan berlanjut
    // (atau resume) walau kartu sudah memakai Qari baru.
    final bool sameSelection =
        current.verseId == verse.id && current.qariId == qariId;
    if (sameSelection && current.status == QariAudioStatus.loading) {
      return QariAudioResult(current.status, current.message);
    }
    if (sameSelection && current.status == QariAudioStatus.playing) {
      return _pause();
    }
    if (sameSelection &&
        current.status == QariAudioStatus.paused &&
        _player != null) {
      return _resume();
    }
    return _start(verse: verse, qariId: qariId, qariName: qariName);
  }

  Future<QariAudioResult> _start({
    required QuranVerse verse,
    required String qariId,
    required String qariName,
  }) async {
    final int token = ++_token;
    await _releasePlayer();
    if (_disposed || token != _token) {
      return QariAudioResult(_state.status, _state.message);
    }

    _setState(
      QariAudioState(
        verseId: verse.id,
        qariId: qariId,
        status: QariAudioStatus.loading,
      ),
    );

    QariAudioPlayer? player;
    try {
      String? path = await _localStore.findExisting(
        qariId: qariId,
        surahNumber: verse.surahNumber,
        surahName: verse.surah,
        ayah: verse.ayah,
      );
      if (!_isCurrent(token)) {
        return _cancelledResult();
      }

      if (path == null) {
        final QariAudioAsset? asset = await _resolveAsset(
          qariId: qariId,
          verseKey: verse.audioKey,
        );
        if (!_isCurrent(token)) {
          return _cancelledResult();
        }
        if (asset != null) {
          path = await _localStore.cacheAsset(
            asset,
            qariId: qariId,
            surahNumber: verse.surahNumber,
            surahName: verse.surah,
            ayah: verse.ayah,
          );
          if (!_isCurrent(token)) {
            return _cancelledResult();
          }
        }
      }

      if (path == null || path.isEmpty) {
        final String message =
            'Murottal $qariName untuk ${verse.reference} belum tersedia '
            'di perangkat.';
        _setState(
          QariAudioState(
            verseId: verse.id,
            qariId: qariId,
            status: QariAudioStatus.missing,
            message: message,
          ),
        );
        return QariAudioResult(QariAudioStatus.missing, message);
      }

      final QariAudioPlayer activePlayer = _playerFactory();
      player = activePlayer;
      _player = activePlayer;
      await activePlayer.setFilePath(path);
      if (!_isCurrent(token)) {
        if (identical(_player, activePlayer)) {
          await _releasePlayer();
        }
        return _cancelledResult();
      }

      _completionSubscription = activePlayer.completed.listen((_) {
        _handleCompleted(token, activePlayer);
      });
      _errorSubscription = activePlayer.errors.listen((Object error) {
        _handlePlaybackError(token, activePlayer, error);
      });

      await activePlayer.play();
      // Player dapat menyelesaikan/mengalami error secara sinkron saat
      // `play()` dipanggil (berkas sangat pendek atau decoder langsung gagal).
      // Handler sudah melepas player pada kasus itu; jangan menimpa status
      // akhirnya dengan "playing" yang menunjuk player yang sudah dibuang.
      if (!_isCurrent(token) || !identical(_player, activePlayer)) {
        if (identical(_player, activePlayer)) {
          await _releasePlayer();
        }
        return _cancelledResult();
      }

      _setState(
        QariAudioState(
          verseId: verse.id,
          qariId: qariId,
          status: QariAudioStatus.playing,
        ),
      );
      return const QariAudioResult(QariAudioStatus.playing);
    } catch (_) {
      if (identical(_player, player)) {
        await _releasePlayer();
      }
      if (!_isCurrent(token)) {
        return _cancelledResult();
      }
      final String message =
          'Gagal memutar murottal ${verse.reference}. '
          'Berkas audio mungkin rusak atau tidak dapat dibaca.';
      _setState(
        QariAudioState(
          verseId: verse.id,
          qariId: qariId,
          status: QariAudioStatus.error,
          message: message,
        ),
      );
      return QariAudioResult(QariAudioStatus.error, message);
    }
  }

  Future<QariAudioResult> _pause() async {
    final int token = _token;
    final QariAudioPlayer? player = _player;
    if (player == null) {
      // Status tidak boleh menjanjikan playback yang tidak punya player;
      // indikator harus kembali netral agar tombol tidak macet di "Hentikan".
      _setState(const QariAudioState());
      return const QariAudioResult(QariAudioStatus.idle);
    }
    try {
      await player.pause();
      if (!_isCurrent(token) || !identical(_player, player)) {
        return _cancelledResult();
      }
      _setState(
        QariAudioState(
          verseId: _state.verseId,
          qariId: _state.qariId,
          status: QariAudioStatus.paused,
        ),
      );
      return const QariAudioResult(QariAudioStatus.paused);
    } catch (_) {
      if (!_isCurrent(token) || !identical(_player, player)) {
        return _cancelledResult();
      }
      await _releasePlayer();
      return _fail('Gagal menghentikan murottal.');
    }
  }

  Future<QariAudioResult> _resume() async {
    final int token = _token;
    final QariAudioPlayer? player = _player;
    if (player == null) {
      _setState(const QariAudioState());
      return const QariAudioResult(QariAudioStatus.idle);
    }
    try {
      await player.play();
      if (!_isCurrent(token) || !identical(_player, player)) {
        return _cancelledResult();
      }
      _setState(
        QariAudioState(
          verseId: _state.verseId,
          qariId: _state.qariId,
          status: QariAudioStatus.playing,
        ),
      );
      return const QariAudioResult(QariAudioStatus.playing);
    } catch (_) {
      if (!_isCurrent(token) || !identical(_player, player)) {
        return _cancelledResult();
      }
      await _releasePlayer();
      return _fail('Gagal melanjutkan murottal.');
    }
  }

  Future<void> stop() async {
    _token++;
    // UI langsung kembali idle; cleanup player tetap ditunggu oleh pemanggil
    // dan oleh start berikutnya sebelum playback baru dimulai.
    _setState(const QariAudioState());
    await _releasePlayer();
  }

  Future<QariAudioResult> _fail(String message) async {
    _setState(
      QariAudioState(
        verseId: _state.verseId,
        qariId: _state.qariId,
        status: QariAudioStatus.error,
        message: message,
      ),
    );
    return QariAudioResult(QariAudioStatus.error, message);
  }

  void _handleCompleted(int token, QariAudioPlayer player) {
    if (!_isCurrent(token) || !identical(_player, player)) {
      return;
    }
    _setState(
      QariAudioState(
        verseId: _state.verseId,
        qariId: _state.qariId,
        status: QariAudioStatus.completed,
      ),
    );
    unawaited(_releasePlayer());
  }

  void _handlePlaybackError(int token, QariAudioPlayer player, Object error) {
    if (!_isCurrent(token) || !identical(_player, player)) {
      return;
    }
    final String reference = _state.verseId == null
        ? 'ayat ini'
        : 'ayat ${_state.verseId}';
    _setState(
      QariAudioState(
        verseId: _state.verseId,
        qariId: _state.qariId,
        status: QariAudioStatus.error,
        message: 'Gagal memutar murottal $reference: $error',
      ),
    );
    unawaited(_releasePlayer());
  }

  bool _isCurrent(int token) => !_disposed && token == _token;

  QariAudioResult _cancelledResult() {
    return QariAudioResult(_state.status, _state.message);
  }

  void _setState(QariAudioState next) {
    if (_disposed) {
      return;
    }
    _state = next;
    notifyListeners();
  }

  /// Cleanup diserialisasi agar playback baru tidak dimulai sebelum player
  /// lama benar-benar berhenti. Handler stream lama tetap dilindungi token.
  Future<void> _releasePlayer() {
    final Future<void>? existing = _releaseFuture;
    if (existing != null) {
      return existing;
    }
    final Future<void> release = _performRelease();
    _releaseFuture = release;
    unawaited(
      release.whenComplete(() {
        if (identical(_releaseFuture, release)) {
          _releaseFuture = null;
        }
      }),
    );
    return release;
  }

  Future<void> _performRelease() async {
    final QariAudioPlayer? player = _player;
    _player = null;

    final StreamSubscription<void>? completion = _completionSubscription;
    _completionSubscription = null;
    if (completion != null) {
      // Jangan blokir playback baru hanya untuk menunggu pembatalan stream.
      // Handler lama sudah dilindungi token + identitas player.
      unawaited(completion.cancel());
    }

    final StreamSubscription<Object>? error = _errorSubscription;
    _errorSubscription = null;
    if (error != null) {
      unawaited(error.cancel());
    }

    if (player == null) {
      return;
    }
    try {
      await player.stop();
    } catch (_) {
      // Player mungkin sudah selesai/terbuang; dispose tetap dijalankan.
    }
    try {
      await player.dispose();
    } catch (_) {
      // Jangan biarkan kegagalan cleanup membuat aplikasi crash.
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _token++;
    // Pemanggil yang masih menunggu permintaan tertunda membaca state ini.
    // Setelah service dibuang, status tidak boleh tetap "loading" seolah
    // pemutaran masih berjalan.
    _state = const QariAudioState();
    final StreamSubscription<void>? completion = _completionSubscription;
    _completionSubscription = null;
    if (completion != null) {
      unawaited(completion.cancel());
    }
    final StreamSubscription<Object>? error = _errorSubscription;
    _errorSubscription = null;
    if (error != null) {
      unawaited(error.cancel());
    }
    unawaited(_releasePlayer());
    super.dispose();
  }
}
