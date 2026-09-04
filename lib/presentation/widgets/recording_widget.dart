import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:sqflite/sqflite.dart';

import '../../data/repositories/audio_repository_impl.dart';

class RecordingWidget extends StatefulWidget {
  final String cardId;
  final Database? db;
  final ValueChanged<String>? onRecordingComplete;

  const RecordingWidget({
    super.key,
    required this.cardId,
    this.db,
    this.onRecordingComplete,
  });

  @override
  State<RecordingWidget> createState() => _RecordingWidgetState();
}

class _RecordingWidgetState extends State<RecordingWidget> {
  static const Duration _maxDuration = Duration(minutes: 5);
  static const int _maxFileSizeBytes = 2 * 1024 * 1024 + 100 * 1024;

  final AudioRecorder _recorder = AudioRecorder();
  final Stopwatch _stopwatch = Stopwatch();
  Timer? _timer;
  bool _isRecording = false;
  bool _isProcessing = false;
  String? _error;
  Duration _elapsed = Duration.zero;

  @override
  void dispose() {
    _timer?.cancel();
    _stopwatch.stop();
    super.dispose();
  }

  Future<void> _startRecording() async {
    setState(() {
      _error = null;
    });

    final bool hasPermission = await _recorder.hasPermission();
    if (!hasPermission) {
      setState(() {
        _error = 'Microphone permission denied';
      });
      return;
    }

    if (await _recorder.isRecording()) {
      return;
    }

    try {
      final Directory docs = await getApplicationDocumentsDirectory();
      final Directory audioDir = Directory(p.join(docs.path, 'audio'));
      if (!audioDir.existsSync()) {
        await audioDir.create(recursive: true);
      }

      final String timestamp = DateTime.now().microsecondsSinceEpoch.toString();
      final String filePath = p.join(audioDir.path, '${widget.cardId}_$timestamp.aac');

      await _recorder.start(
        const RecordConfig(
          encoder: AudioEncoder.aacLc,
          bitRate: 64000,
          sampleRate: 44100,
        ),
        path: filePath,
      );

      _stopwatch
        ..reset()
        ..start();
      _timer = Timer.periodic(const Duration(seconds: 1), _onTick);

      setState(() {
        _isRecording = true;
        _elapsed = Duration.zero;
      });
    } catch (e) {
      setState(() {
        _error = 'Failed to start recording: $e';
      });
    }
  }

  void _onTick(Timer timer) {
    if (_stopwatch.elapsed >= _maxDuration) {
      _stopRecording();
      return;
    }
    setState(() {
      _elapsed = _stopwatch.elapsed;
    });
  }

  Future<void> _stopRecording() async {
    if (!_isRecording) {
      return;
    }

    _timer?.cancel();
    _stopwatch.stop();

    final String? path;
    try {
      path = await _recorder.stop();
    } catch (e) {
      if (mounted) {
        setState(() {
          _isRecording = false;
          _error = 'Failed to stop recording: $e';
        });
      }
      return;
    }

    if (!mounted) {
      return;
    }

    setState(() {
      _isRecording = false;
      _isProcessing = true;
    });

    if (path == null) {
      setState(() {
        _isProcessing = false;
        _error = 'Recording produced no file.';
      });
      return;
    }

    final File file = File(path);
    final int fileSize = file.existsSync() ? file.lengthSync() : 0;

    if (fileSize > _maxFileSizeBytes) {
      try {
        await file.delete();
      } catch (_) {}
      setState(() {
        _isProcessing = false;
        _error =
            'Recording is too large (${(fileSize / 1024 / 1024).toStringAsFixed(1)} MB). '
            'Maximum is 2.5 MB. Please record a shorter clip.';
      });
      return;
    }

    final int durationMs = _stopwatch.elapsed.inMilliseconds;
    _stopwatch.reset();

    final Database? db = widget.db;
    if (db != null) {
      final AudioRepositoryImpl repo = AudioRepositoryImpl(db: db);
      try {
        await repo.saveRecording(
          filePath: path,
          cardId: widget.cardId,
          durationMs: durationMs,
          fileSizeBytes: fileSize,
        );
      } catch (e) {
        if (mounted) {
          setState(() {
            _isProcessing = false;
            _error = 'Failed to save recording: $e';
          });
          return;
        }
      }
    }

    if (mounted) {
      setState(() {
        _isProcessing = false;
        _error = null;
      });
      widget.onRecordingComplete?.call(path);
    }
  }

  String _formatDuration(Duration d) {
    final int minutes = d.inMinutes;
    final int seconds = d.inSeconds.remainder(60).abs();
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    if (_isProcessing) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 12),
        child: Center(
          child: SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    }

    final ColorScheme scheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              IconButton(
                onPressed: _isRecording ? _stopRecording : _startRecording,
                iconSize: 40,
                tooltip: _isRecording ? 'Stop Recording' : 'Start Recording',
                icon: Icon(
                  _isRecording ? Icons.stop_circle : Icons.fiber_manual_record,
                  color: _isRecording
                      ? scheme.error
                      : scheme.primary,
                ),
              ),
              const SizedBox(width: 12),
              Text(
                _formatDuration(_elapsed),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(width: 8),
              Text(
                _isRecording ? 'Recording…' : 'Tap to start',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Colors.grey[600],
                    ),
              ),
            ],
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                _error!,
                textAlign: TextAlign.center,
                style: TextStyle(color: scheme.error, fontSize: 12),
              ),
            ),
        ],
      ),
    );
  }
}
