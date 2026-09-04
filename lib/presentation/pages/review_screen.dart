import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:sqflite/sqflite.dart';

import '../../data/repositories/audio_repository_impl.dart';
import '../../data/repositories/review_repository_impl.dart';
import '../../domain/usecases/review_service.dart';
import '../widgets/qari_playback_widget.dart';
import '../widgets/recording_widget.dart';

class _ReviewItem {
  final String id;
  final String frontText;
  final String backText;
  final String? qariId;
  final String? surah;
  final int? ayahStart;
  final String? qariAudioUrl;

  const _ReviewItem({
    required this.id,
    required this.frontText,
    required this.backText,
    this.qariId,
    this.surah,
    this.ayahStart,
    this.qariAudioUrl,
  });
}

class ReviewScreen extends StatefulWidget {
  final Database? db;
  final String deckId;
  final String deckName;

  const ReviewScreen({
    super.key,
    this.db,
    required this.deckId,
    required this.deckName,
  });

  @override
  State<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends State<ReviewScreen> {
  _ReviewItem? _current;
  bool _revealed = false;
  bool _loading = true;
  bool _submitting = false;
  String? _error;
  AudioRepositoryImpl? _audioRepository;
  String? _recordingPath;
  AudioPlayer? _recordingPlayer;

  @override
  void initState() {
    super.initState();
    _loadNextCard();
  }

  @override
  void dispose() {
    _audioRepository?.disposePlayer();
    _recordingPlayer?.dispose();
    super.dispose();
  }

  Future<void> _loadNextCard() async {
    setState(() {
      _loading = true;
      _revealed = false;
      _submitting = false;
      _error = null;
      _current = null;
      _recordingPath = null;
      _recordingPlayer?.dispose();
      _recordingPlayer = null;
    });

    final Database? db = widget.db;
    if (db == null) {
      setState(() {
        _loading = false;
        _error = 'Database is not available.';
      });
      return;
    }

    _audioRepository ??= AudioRepositoryImpl(db: db);

    try {
      _ReviewItem? next = await _fetchNextDue(db);
      setState(() {
        _loading = false;
        _current = next;
      });
    } catch (e) {
      setState(() {
        _loading = false;
        _error = 'Failed to load card: $e';
      });
    }
  }

  Future<_ReviewItem?> _fetchNextDue(Database db) async {
    final ReviewService reviewService = ReviewService(db);
    final due = await reviewService.getNextCard(widget.deckId);

    if (due == null) {
      return null;
    }

    final List<Map<String, Object?>> rows = await db.query(
      'cards',
      columns: <String>[
        'id',
        'front_text',
        'back_text',
        'qari_id',
        'surah',
        'ayah_start',
        'qari_audio_url',
      ],
      where: 'id = ? AND is_deleted = 0',
      whereArgs: <Object?>[due.id],
      limit: 1,
    );

    if (rows.isEmpty) {
      return null;
    }

    final Map<String, Object?> row = rows.first;
    return _ReviewItem(
      id: row['id'] as String,
      frontText: row['front_text'] as String? ?? '',
      backText: row['back_text'] as String? ?? '',
      qariId: row['qari_id'] as String?,
      surah: row['surah'] as String?,
      ayahStart: row['ayah_start'] as int?,
      qariAudioUrl: row['qari_audio_url'] as String?,
    );
  }

  Future<void> _submitScore(int score) async {
    final _ReviewItem? current = _current;
    final Database? db = widget.db;
    if (current == null || db == null || _submitting) {
      return;
    }

    setState(() => _submitting = true);

    try {
      final ReviewRepositoryImpl repository = ReviewRepositoryImpl(db: db);
      final result = await repository.submitReview(
        cardId: current.id,
        userScore: score,
        textMatchResult: null,
      );

      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Score ${result.fsrsResult.newInterval} — Next review in '
            '${result.fsrsResult.newInterval} day'
            '${result.fsrsResult.newInterval == 1 ? '' : 's'}',
          ),
        ),
      );

      await _loadNextCard();
    } catch (e) {
      if (!mounted) {
        return;
      }
      setState(() => _submitting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    }
  }

  void _onRecordingComplete(String path) {
    if (!mounted) return;
    setState(() {
      _recordingPath = path;
    });
  }

  Future<void> _playRecording() async {
    final String? path = _recordingPath;
    if (path == null) return;

    try {
      _recordingPlayer ??= AudioPlayer();
      await _recordingPlayer!.setFilePath(path);
      await _recordingPlayer!.play();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to play recording: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Review — ${widget.deckName}'),
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null && _current == null) {
      return Center(child: Text(_error!));
    }

    final _ReviewItem? current = _current;
    if (current == null) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'No cards are due right now. Great job!',
            style: TextStyle(fontSize: 18),
          ),
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: <Widget>[
          Card(
            elevation: 3,
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: SizedBox(
                height: 220,
                child: Center(
                  child: SingleChildScrollView(
                    child: Text(
                      current.frontText,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (current.qariId != null && _audioRepository != null)
            QariPlaybackWidget(
              audioRepository: _audioRepository!,
              cardId: current.id,
              qariId: current.qariId!,
              surah: current.surah ?? 'Al-Baqarah',
              ayah: current.ayahStart ?? 1,
            ),
          if (current.qariId != null)
            RecordingWidget(
              cardId: current.id,
              db: widget.db,
              onRecordingComplete: _onRecordingComplete,
            ),
          if (_recordingPath != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: OutlinedButton.icon(
                onPressed: _playRecording,
                icon: const Icon(Icons.play_arrow),
                label: const Text('Play Recording'),
              ),
            ),
          const SizedBox(height: 16),
          if (_revealed)
            Card(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: <Widget>[
                    Text(
                      'Answer',
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      current.backText,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ],
                ),
              ),
            )
          else
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _submitting
                    ? null
                    : () => setState(() => _revealed = true),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                child: const Text('Reveal Answer'),
              ),
            ),
          const SizedBox(height: 24),
          if (_revealed) _buildScoreButtons(),
        ],
      ),
    );
  }

  Widget _buildScoreButtons() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          'How did you do?',
          style: Theme.of(context).textTheme.titleMedium,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 12),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: List<Widget>.generate(6, (int q) {
            return FilledButton.tonal(
              onPressed: _submitting ? null : () => _submitScore(q),
              style: FilledButton.styleFrom(
                minimumSize: const Size(52, 48),
              ),
              child: Text('$q'),
            );
          }),
        ),
      ],
    );
  }
}
