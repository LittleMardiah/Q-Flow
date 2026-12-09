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
  final int currentRepeat;
  final int targetRepeats;

  const QariAudioState({
    this.verseId,
    this.qariId,
    this.status = QariAudioStatus.idle,
    this.message,
    this.currentRepeat = 1,
    this.targetRepeats = 1,
  });
}

@immutable
class QariAudioResult {
  final QariAudioStatus status;
  final String? message;

  const QariAudioResult(this.status, [this.message]);
}

/// Sumber yang sudah dimuat lebih awal untuk ayat berikutnya (atau ayat yang
/// sama saat Loop 1 Ayat aktif). Hanya satu yang disimpan agar hemat memori.
class _PreparedPlayback {
  final String verseId;
  final String qariId;
  final QariAudioPlayer player;
  final String path;

  const _PreparedPlayback({
    required this.verseId,
    required this.qariId,
    required this.player,
    required this.path,
  });
}

typedef QariAssetLookup = Future<QariAudioAsset?> Function({
  required String qariId,
  required String verseKey,
});

typedef QariStreamUrlResolver = String? Function({
  required String qariId,
  required QuranVerse verse,
});

typedef QariStreamUrlsResolver = List<String> Function({
  required String qariId,
  required QuranVerse verse,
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
    this.resolveStreamUrl,
    this.resolveStreamUrls,
    QariLocalAudioStore? localStore,
    QariAudioPlayer Function()? playerFactory,
    this.repeatGap = const Duration(milliseconds: 650),
  }) : _resolveAsset = resolveAsset ?? QariAudioCatalog().find,
       _localStore = localStore ?? FileQariLocalAudioStore(),
       _playerFactory = playerFactory ?? JustAudioQariPlayer.new;

  final QariAssetLookup _resolveAsset;
  final QariStreamUrlResolver? resolveStreamUrl;
  final QariStreamUrlsResolver? resolveStreamUrls;
  final QariLocalAudioStore _localStore;
  final QariAudioPlayer Function() _playerFactory;
  final Duration repeatGap;

  QariAudioState _state = const QariAudioState();
  QariAudioState get state => _state;

  int _repeatCount = 1;
  int get repeatCount => _repeatCount;

  /// Mengatur jumlah pengulangan murojaah per ayat (1x, 2x, atau 3x).
  void setRepeatCount(int count) {
    final int clamped = count.clamp(1, 3);
    if (_repeatCount == clamped) {
      return;
    }
    _repeatCount = clamped;
    if (_state.status != QariAudioStatus.idle) {
      _setState(
        QariAudioState(
          verseId: _state.verseId,
          qariId: _state.qariId,
          status: _state.status,
          message: _state.message,
          currentRepeat: _currentRepeat.clamp(1, _repeatCount),
          targetRepeats: _repeatCount,
        ),
      );
    } else {
      notifyListeners();
    }
  }

  QariAudioPlayer? _player;
  Future<void>? _releaseFuture;
  StreamSubscription<void>? _completionSubscription;
  StreamSubscription<Object>? _errorSubscription;
  Timer? _repeatTimer;
  String? _activeFilePath;
  int _currentRepeat = 1;
  int _token = 0;
  int _prefetchToken = 0;
  bool _disposed = false;
  bool _loopSingleVerse = false;
  _PreparedPlayback? _prepared;
  QuranVerse? _activeVerse;
  String? _activeQariName;
  bool _prefetching = false;
  bool _prefetchFailed = false;
  int _activeSourceIndex = 0;

  /// Status ringan untuk umpan balik pemutar (tanpa mengubah state playback):
  /// apakah ayat berikutnya sedang disiapkan, gagal disiapkan, dan apakah
  /// sumber yang dipakai bukan kandidat pertama (CDN cadangan).
  bool get prefetching => _prefetching;
  bool get prefetchFailed => _prefetchFailed;
  int get activeSourceIndex => _activeSourceIndex;
  bool get usingFallbackSource => _activeSourceIndex > 0;

  /// True bila sumber aktif adalah aliran HTTPS (streaming), bukan berkas lokal.
  bool get streaming =>
      _activeFilePath != null && _isStreamPath(_activeFilePath!);

  /// Loop 1 Ayat: setelah ayat selesai, ayat yang sama diputar ulang tanpa
  /// menunggu perintah, memakai player yang sudah disiapkan lebih awal.
  bool get loopSingleVerse => _loopSingleVerse;

  void setLoopSingleVerse(bool value) {
    if (_loopSingleVerse == value) {
      return;
    }
    _loopSingleVerse = value;
    final QuranVerse? verse = _activeVerse;
    final String? qariId = _state.qariId;
    if (value &&
        verse != null &&
        qariId != null &&
        _state.status == QariAudioStatus.playing) {
      // Siapkan salinan ayat ini agar pengulangan berikutnya nyaris tanpa jeda.
      unawaited(prefetch(verse: verse, qariId: qariId));
    } else if (!value) {
      _prefetchToken++;
      unawaited(_disposePrepared());
    }
    if (!_disposed) {
      notifyListeners();
    }
  }

  /// Memuat sumber ayat berikutnya lebih awal sehingga perpindahan ayat hanya
  /// perlu `play()` pada player yang sudah siap.
  ///
  /// Kegagalan prefetch tidak pernah mengubah state pemutaran; fallback aman
  /// adalah memuat seperti biasa saat ayat itu benar-benar diminta.
  Future<void> prefetch({
    required QuranVerse verse,
    required String qariId,
  }) async {
    if (_disposed) {
      return;
    }
    final _PreparedPlayback? existing = _prepared;
    if (existing != null &&
        existing.verseId == verse.id &&
        existing.qariId == qariId) {
      return;
    }
    final int token = ++_prefetchToken;
    _prefetching = true;
    _prefetchFailed = false;
    _notifyStatus();
    await _disposePrepared();
    if (_disposed || token != _prefetchToken) {
      return;
    }
    List<String> candidates = const <String>[];
    try {
      candidates = await _resolveCandidates(verse: verse, qariId: qariId);
    } catch (_) {
      candidates = const <String>[];
    }
    if (candidates.isNotEmpty && !_disposed && token == _prefetchToken) {
      final QariAudioPlayer player = _playerFactory();
      try {
        await player.setFilePath(candidates.first);
        if (!_disposed && token == _prefetchToken) {
          _prepared = _PreparedPlayback(
            verseId: verse.id,
            qariId: qariId,
            player: player,
            path: candidates.first,
          );
        } else {
          await _disposePlayer(player);
        }
      } catch (_) {
        await _disposePlayer(player);
      }
    }
    if (token == _prefetchToken) {
      _prefetching = false;
      _prefetchFailed =
          _prepared == null ||
          _prepared!.verseId != verse.id ||
          _prepared!.qariId != qariId;
      _notifyStatus();
    }
  }

  void _notifyStatus() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  _PreparedPlayback? _takePrepared({
    required String verseId,
    required String qariId,
  }) {
    final _PreparedPlayback? prepared = _prepared;
    if (prepared == null ||
        prepared.verseId != verseId ||
        prepared.qariId != qariId) {
      return null;
    }
    _prepared = null;
    _prefetchToken++;
    return prepared;
  }

  Future<void> _disposePrepared() async {
    final _PreparedPlayback? prepared = _prepared;
    _prepared = null;
    if (prepared == null) {
      return;
    }
    await _disposePlayer(prepared.player);
  }

  Future<void> _disposePlayer(QariAudioPlayer player) async {
    try {
      await player.stop();
    } catch (_) {
      // Player mungkin belum pernah mulai; dispose tetap dijalankan.
    }
    try {
      await player.dispose();
    } catch (_) {
      // Kegagalan cleanup prefetch tidak boleh menjatuhkan pemutaran utama.
    }
  }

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
    _cancelRepeatTimer();
    _activeFilePath = null;
    _currentRepeat = 1;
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
    bool usingStream = false;
    _activeSourceIndex = 0;
    // Sumber yang sudah dimuat lebih awal (prefetch) dipakai tanpa memuat ulang.
    final _PreparedPlayback? prepared = _takePrepared(
      verseId: verse.id,
      qariId: qariId,
    );
    if (prepared == null) {
      await _disposePrepared();
    }
    try {
      String? loadedPath;
      QariAudioPlayer? activePlayer;
      if (prepared != null) {
        player = prepared.player;
        activePlayer = prepared.player;
        loadedPath = prepared.path;
        _player = prepared.player;
        usingStream = _isStreamPath(prepared.path);
      } else {
        final List<String> candidates = await _resolveCandidates(
          verse: verse,
          qariId: qariId,
        );
        if (!_isCurrent(token)) {
          return _cancelledResult();
        }
        if (candidates.isEmpty) {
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
        usingStream = _isStreamPath(candidates.first);

        Object? lastError;
        for (
          int candidateIndex = 0;
          candidateIndex < candidates.length;
          candidateIndex++
        ) {
          final String candidate = candidates[candidateIndex];
          final QariAudioPlayer attemptPlayer = _playerFactory();
          player = attemptPlayer;
          _player = attemptPlayer;
          try {
            await attemptPlayer.setFilePath(candidate);
            if (!_isCurrent(token)) {
              if (identical(_player, attemptPlayer)) {
                await _releasePlayer();
              }
              return _cancelledResult();
            }
            activePlayer = attemptPlayer;
            loadedPath = candidate;
            _activeSourceIndex = candidateIndex;
            lastError = null;
            break;
          } catch (error) {
            lastError = error;
            if (identical(_player, attemptPlayer)) {
              await _releasePlayer();
            }
            if (!_isCurrent(token)) {
              return _cancelledResult();
            }
          }
        }

        if (activePlayer == null || loadedPath == null) {
          throw lastError ?? StateError('Audio source unavailable');
        }
      }

      _attachPlayer(token, activePlayer);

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

      _activeFilePath = loadedPath;
      _activeVerse = verse;
      _activeQariName = qariName;
      _setState(
        QariAudioState(
          verseId: verse.id,
          qariId: qariId,
          status: QariAudioStatus.playing,
          currentRepeat: _currentRepeat,
          targetRepeats: _repeatCount,
        ),
      );
      if (_loopSingleVerse) {
        // Siapkan salinan ayat ini agar pengulangan berikutnya tanpa jeda.
        unawaited(prefetch(verse: verse, qariId: qariId));
      }
      return const QariAudioResult(QariAudioStatus.playing);
    } catch (_) {
      if (identical(_player, player)) {
        await _releasePlayer();
      }
      if (!_isCurrent(token)) {
        return _cancelledResult();
      }
      final String message = usingStream
          ? 'Gagal memutar aliran murottal $qariName (${verse.reference}). '
                'Periksa koneksi internet, izin audio browser, atau coba lagi.'
          : 'Gagal memutar murottal ${verse.reference}. '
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

  /// `true` bila ayat ini sudah tersedia sebagai berkas lokal (unduhan surah
  /// atau cache aset), sehingga pemutaran tidak memerlukan jaringan/dialog.
  Future<bool> hasLocalAudioFor({
    required String qariId,
    required QuranVerse verse,
  }) async {
    if (kIsWeb) {
      return false;
    }
    try {
      final String? path = await _localStore.findExisting(
        qariId: qariId,
        surahNumber: verse.surahNumber,
        surahName: verse.surah,
        ayah: verse.ayah,
      );
      return path != null && path.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  static bool _isStreamPath(String path) =>
      path.startsWith('http://') || path.startsWith('https://');

  /// Kandidat sumber audio berurutan: berkas lokal, aset bundel yang di-cache,
  /// lalu aliran HTTPS multi-CDN. Dilewati pada Web karena path_provider tidak
  /// tersedia di sana.
  Future<List<String>> _resolveCandidates({
    required QuranVerse verse,
    required String qariId,
  }) async {
    final bool hasStreamResolver =
        resolveStreamUrls != null || resolveStreamUrl != null;
    String? path;
    try {
      if (!kIsWeb) {
        try {
          path = await _localStore.findExisting(
            qariId: qariId,
            surahNumber: verse.surahNumber,
            surahName: verse.surah,
            ayah: verse.ayah,
          );
        } catch (_) {
          if (!hasStreamResolver) {
            rethrow;
          }
          path = null;
        }
        if (path == null) {
          final QariAudioAsset? asset = await _resolveAsset(
            qariId: qariId,
            verseKey: verse.audioKey,
          );
          if (asset != null) {
            try {
              path = await _localStore.cacheAsset(
                asset,
                qariId: qariId,
                surahNumber: verse.surahNumber,
                surahName: verse.surah,
                ayah: verse.ayah,
              );
            } catch (_) {
              if (!hasStreamResolver) {
                rethrow;
              }
              path = null;
            }
          }
        }
      }
    } catch (_) {
      if (!hasStreamResolver) {
        rethrow;
      }
      path = null;
    }

    final List<String> candidates = <String>[];
    if (path != null && path.isNotEmpty) {
      candidates.add(path);
      return candidates;
    }
    final List<String>? multi = resolveStreamUrls?.call(
      qariId: qariId,
      verse: verse,
    );
    if (multi != null) {
      for (final String url in multi) {
        if (url.isNotEmpty && !candidates.contains(url)) {
          candidates.add(url);
        }
      }
    }
    final String? single = resolveStreamUrl?.call(qariId: qariId, verse: verse);
    if (single != null && single.isNotEmpty && !candidates.contains(single)) {
      candidates.add(single);
    }
    return candidates;
  }

  void _attachPlayer(int token, QariAudioPlayer player) {
    _completionSubscription = player.completed.listen((_) {
      _handleCompleted(token, player);
    });
    _errorSubscription = player.errors.listen((Object error) {
      _handlePlaybackError(token, player, error);
    });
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
    _prefetchToken++;
    _cancelRepeatTimer();
    _activeSourceIndex = 0;
    _prefetching = false;
    _prefetchFailed = false;
    _activeFilePath = null;
    _currentRepeat = 1;
    _activeVerse = null;
    _activeQariName = null;
    // UI langsung kembali idle; cleanup player tetap ditunggu oleh pemanggil
    // dan oleh start berikutnya sebelum playback baru dimulai.
    _setState(const QariAudioState());
    await _releasePlayer();
    await _disposePrepared();
  }

  void _cancelRepeatTimer() {
    _repeatTimer?.cancel();
    _repeatTimer = null;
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
    final String? filePath = _activeFilePath;
    final String? verseId = _state.verseId;
    final String? qariId = _state.qariId;
    final QuranVerse? verse = _activeVerse;
    final String? qariName = _activeQariName;
    // Loop 1 Ayat: putar ulang ayat yang sama memakai salinan yang sudah
    // disiapkan, tanpa menunggu jeda antar pengulangan.
    if (_loopSingleVerse &&
        verse != null &&
        qariId != null &&
        qariName != null) {
      _currentRepeat = 1;
      _setState(
        QariAudioState(
          verseId: verseId,
          qariId: qariId,
          status: QariAudioStatus.loading,
          currentRepeat: 1,
          targetRepeats: _repeatCount,
        ),
      );
      unawaited(_start(verse: verse, qariId: qariId, qariName: qariName));
      return;
    }
    if (_currentRepeat < _repeatCount &&
        filePath != null &&
        verseId != null &&
        qariId != null) {
      _currentRepeat++;
      final int nextRepeat = _currentRepeat;
      _setState(
        QariAudioState(
          verseId: verseId,
          qariId: qariId,
          status: QariAudioStatus.loading,
          currentRepeat: nextRepeat,
          targetRepeats: _repeatCount,
        ),
      );
      unawaited(_releasePlayer());
      _cancelRepeatTimer();
      _repeatTimer = Timer(repeatGap, () {
        unawaited(_replayAfterGap(token, filePath, verseId, qariId));
      });
      return;
    }
    _setState(
      QariAudioState(
        verseId: verseId,
        qariId: qariId,
        status: QariAudioStatus.completed,
        currentRepeat: _currentRepeat,
        targetRepeats: _repeatCount,
      ),
    );
    unawaited(_releasePlayer());
  }

  Future<void> _replayAfterGap(
    int token,
    String filePath,
    String verseId,
    String qariId,
  ) async {
    if (!_isCurrent(token)) {
      return;
    }
    await _releasePlayer();
    if (!_isCurrent(token)) {
      return;
    }
    QariAudioPlayer? player;
    try {
      final QariAudioPlayer activePlayer = _playerFactory();
      player = activePlayer;
      _player = activePlayer;
      await activePlayer.setFilePath(filePath);
      if (!_isCurrent(token)) {
        if (identical(_player, activePlayer)) {
          await _releasePlayer();
        }
        return;
      }
      _completionSubscription = activePlayer.completed.listen((_) {
        _handleCompleted(token, activePlayer);
      });
      _errorSubscription = activePlayer.errors.listen((Object error) {
        _handlePlaybackError(token, activePlayer, error);
      });
      await activePlayer.play();
      if (!_isCurrent(token) || !identical(_player, activePlayer)) {
        if (identical(_player, activePlayer)) {
          await _releasePlayer();
        }
        return;
      }
      _setState(
        QariAudioState(
          verseId: verseId,
          qariId: qariId,
          status: QariAudioStatus.playing,
          currentRepeat: _currentRepeat,
          targetRepeats: _repeatCount,
        ),
      );
    } catch (error) {
      if (identical(_player, player)) {
        await _releasePlayer();
      }
      if (!_isCurrent(token)) {
        return;
      }
      _setState(
        QariAudioState(
          verseId: verseId,
          qariId: qariId,
          status: QariAudioStatus.error,
          message: 'Gagal mengulang murottal ayat $verseId: $error',
          currentRepeat: _currentRepeat,
          targetRepeats: _repeatCount,
        ),
      );
    }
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
    _prefetchToken++;
    _cancelRepeatTimer();
    _activeFilePath = null;
    _activeVerse = null;
    _activeQariName = null;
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
    unawaited(_disposePrepared());
    super.dispose();
  }
}
