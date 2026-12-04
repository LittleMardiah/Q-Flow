import 'dart:async';

import 'package:just_audio/just_audio.dart';

/// Kontrak minimal pemutar satu berkas audio Qari.
///
/// `play()` sengaja tidak menunggu playback selesai. Pada just_audio Future
/// tersebut baru selesai ketika audio berakhir; menunggunya akan membuat UI
/// tampak "loading" selama seluruh murottal diputar.
abstract class QariAudioPlayer {
  Future<void> setFilePath(String path);

  Future<void> play();

  Future<void> pause();

  Future<void> stop();

  Future<void> dispose();

  Stream<void> get completed;

  Stream<Object> get errors;
}

/// Adapter produksi. Satu instance membungkus satu AudioPlayer native.
class JustAudioQariPlayer implements QariAudioPlayer {
  JustAudioQariPlayer() : _player = AudioPlayer();

  final AudioPlayer _player;
  final StreamController<Object> _errors = StreamController<Object>.broadcast();
  bool _disposed = false;

  @override
  Stream<void> get completed => _player.playerStateStream.where(
    (PlayerState state) => state.processingState == ProcessingState.completed,
  );

  @override
  Stream<Object> get errors => _errors.stream;

  @override
  Future<void> setFilePath(String path) {
    if (path.startsWith('https://') || path.startsWith('http://')) {
      return _player.setUrl(path);
    }
    return _player.setFilePath(path);
  }

  @override
  Future<void> play() async {
    // Future play() selesai saat playback berakhir, bukan saat mulai.
    // Error tetap diteruskan ke service melalui stream.
    unawaited(
      _player.play().catchError((Object error) {
        if (!_errors.isClosed) {
          _errors.add(error);
        }
      }),
    );
  }

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> stop() => _player.stop();

  @override
  Future<void> dispose() async {
    if (_disposed) {
      return;
    }
    _disposed = true;
    await _player.dispose();
    await _errors.close();
  }
}
