import 'dart:async';

import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';

import '../../data/repositories/audio_repository_impl.dart';

class QariPlaybackWidget extends StatefulWidget {
  final AudioRepositoryImpl audioRepository;
  final String cardId;
  final String qariId;
  final String surah;
  final int ayah;

  const QariPlaybackWidget({
    super.key,
    required this.audioRepository,
    required this.cardId,
    required this.qariId,
    required this.surah,
    required this.ayah,
  });

  @override
  State<QariPlaybackWidget> createState() => _QariPlaybackWidgetState();
}

class _QariPlaybackWidgetState extends State<QariPlaybackWidget> {
  bool _isPlaying = false;
  bool _isLoading = true;
  String? _error;
  Duration _position = Duration.zero;
  Duration? _duration;

  StreamSubscription<Duration>? _positionSub;
  StreamSubscription<Duration?>? _durationSub;
  StreamSubscription<PlayerState>? _stateSub;

  @override
  void initState() {
    super.initState();
    _loadAudio();
  }

  Future<void> _loadAudio() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final String? audioPath = await widget.audioRepository.fetchQariAudio(
        cardId: widget.cardId,
        qariId: widget.qariId,
        surah: widget.surah,
        ayah: widget.ayah,
      );

      if (!mounted) return;

      if (audioPath == null) {
        setState(() {
          _isLoading = false;
          _error = 'Audio not available';
        });
        return;
      }

      await widget.audioRepository.initializeQariPlayer(audioPath);

      if (!mounted) return;

      _positionSub = widget.audioRepository.positionStream.listen((
        Duration pos,
      ) {
        if (mounted) setState(() => _position = pos);
      });

      _durationSub = widget.audioRepository.durationStream.listen((
        Duration? dur,
      ) {
        if (mounted) setState(() => _duration = dur);
      });

      _stateSub = widget.audioRepository.playerStateStream.listen((
        PlayerState state,
      ) {
        if (mounted) {
          setState(() {
            _isPlaying = state.playing;
          });
          if (state.processingState == ProcessingState.completed) {
            setState(() {
              _isPlaying = false;
              _position = Duration.zero;
            });
          }
        }
      });

      setState(() => _isLoading = false);
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _error = 'Failed to load audio: $e';
        });
      }
    }
  }

  Future<void> _togglePlayPause() async {
    if (_isPlaying) {
      await widget.audioRepository.pause();
    } else {
      if (_position.inMilliseconds > 0 &&
          (_duration == null || _position < _duration!)) {
        await widget.audioRepository.play();
      } else {
        await widget.audioRepository.seek(Duration.zero);
        await widget.audioRepository.play();
      }
    }
  }

  Future<void> _onSeek(double value) async {
    final Duration seekTo = Duration(milliseconds: value.toInt());
    await widget.audioRepository.seek(seekTo);
  }

  String _formatDuration(Duration d) {
    final int minutes = d.inMinutes;
    final int seconds = d.inSeconds.remainder(60).abs();
    final int minutesAbs = minutes.abs();
    return '$minutesAbs:${seconds.toString().padLeft(2, '0')}';
  }

  @override
  void dispose() {
    _positionSub?.cancel();
    _durationSub?.cancel();
    _stateSub?.cancel();
    widget.audioRepository.disposePlayer();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: Center(
          child: SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    }

    if (_error != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Icon(Icons.volume_off, size: 16, color: Colors.grey[500]),
            const SizedBox(width: 6),
            Text(
              _error!,
              style: TextStyle(color: Colors.grey[500], fontSize: 12),
            ),
          ],
        ),
      );
    }

    final double maxValue = (_duration?.inMilliseconds ?? 0).toDouble();
    final double currentValue = _position.inMilliseconds.toDouble().clamp(
      0.0,
      maxValue > 0 ? maxValue : 1.0,
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              IconButton(
                onPressed: _togglePlayPause,
                icon: Icon(
                  _isPlaying
                      ? Icons.pause_circle_filled
                      : Icons.play_circle_filled,
                  size: 36,
                ),
                color: Theme.of(context).colorScheme.primary,
              ),
              Expanded(
                child: SliderTheme(
                  data: SliderThemeData(
                    trackHeight: 3,
                    thumbShape: const RoundSliderThumbShape(
                      enabledThumbRadius: 6,
                    ),
                    overlayShape: const RoundSliderOverlayShape(
                      overlayRadius: 14,
                    ),
                    activeTrackColor: Theme.of(context).colorScheme.primary,
                    inactiveTrackColor: Theme.of(context)
                        .colorScheme
                        .surfaceContainerHighest,
                    thumbColor: Theme.of(context).colorScheme.primary,
                  ),
                  child: Slider(
                    value: currentValue,
                    max: maxValue > 0 ? maxValue : 1.0,
                    onChanged: maxValue > 0 ? _onSeek : null,
                  ),
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 48),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Text(
                  _formatDuration(_position),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                Text(
                  _duration != null ? _formatDuration(_duration!) : '--:--',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
