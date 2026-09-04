import 'dart:io';

import 'package:just_audio/just_audio.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../datasources/local/audio_storage.dart';

class AudioRepositoryImpl {
  AudioRepositoryImpl({
    required this.db,
    this.audioStorage,
  });

  final Database db;
  AudioStorage? audioStorage;
  AudioPlayer? _player;

  AudioPlayer? get player => _player;

  AudioPlayer? get currentPlayer => _player;

  Future<AudioStorage> _getStorage() async {
    audioStorage ??= await AudioStorage.create();
    return audioStorage!;
  }

  Future<String?> fetchQariAudio({
    required String cardId,
    required String qariId,
    required String surah,
    required int ayah,
  }) async {
    final AudioStorage storage = await _getStorage();

    final String relativePath = storage.getQariAudioPath(qariId, surah, ayah);
    if (await storage.fileExists(relativePath)) {
      return storage.getFullAudioPath(relativePath);
    }

    final List<Map<String, Object?>> rows = await db.query(
      'cards',
      columns: <String>['qari_audio_url'],
      where: 'id = ?',
      whereArgs: <Object?>[cardId],
      limit: 1,
    );

    if (rows.isNotEmpty) {
      final String? storedUrl = rows.first['qari_audio_url'] as String?;
      if (storedUrl != null && storedUrl.isNotEmpty) {
        if (File(storedUrl).existsSync()) {
          return storedUrl;
        }
      }
    }

    final List<Map<String, Object?>> qariRows = await db.query(
      'qaris',
      columns: <String>['local_storage_path'],
      where: 'id = ?',
      whereArgs: <Object?>[qariId],
      limit: 1,
    );

    if (qariRows.isNotEmpty) {
      final String? localPath = qariRows.first['local_storage_path'] as String?;
      if (localPath != null && localPath.isNotEmpty) {
        final String fullPath = p.join(
          localPath,
          '${surah.replaceAll(RegExp(r'[/\\:*?"<>|]'), '_')}_$ayah.aac',
        );
        if (File(fullPath).existsSync()) {
          return fullPath;
        }
      }
    }

    return null;
  }

  Future<void> initializeQariPlayer(String audioPath) async {
    await _player?.dispose();
    _player = AudioPlayer();
    try {
      await _player!.setFilePath(audioPath);
    } catch (e) {
      _player = null;
      rethrow;
    }
  }

  Future<void> play() async {
    if (_player != null) {
      await _player!.play();
    }
  }

  Future<void> pause() async {
    if (_player != null) {
      await _player!.pause();
    }
  }

  Future<void> stop() async {
    if (_player != null) {
      await _player!.stop();
    }
  }

  Future<void> seek(Duration position) async {
    if (_player != null) {
      await _player!.seek(position);
    }
  }

  Stream<Duration> get positionStream {
    if (_player != null) {
      return _player!.positionStream;
    }
    return const Stream.empty();
  }

  Stream<Duration?> get durationStream {
    if (_player != null) {
      return _player!.durationStream;
    }
    return const Stream.empty();
  }

  Stream<PlayerState> get playerStateStream {
    if (_player != null) {
      return _player!.playerStateStream;
    }
    return const Stream.empty();
  }

  bool get isPlaying {
    return _player?.playing ?? false;
  }

  Duration get currentPosition {
    return _player?.position ?? Duration.zero;
  }

  Duration? get duration {
    return _player?.duration;
  }

  Future<void> disposePlayer() async {
    if (_player != null) {
      await _player!.dispose();
      _player = null;
    }
  }

  Future<void> updateCardQari({
    required String cardId,
    required String qariId,
  }) async {
    final DateTime now = DateTime.now();
    final int nowUnix = now.millisecondsSinceEpoch ~/ 1000;
    final String nowIso = now.toIso8601String();

    await db.update(
      'cards',
      <String, Object?>{
        'qari_id': qariId,
        'updated_at': nowIso,
        'updated_at_unix': nowUnix,
      },
      where: 'id = ? AND is_deleted = 0',
      whereArgs: <Object?>[cardId],
    );
  }

  Future<void> saveRecording({
    required String filePath,
    required String cardId,
    required int durationMs,
    required int fileSizeBytes,
  }) async {
    final List<Map<String, Object?>> cardRows = await db.query(
      'cards',
      columns: <String>['user_id'],
      where: 'id = ?',
      whereArgs: <Object?>[cardId],
      limit: 1,
    );

    if (cardRows.isEmpty) {
      throw StateError('Card not found: $cardId');
    }

    final String userId = cardRows.first['user_id'] as String;
    final DateTime now = DateTime.now();
    final int nowUnix = now.millisecondsSinceEpoch ~/ 1000;
    final String nowIso = now.toIso8601String();

    final String audioId = const Uuid().v4();

    await db.insert('audio_files', <String, Object?>{
      'id': audioId,
      'card_id': cardId,
      'user_id': userId,
      'file_path': filePath,
      'file_size_bytes': fileSizeBytes,
      'duration_ms': durationMs,
      'audio_format': 'AAC',
      'sample_rate_hz': 44100,
      'bitrate_kbps': 64,
      'recorded_at': nowIso,
      'recorded_at_unix': nowUnix,
      'id_sync_status': 'local',
      'created_at': nowIso,
      'updated_at': nowIso,
      'created_at_unix': nowUnix,
      'updated_at_unix': nowUnix,
      'is_deleted': 0,
    });
  }
}
