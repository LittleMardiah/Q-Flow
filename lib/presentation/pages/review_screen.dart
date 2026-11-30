import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:sqflite/sqflite.dart';

import '../../data/repositories/audio_repository_impl.dart';
import '../../data/repositories/review_repository_impl.dart';
import '../../data/repositories/waveform_repository_impl.dart';
import '../../domain/entities/waveform_entity.dart';
import '../../domain/services/audio_sync_detector.dart';
import '../../domain/services/waveform_generator.dart';
import '../../domain/usecases/review_service.dart';
import '../../services/device_info_service.dart';
import '../theme/qflow_semantic_colors.dart';
import '../widgets/qari_playback_widget.dart';
import '../widgets/qari_selector_widget.dart';
import '../widgets/recording_widget.dart';
import '../widgets/waveform_visualizer_widget.dart';

class _ReviewItem {
  final String id;
  final String frontText;
  final String backText;
  final String? qariId;
  final String? surah;
  final int? ayahStart;
  final String? qariAudioUrl;
  final bool isFrozen;
  final String? frozenUntilIso;

  const _ReviewItem({
    required this.id,
    required this.frontText,
    required this.backText,
    this.qariId,
    this.surah,
    this.ayahStart,
    this.qariAudioUrl,
    this.isFrozen = false,
    this.frozenUntilIso,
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
  WaveformEntity? _recordingWaveform;
  Duration _recordingDuration = Duration.zero;
  bool _analyzingSync = false;
  double? _syncDriftMs;
  bool? _syncWithinSla;
  String? _qariAudioPath;
  String? _syncError;
  int _frozenCount = 0;
  bool _forceReview = false;
  bool _selectingQari = false;
  int _loadToken = 0;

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
    // Token: hanya permintaan terakhir yang boleh menulis state. Force Review
    // yang dipicu saat submit masih berjalan tidak boleh disusul hasil lama.
    final int token = ++_loadToken;
    if (!mounted) return;
    setState(() {
      _loading = true;
      _revealed = false;
      _submitting = false;
      _error = null;
      _current = null;
      _recordingPath = null;
      _recordingPlayer?.dispose();
      _recordingPlayer = null;
      _recordingWaveform = null;
      _recordingDuration = Duration.zero;
      _analyzingSync = false;
      _syncDriftMs = null;
      _syncWithinSla = null;
      _qariAudioPath = null;
      _syncError = null;
      _frozenCount = 0;
    });

    final Database? db = widget.db;
    if (db == null) {
      if (!mounted || token != _loadToken) return;
      setState(() {
        _loading = false;
        _error = 'Database is not available.';
      });
      return;
    }

    _audioRepository ??= AudioRepositoryImpl(db: db);

    try {
      final _ReviewItem? next = _forceReview
          ? await _fetchNextFrozen(db)
          : await _fetchNextDue(db);

      int frozenCount = 0;
      if (next == null) {
        frozenCount = await _getFrozenCount(db);
      }

      if (!mounted || token != _loadToken) return;
      setState(() {
        _loading = false;
        _current = next;
        _frozenCount = frozenCount;
        _forceReview = false;
      });
    } catch (e) {
      if (!mounted || token != _loadToken) return;
      setState(() {
        _loading = false;
        _forceReview = false;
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

  Future<int> _getFrozenCount(Database db) async {
    final int now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final List<Map<String, Object?>> result = await db.rawQuery(
      '''
      SELECT COUNT(*) as cnt FROM cards
      WHERE deck_id = ?
        AND frozen_until_unix IS NOT NULL
        AND frozen_until_unix > ?
        AND is_deleted = 0
      ''',
      <Object?>[widget.deckId, now],
    );
    return Sqflite.firstIntValue(result) ?? 0;
  }

  Future<_ReviewItem?> _fetchNextFrozen(Database db) async {
    final int now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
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
        'frozen_until',
      ],
      where: '''
        deck_id = ?
        AND frozen_until_unix IS NOT NULL
        AND frozen_until_unix > ?
        AND is_deleted = 0
      ''',
      whereArgs: <Object?>[widget.deckId, now],
      orderBy: 'frozen_until_unix ASC',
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
      isFrozen: true,
      frozenUntilIso: row['frozen_until'] as String?,
    );
  }

  void _onForceReview() {
    // Ketukan ganda atau Force Review saat skor sedang disimpan tidak boleh
    // memulai dua pemuatan paralel.
    if (_loading || _submitting) {
      return;
    }
    setState(() => _forceReview = true);
    _loadNextCard();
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
            'Score $score/5 — Next review in '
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
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Error: $e')));
    }
  }

  Future<void> _onSelectQari() async {
    final _ReviewItem? current = _current;
    final Database? db = widget.db;
    if (current == null || _selectingQari) return;

    _selectingQari = true;
    try {
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
        ),
        builder: (BuildContext context) {
          return Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(context).viewInsets.bottom,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    'Select Qari',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                QariSelectorWidget(
                  db: db,
                  currentQariId: current.qariId,
                  onQariSelected: (String qariId) async {
                    Navigator.of(context).pop();
                    await _applyQariToCard(qariId);
                  },
                ),
                const SizedBox(height: 16),
              ],
            ),
          );
        },
      );
    } finally {
      _selectingQari = false;
    }
  }

  Future<void> _applyQariToCard(String qariId) async {
    final _ReviewItem? current = _current;
    final Database? db = widget.db;
    if (current == null || db == null) return;

    try {
      final AudioRepositoryImpl repo = AudioRepositoryImpl(db: db);
      await repo.updateCardQari(cardId: current.id, qariId: qariId);

      final _ReviewItem updated = _ReviewItem(
        id: current.id,
        frontText: current.frontText,
        backText: current.backText,
        qariId: qariId,
        surah: current.surah,
        ayahStart: current.ayahStart,
        qariAudioUrl: current.qariAudioUrl,
      );

      if (!mounted) return;
      setState(() {
        _current = updated;
        _qariAudioPath = null;
        _syncDriftMs = null;
        _syncWithinSla = null;
        _syncError = null;
      });

      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Qari selected.')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Failed to save qari: $e')));
    }
  }

  void _onRecordingComplete(String path) {
    if (!mounted) return;
    setState(() {
      _recordingPath = path;
    });
    _loadRecordingWaveform(path);
  }

  Future<void> _loadRecordingWaveform(String path) async {
    final Database? db = widget.db;
    if (db == null) return;

    try {
      final List<Map<String, Object?>> rows = await db.query(
        'audio_files',
        columns: <String>['id', 'duration_ms'],
        where: 'file_path = ? AND is_deleted = 0',
        whereArgs: <Object?>[path],
        limit: 1,
      );

      if (rows.isEmpty) return;

      final String audioFileId = rows.first['id'] as String;
      final WaveformRepositoryImpl repo = WaveformRepositoryImpl(db: db);
      WaveformEntity? waveform = await repo.getWaveform(audioFileId);
      waveform ??= await WaveformGenerator.computeAndCache(audioFileId, db);

      if (!mounted) return;
      setState(() {
        _recordingWaveform = waveform;
        _recordingDuration = Duration(
          milliseconds: (rows.first['duration_ms'] as num?)?.toInt() ?? 0,
        );
      });
    } catch (_) {
      // Waveform is optional; silently ignore failures.
    }
  }

  Future<void> _analyzeSync() async {
    final _ReviewItem? current = _current;
    final String? userPath = _recordingPath;
    final Database? db = widget.db;
    if (current == null || userPath == null || db == null || _analyzingSync) {
      return;
    }

    setState(() {
      _analyzingSync = true;
      _syncDriftMs = null;
      _syncWithinSla = null;
      _syncError = null;
    });

    try {
      String? qariPath = _qariAudioPath;
      if (qariPath == null && _audioRepository != null) {
        qariPath = await _audioRepository!.fetchQariAudio(
          cardId: current.id,
          qariId: current.qariId ?? '',
          surah: current.surah ?? 'Al-Baqarah',
          ayah: current.ayahStart ?? 1,
        );
      }

      if (qariPath == null) {
        throw StateError('Qari audio is not available.');
      }

      final double driftMs = await AudioSyncDetector.calculateSyncDriftMs(
        qariPath,
        userPath,
      );
      final String tier = await DeviceInfoService.detectDeviceTier();
      final bool withinSla = AudioSyncDetector.isWithinSLA(driftMs, tier);

      if (!mounted) return;
      setState(() {
        _qariAudioPath = qariPath;
        _analyzingSync = false;
        _syncDriftMs = driftMs;
        _syncWithinSla = withinSla;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _analyzingSync = false;
        _syncError = 'Failed to analyze sync: $e';
      });
    }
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
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Failed to play recording: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Review — ${widget.deckName}'),
        actions: <Widget>[
          IconButton(
            onPressed: _onSelectQari,
            tooltip: 'Select Qari',
            icon: const Icon(Icons.person_search),
          ),
        ],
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
      if (_frozenCount > 0) {
        return _buildFrozenEmptyState();
      }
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

    final ColorScheme scheme = Theme.of(context).colorScheme;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (current.isFrozen)
            _FrozenReviewBanner(frozenUntil: current.frozenUntilIso),
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          'CURRENT CARD',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(
                                color: scheme.onSurfaceVariant,
                                letterSpacing: 0.9,
                              ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: scheme.primary.withValues(alpha: 0.10),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            'RTL · Harakat',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: scheme.primary,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 190),
                    child: Center(
                      child: SingleChildScrollView(
                        child: Text(
                          current.frontText,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.headlineMedium
                              ?.copyWith(height: 1.6),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Read calmly, then reveal the answer.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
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
          if (_recordingWaveform != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Your Recording Waveform',
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                  const SizedBox(height: 4),
                  WaveformVisualizerWidget(
                    waveform: _recordingWaveform,
                    duration: _recordingDuration,
                    currentPosition: Duration.zero,
                    color: Theme.of(context).colorScheme.tertiary,
                  ),
                ],
              ),
            ),
          if (_recordingPath != null && current.qariId != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: OutlinedButton.icon(
                onPressed: _analyzingSync ? null : _analyzeSync,
                icon: _analyzingSync
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.sync),
                label: Text(_analyzingSync ? 'Analyzing…' : 'Analyze Sync'),
              ),
            ),
          if (_syncDriftMs != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: _SyncResultBadge(
                driftMs: _syncDriftMs!,
                withinSla: _syncWithinSla ?? false,
              ),
            ),
          if (_syncError != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text(
                _syncError!,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.error,
                  fontSize: 12,
                ),
              ),
            ),
          const SizedBox(height: 16),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            transitionBuilder: (Widget child, Animation<double> animation) {
              return FadeTransition(
                opacity: animation,
                child: SlideTransition(
                  position: Tween<Offset>(
                    begin: const Offset(0, 0.035),
                    end: Offset.zero,
                  ).animate(animation),
                  child: child,
                ),
              );
            },
            child: _revealed
                ? Column(
                    key: const ValueKey<String>('answer'),
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Card(
                        color: scheme.surfaceContainer,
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
                      ),
                      const SizedBox(height: 18),
                      _buildScoreButtons(),
                    ],
                  )
                : SizedBox(
                    key: const ValueKey<String>('reveal'),
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _submitting
                          ? null
                          : () => setState(() => _revealed = true),
                      child: const Text('Reveal Answer'),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildFrozenEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              Icons.ac_unit,
              size: 48,
              color: QFlowSemanticColors.of(context).warning,
            ),
            const SizedBox(height: 12),
            Text(
              '$_frozenCount card(s) are frozen until the backlog interval '
              'expires.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(
              'You can override the freeze and review a frozen card now.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _onForceReview,
              icon: const Icon(Icons.flash_on),
              label: const Text('Force Review'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildScoreButtons() {
    const List<String> labels = <String>[
      'Again',
      'Hard',
      'Weak',
      'Okay',
      'Smooth',
      'Very smooth',
    ];
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          'How did you do?',
          style: Theme.of(context).textTheme.titleMedium,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 4),
        Text(
          '0–2 again · 3–5 smooth',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: 12),
        Row(
          children: <Widget>[
            for (int q = 0; q < 6; q++) ...<Widget>[
              if (q > 0) const SizedBox(width: 6),
              Expanded(
                child: Tooltip(
                  message: labels[q],
                  child: FilledButton.tonal(
                    onPressed: _submitting ? null : () => _submitScore(q),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 50),
                      padding: EdgeInsets.zero,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text('$q'),
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

class _SyncResultBadge extends StatelessWidget {
  const _SyncResultBadge({required this.driftMs, required this.withinSla});

  final double driftMs;
  final bool withinSla;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final QFlowSemanticColors semantic = QFlowSemanticColors.of(context);
    final Color color = withinSla ? semantic.success : semantic.danger;
    final String label = withinSla
        ? '✓ Within SLA (${driftMs.toStringAsFixed(0)} ms drift)'
        : '✗ Drift ${driftMs.toStringAsFixed(0)} ms — Exceeds SLA';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            withinSla ? Icons.check_circle : Icons.cancel,
            color: color,
            size: 18,
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              label,
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FrozenReviewBanner extends StatelessWidget {
  final String? frozenUntil;

  const _FrozenReviewBanner({this.frozenUntil});

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: scheme.tertiaryContainer,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.tertiary.withValues(alpha: 0.55)),
      ),
      child: Row(
        children: <Widget>[
          Icon(Icons.ac_unit, color: scheme.onTertiaryContainer),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Force review — this card is frozen until '
              '${frozenUntil ?? 'later'}.',
              style: TextStyle(
                color: scheme.onTertiaryContainer,
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
