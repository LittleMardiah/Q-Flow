import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';

import '../../../data/corpus/qflow_corpus.dart';
import '../../../data/corpus/tajwid_catalog.dart';
import '../../../data/repositories/quran_corpus_repository.dart';
import '../../../data/repositories/settings_repository_impl.dart';
import '../../../data/repositories/study_repository_impl.dart';
import '../../../domain/entities/settings_model.dart';
import '../../../domain/usecases/weak_focus_summary.dart';
import '../../l10n/qflow_l10n.dart';
import 'general_search_flow.dart';
import 'quran_study_flow.dart';
import 'tajwid_study_flow.dart';
import 'vocabulary_study_flow.dart';

enum StudyFlow { quran, vocabulary, tajwid, general }

/// Permintaan pindah tab Study beserta target opsional. Dipakai Home agar
/// riwayat terakhir langsung membuka ayat/kata yang sama, bukan hub kosong.
class StudyRouteRequest {
  final StudyFlow flow;
  final String? verseId;
  final String? query;

  const StudyRouteRequest(this.flow, {this.verseId, this.query});

  const StudyRouteRequest.quran({this.verseId})
    : flow = StudyFlow.quran,
      query = null;

  const StudyRouteRequest.vocabulary(this.query)
    : flow = StudyFlow.vocabulary,
      verseId = null;

  const StudyRouteRequest.tajwid({this.verseId})
    : flow = StudyFlow.tajwid,
      query = null;
}

class StudyScreen extends StatefulWidget {
  final Database? db;
  final ValueNotifier<SettingsModel>? settingsListenable;
  final ValueNotifier<StudyRouteRequest?>? flowRequest;
  final ValueNotifier<int>? restoreListenable;
  final VoidCallback? onStudyDataChanged;

  /// Repository opsional untuk test atau pemilik cache di atas layar Study.
  final QuranCorpusRepository? corpus;

  /// Flow yang langsung dibuka saat layar dibuat. Dipakai tab Kosakata Model 6
  /// agar tab tersebut langsung menampilkan leksikon tanpa melalui hub.
  final StudyFlow? initialFlow;

  const StudyScreen({
    super.key,
    this.db,
    this.settingsListenable,
    this.flowRequest,
    this.restoreListenable,
    this.onStudyDataChanged,
    this.corpus,
    this.initialFlow,
  });

  @override
  State<StudyScreen> createState() => _StudyScreenState();
}

class _StudyScreenState extends State<StudyScreen> {
  StudyFlow? _flow;
  late final QuranCorpusRepository? _corpus;
  String? _quranInitialVerseId;
  String _vocabularyInitialQuery = '';
  String? _tajwidInitialLaw;
  String? _tajwidInitialVerse;
  SettingsModel _settings = const SettingsModel();
  StudyProgressStats? _stats;
  List<StudyDeckEntry> _decks = <StudyDeckEntry>[];
  bool _loading = true;
  String? _error;
  // Token terpisah: muat penuh, statistik, dan deck dapat selesai tidak
  // berurutan (restore + refresh progres). Hanya penulis terbaru yang menang.
  int _loadToken = 0;
  int _statsToken = 0;
  int _decksToken = 0;
  // Permintaan pindah flow dapat selesai tidak berurutan (mis. Deck Quran
  // menunggu refresh deck lebih lama daripada Deck Vocabulary). Hanya
  // permintaan terbaru yang boleh menulis `_flow` dan target deep-link.
  int _flowToken = 0;

  StudyRepositoryImpl? get _repository {
    final Database? db = widget.db;
    return db == null ? null : StudyRepositoryImpl(db);
  }

  @override
  void initState() {
    super.initState();
    _corpus =
        widget.corpus ??
        (widget.db == null && !kIsWeb
            ? null
            : QuranCorpusRepository(db: widget.db));
    _settings = widget.settingsListenable?.value ?? const SettingsModel();
    _flow = widget.initialFlow;
    widget.settingsListenable?.addListener(_onSettingsChanged);
    widget.flowRequest?.addListener(_onFlowRequested);
    widget.restoreListenable?.addListener(_onRestored);
    _load();
    // Tab Study dibangun malas di MainScaffold: permintaan deep-link dari Home
    // bisa sudah terisi sebelum initState berjalan, jadi konsumsi sekali
    // setelah frame pertama agar handoff pertama selalu tepat sasaran.
    if (widget.flowRequest?.value != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _onFlowRequested();
        }
      });
    }
  }

  @override
  void dispose() {
    widget.settingsListenable?.removeListener(_onSettingsChanged);
    widget.flowRequest?.removeListener(_onFlowRequested);
    widget.restoreListenable?.removeListener(_onRestored);
    super.dispose();
  }

  void _onFlowRequested() {
    final StudyRouteRequest? requested = widget.flowRequest?.value;
    if (requested == null || !mounted) {
      return;
    }
    widget.flowRequest?.value = null;
    final String verseId = requested.verseId?.trim() ?? '';
    final String query = requested.query ?? '';
    if (requested.flow == StudyFlow.quran && verseId.isNotEmpty) {
      _openQuranAtVerse(verseId);
      return;
    }
    if (requested.flow == StudyFlow.vocabulary && query.isNotEmpty) {
      _openVocabularyFromSearch(query);
      return;
    }
    if (requested.flow == StudyFlow.tajwid && verseId.isNotEmpty) {
      _openTajwidFromSearch(verseId: verseId);
      return;
    }
    _openFlow(requested.flow);
  }

  /// Restore mengganti isi database di bawah flow yang mungkin masih terbuka.
  /// Kembali ke hub agar state sesi/kartu pra-restore tidak menimpa data baru.
  void _onRestored() {
    if (!mounted) {
      return;
    }
    _flowToken++;
    setState(() {
      _flow = null;
      _quranInitialVerseId = null;
      _vocabularyInitialQuery = '';
      _tajwidInitialLaw = null;
      _tajwidInitialVerse = null;
    });
    _load();
  }

  void _onSettingsChanged() {
    final ValueNotifier<SettingsModel>? notifier = widget.settingsListenable;
    if (notifier != null && mounted) {
      setState(() => _settings = notifier.value);
    }
  }

  Future<void> _load() async {
    final Database? db = widget.db;
    if (db == null) {
      if (mounted) {
        setState(() {
          _loading = false;
          _stats = null;
        });
      }
      return;
    }
    final int token = ++_loadToken;
    final int statsToken = ++_statsToken;
    final int decksToken = ++_decksToken;
    try {
      if (!mounted) {
        return;
      }
      setState(() {
        _loading = true;
        _error = null;
      });
      final SettingsModel loaded = await SettingsRepositoryImpl(db)
          .getSettings(SettingsRepositoryImpl.defaultUserId);
      if (widget.settingsListenable != null &&
          widget.settingsListenable!.value != loaded) {
        widget.settingsListenable!.value = loaded;
      }
      final StudyRepositoryImpl repository = StudyRepositoryImpl(db);
      await repository.ensureSchema();
      // Hub hanya membutuhkan sesi terbaru untuk kartu “Lanjutkan”; jangan
      // dekode jendela 500 baris yang diperuntukkan bagi grafik Stats.
      final StudyProgressStats stats = await repository.getStats(
        recentLimit: 1,
      );
      final List<StudyDeckEntry> decks = await repository.getDecks();
      if (!mounted || token != _loadToken) {
        return;
      }
      setState(() {
        _settings = loaded;
        if (statsToken == _statsToken) {
          _stats = stats;
        }
        if (decksToken == _decksToken) {
          _decks = decks;
        }
        _loading = false;
      });
    } catch (e) {
      if (!mounted || token != _loadToken) {
        return;
      }
      setState(() {
        _loading = false;
        _error = 'Gagal memuat progres: $e';
      });
    }
  }

  Future<void> _refreshProgress() async {
    final StudyRepositoryImpl? repository = _repository;
    if (repository == null) {
      return;
    }
    final int token = ++_statsToken;
    try {
      final StudyProgressStats stats = await repository.getStats(
        recentLimit: 1,
      );
      if (mounted && token == _statsToken) {
        setState(() => _stats = stats);
      }
    } catch (_) {
      // Progres tetap bisa dilanjutkan; kegagalan refresh tidak memblokir sesi.
    }
    widget.onStudyDataChanged?.call();
  }

  Future<void> _refreshDecks() async {
    final StudyRepositoryImpl? repository = _repository;
    if (repository == null) {
      return;
    }
    final int token = ++_decksToken;
    try {
      final List<StudyDeckEntry> decks = await repository.getDecks();
      if (mounted && token == _decksToken) {
        setState(() => _decks = decks);
      }
    } catch (_) {}
  }

  Future<void> _openFlow(StudyFlow flow) async {
    final int token = ++_flowToken;
    _quranInitialVerseId = null;
    _vocabularyInitialQuery = '';
    _tajwidInitialLaw = null;
    _tajwidInitialVerse = null;
    if (flow == StudyFlow.quran) {
      await _refreshDecks();
    }
    // Ketukan berikutnya sudah memilih flow lain selama refresh deck; jangan
    // menimpanya dengan tujuan lama.
    if (!mounted || token != _flowToken) {
      return;
    }
    setState(() => _flow = flow);
  }

  void _openVocabularyFromSearch(String query) {
    _flowToken++;
    setState(() {
      _quranInitialVerseId = null;
      _vocabularyInitialQuery = query;
      _tajwidInitialLaw = null;
      _tajwidInitialVerse = null;
      _flow = StudyFlow.vocabulary;
    });
  }

  void _openTajwidFromSearch({String? law, String? verseId}) {
    _flowToken++;
    setState(() {
      _quranInitialVerseId = null;
      _vocabularyInitialQuery = '';
      _tajwidInitialLaw = law;
      _tajwidInitialVerse = verseId;
      _flow = StudyFlow.tajwid;
    });
  }

  Future<void> _openQuranFromSearch() async {
    final int token = ++_flowToken;
    await _refreshDecks();
    if (!mounted || token != _flowToken) {
      return;
    }
    setState(() {
      _quranInitialVerseId = null;
      _flow = StudyFlow.quran;
    });
  }

  /// Membuka Deck Quran tepat pada ayat dari kartu item lemah atau tautan
  /// Deck Tajwid. Ini menghilangkan langkah memilih juz/surah/rentang lagi.
  Future<void> _openQuranAtVerse(String verseId) async {
    final int token = ++_flowToken;
    await _refreshDecks();
    if (!mounted || token != _flowToken) {
      return;
    }
    setState(() {
      _quranInitialVerseId = verseId;
      _flow = StudyFlow.quran;
    });
  }

  void _openWeakItem(StudyWeakItem item) {
    if (item.kind == 'vocabulary') {
      _openVocabularyFromSearch(item.title);
      return;
    }
    if (item.kind == 'tajwid') {
      _openTajwidAtWeakItem(item.contentKey);
      return;
    }
    if (item.kind == 'quran' && item.contentKey.trim().isNotEmpty) {
      _openQuranAtVerse(item.contentKey);
      return;
    }
    _openFlow(StudyFlow.quran);
  }

  void _openTajwidAtWeakItem(String contentKey) {
    const String prefix = 'tajwid:';
    final String verseId = contentKey.startsWith(prefix)
        ? contentKey.substring(prefix.length)
        : contentKey.trim();
    if (verseId.isEmpty) {
      _openFlow(StudyFlow.tajwid);
      return;
    }
    _openTajwidFromSearch(verseId: verseId);
  }

  /// Melanjutkan evaluasi terakhir tanpa harus mencari deck/kata lagi. Sesi
  /// dengan skor 3 pun tetap bisa dibuka; kartu item lemah hanya mencakup
  /// evaluasi terakhir berskor 1.
  Future<void> _resumeSession(StudySessionEntry session) async {
    if (session.kind == 'vocabulary') {
      _openVocabularyFromSearch(session.title);
      return;
    }
    if (session.kind == 'tajwid') {
      _openTajwidAtWeakItem(session.contentKey);
      return;
    }
    if (session.kind == 'quran' && session.contentKey.trim().isNotEmpty) {
      await _openQuranAtVerse(session.contentKey);
      return;
    }
    await _openFlow(StudyFlow.quran);
  }

  StudySessionEntry? get _latestSession {
    final List<StudySessionEntry>? sessions = _stats?.recentSessions;
    if (sessions == null || sessions.isEmpty) {
      return null;
    }
    return sessions.first;
  }

  String _sessionKindLabel(String kind) {
    switch (kind) {
      case 'vocabulary':
        return 'Vocabulary';
      case 'tajwid':
        return 'Tajwid';
      default:
        return 'Quran';
    }
  }

  Widget _heroFocusChip({
    required Key key,
    required String label,
    required ColorScheme scheme,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      key: key,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: scheme.onPrimary.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: scheme.onPrimary.withValues(alpha: 0.35)),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: scheme.onPrimary,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 220),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (Widget child, Animation<double> animation) {
        return FadeTransition(
          opacity: animation,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0.02, 0),
              end: Offset.zero,
            ).animate(animation),
            child: child,
          ),
        );
      },
      child: _flow == null ? _buildHub() : _buildFlow(_flow!),
    );
  }

  Widget _buildFlow(StudyFlow flow) {
    void back() {
      // Permintaan flow yang masih menunggu refresh deck tidak boleh membuka
      // layar lagi setelah pengguna menekan kembali.
      _flowToken++;
      setState(() => _flow = null);
      _load();
    }

    switch (flow) {
      case StudyFlow.quran:
        return QuranStudyFlow(
          key: const ValueKey<String>('quran-flow'),
          db: widget.db,
          settings: _settings,
          repository: _repository,
          corpus: _corpus,
          studyDecks: _decks,
          initialVerseId: _quranInitialVerseId,
          onBack: back,
          onProgressChanged: _refreshProgress,
          onOpenTajwid: (String verseId) =>
              _openTajwidFromSearch(verseId: verseId),
        );
      case StudyFlow.vocabulary:
        return VocabularyStudyFlow(
          key: const ValueKey<String>('vocabulary-flow'),
          settings: _settings,
          repository: _repository,
          onBack: back,
          onProgressChanged: _refreshProgress,
          initialQuery: _vocabularyInitialQuery,
          weakItems: _stats?.weakItems ?? const <StudyWeakItem>[],
          corpus: _corpus,
        );
      case StudyFlow.tajwid:
        return TajwidStudyFlow(
          key: const ValueKey<String>('tajwid-flow'),
          db: widget.db,
          settings: _settings,
          corpus: _corpus,
          repository: _repository,
          onProgressChanged: _refreshProgress,
          onBack: back,
          initialLaw: _tajwidInitialLaw,
          initialVerseId: _tajwidInitialVerse,
          onOpenQuran: _openQuranAtVerse,
        );
      case StudyFlow.general:
        return GeneralSearchFlow(
          key: const ValueKey<String>('general-flow'),
          db: widget.db,
          settings: _settings,
          repository: _repository,
          corpus: _corpus,
          onBack: back,
          onDeckCreated: () {
            _refreshDecks();
            widget.onStudyDataChanged?.call();
          },
          onOpenQuran: _openQuranFromSearch,
          onOpenTajwidLaw: (String law) => _openTajwidFromSearch(law: law),
          onOpenTajwidVerse: (String verseId) =>
              _openTajwidFromSearch(verseId: verseId),
          onOpenVocabulary: _openVocabularyFromSearch,
        );
    }
  }

  Widget _buildHub() {
    if (_loading) {
      return const Center(
        key: ValueKey<String>('study-loading'),
        child: CircularProgressIndicator(),
      );
    }
    if (_error != null) {
      return Center(
        key: const ValueKey<String>('study-error'),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _load,
                icon: const Icon(Icons.refresh),
                label: const Text('Coba lagi'),
              ),
            ],
          ),
        ),
      );
    }
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final StudyProgressStats? stats = _stats;
    final int sessions = stats?.totalSessions ?? 0;
    final int activeDays = stats?.activeDays ?? 0;
    final int weakItems = stats?.weakItems.length ?? 0;
    final WeakFocusSummary weakFocus = WeakFocusSummary.fromWeakItems(
      stats?.weakItems ?? const <StudyWeakItem>[],
      QFlowCorpus.vocabulary,
    );
    final int retention = sessions == 0
        ? 0
        : ((((stats!.veryStrong + stats.fairlyStrong) / sessions) * 100)
              .round());
    final StudySessionEntry? latest = _latestSession;

    return ListView(
      key: const ValueKey<String>('study-hub'),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: <Widget>[
        Text(
          QFlowL10n.of(context).studyHubEyebrow,
          style: Theme.of(context).textTheme.labelSmall
              ?.copyWith(color: scheme.primary, letterSpacing: 0.9),
        ),
        const SizedBox(height: 4),
        Text(
          QFlowL10n.of(context).studyHubHeading,
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 4),
        Text(
          QFlowL10n.of(context).studyHubSubtitle,
          style: TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: <Color>[
                scheme.primary,
                scheme.primary.withValues(alpha: 0.82),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(22),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Icon(
                    Icons.eco_outlined,
                    size: 17,
                    color: scheme.onPrimary.withValues(alpha: 0.9),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '$activeDays hari aktif · $sessions sesi',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: scheme.onPrimary.withValues(alpha: 0.9),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                sessions == 0
                    ? 'Mulai satu ayat hari ini.'
                    : 'Retensi semua sesi $retention%',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: scheme.onPrimary,
                  height: 1.2,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                sessions == 0
                    ? 'Pilih deck di bawah; hasil evaluasi 1–3 akan muncul '
                          'di Statistik.'
                    : '$weakItems item perlu diulang. Lanjutkan dengan tenang.',
                style: TextStyle(
                  fontSize: 12,
                  height: 1.45,
                  color: scheme.onPrimary.withValues(alpha: 0.86),
                ),
              ),
              if (!weakFocus.isEmpty) ...<Widget>[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: <Widget>[
                    if (weakFocus.topTajwidLaw != null)
                      _heroFocusChip(
                        key: const ValueKey<String>('study-weak-tajwid-chip'),
                        label:
                            'Fokus Tajwid: ${weakFocus.topTajwidLaw} (${weakFocus.tajwidWeakCount})',
                        scheme: scheme,
                        onTap: () =>
                            _openTajwidFromSearch(law: weakFocus.topTajwidLaw),
                      ),
                    if (weakFocus.topVocabRoot != null)
                      _heroFocusChip(
                        key: const ValueKey<String>('study-weak-root-chip'),
                        label:
                            'Fokus Akar: ${weakFocus.topVocabRoot} (${weakFocus.vocabWeakCount})',
                        scheme: scheme,
                        onTap: () =>
                            _openVocabularyFromSearch(weakFocus.topVocabRoot!),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (latest != null) ...<Widget>[
          Card(
            key: ValueKey<String>('study-resume-${latest.contentKey}'),
            margin: const EdgeInsets.only(bottom: 10),
            color: scheme.primaryContainer.withValues(alpha: 0.45),
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: scheme.primary,
                foregroundColor: scheme.onPrimary,
                child: const Icon(Icons.play_arrow_rounded),
              ),
              title: Text(
                'Lanjutkan ${latest.title}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              subtitle: Text(
                '${_sessionKindLabel(latest.kind)} · ${latest.scoreLabel}',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _resumeSession(latest),
            ),
          ),
        ],
        _StudyCategoryCard(
          icon: '📖',
          title: 'Deck Quran',
          description:
              '30 Juz → Surah → rentang ayat, murottal Qari per ayat, '
              'warna Tajwid, dan 3 tingkat ingatan.',
          featured: true,
          count: '114 surah · 6.236 ayat',
          onTap: () => _openFlow(StudyFlow.quran),
        ),
        _StudyCategoryCard(
          icon: '🗣️',
          title: 'Vocabulary',
          description:
              'Kosakata Arab per topik dengan filter langsung dan contoh '
              'kalimat.',
          count: '${QFlowCorpus.vocabulary.length} kata',
          onTap: () => _openFlow(StudyFlow.vocabulary),
        ),
        _StudyCategoryCard(
          icon: '🎨',
          title: 'Tajwid',
          description:
              'Jalur pilih ayat atau pilih hukum, mode belajar/tes, audio '
              'Qari, dan rekam uji. Anotasi bertahap pada ayat terpilih.',
          count:
              '${TajwidCatalog.items.length} contoh · '
              '${TajwidCatalog.laws.length} hukum',
          onTap: () => _openFlow(StudyFlow.tajwid),
        ),
        _StudyCategoryCard(
          icon: '🔍',
          title: 'General · Pencarian',
          description:
              'Cari kata Indonesia/Arab, buka ayat, lalu jadikan bahan '
              'murojaah di Deck Quran.',
          featured: true,
          count: '${_decks.length} deck murojaah',
          onTap: () => _openFlow(StudyFlow.general),
        ),
        if (stats != null && stats.weakItems.isNotEmpty) ...<Widget>[
          const SizedBox(height: 10),
          Text(
            'PERLU DIULANG',
            style: Theme.of(context).textTheme.labelSmall
                ?.copyWith(color: scheme.onSurfaceVariant, letterSpacing: 0.8),
          ),
          const SizedBox(height: 6),
          for (final StudyWeakItem item in stats.weakItems.take(3))
            Card(
              key: ValueKey<String>('study-weak-${item.contentKey}'),
              margin: const EdgeInsets.only(bottom: 7),
              child: ListTile(
                dense: true,
                leading: Icon(Icons.replay, color: scheme.error, size: 20),
                title: Text(
                  item.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  item.surah == null
                      ? 'Evaluasi terakhir: Masih Tidak Ingat'
                      : '${item.surah} : ${item.ayah} · perlu diulang',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _openWeakItem(item),
              ),
            ),
        ],
      ],
    );
  }
}

class _StudyCategoryCard extends StatelessWidget {
  final String icon;
  final String title;
  final String description;
  final String count;
  final bool featured;
  final VoidCallback onTap;

  const _StudyCategoryCard({
    required this.icon,
    required this.title,
    required this.description,
    required this.count,
    required this.onTap,
    this.featured = false,
  });

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      color: featured ? scheme.primaryContainer.withValues(alpha: 0.55) : null,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: scheme.surface.withValues(alpha: 0.7),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(icon, style: const TextStyle(fontSize: 21)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            title,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        Icon(
                          Icons.arrow_forward,
                          size: 17,
                          color: scheme.primary,
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      description,
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.42,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 7),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.surface,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        count,
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
