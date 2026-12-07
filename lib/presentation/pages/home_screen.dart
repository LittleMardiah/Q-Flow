import 'dart:async';

import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';

import '../../data/audio/qari_profiles.dart';
import '../../data/repositories/deck_repository_impl.dart';
import '../../data/repositories/study_repository_impl.dart';
import '../../domain/usecases/amortisation_service.dart';
import '../../domain/usecases/review_service.dart';
import '../../data/repositories/quran_memorization_store.dart';
import '../../domain/entities/settings_model.dart';
import '../l10n/qflow_l10n.dart';
import '../navigation/qflow_route.dart';
import '../theme/qflow_theme.dart';
import 'review_screen.dart';

class _HomeData {
  final List<_DeckRow> decks;
  final int frozenCards;
  final DateTime? frozenUntil;
  final int studySessions;
  final int activeDays;
  final List<StudyDeckEntry> studyDecks;
  final List<StudySessionEntry> recentSessions;

  /// Model 6: metrik `Ayat Hafal` dari penanda `quran_memorization`.
  final int memorizedVerses;

  /// Model 6: jumlah hukum Tajwid yang aktif di Setelan (0..10).
  final int tajwidLawCount;

  /// Model 6: posisi terakhir dibaca untuk hero `Terakhir Dibaca`.
  final QuranLastPosition? lastRead;

  const _HomeData({
    required this.decks,
    required this.frozenCards,
    this.frozenUntil,
    this.studySessions = 0,
    this.activeDays = 0,
    this.studyDecks = const <StudyDeckEntry>[],
    this.recentSessions = const <StudySessionEntry>[],
    this.memorizedVerses = 0,
    this.tajwidLawCount = 10,
    this.lastRead,
  });
}

class _DeckRow {
  final String id;
  final String name;
  final String category;
  final int totalCards;
  final int dueCards;
  final int newCards;
  final String colorHex;
  final String iconEmoji;

  const _DeckRow({
    required this.id,
    required this.name,
    required this.category,
    required this.totalCards,
    required this.dueCards,
    required this.newCards,
    required this.colorHex,
    required this.iconEmoji,
  });
}

class HomeScreen extends StatefulWidget {
  final Database? db;
  final ValueNotifier<int>? refreshListenable;
  final VoidCallback? onOpenStudy;
  final ValueChanged<StudySessionEntry>? onOpenSession;
  final VoidCallback? onReviewCompleted;

  /// Membuka halaman Model 6 `Baca Quran` (Mushaf Bertajwid).
  final VoidCallback? onOpenMushaf;

  /// Membuka tab Kosakata (Model 6 baris navigasi III).
  final VoidCallback? onOpenVocabulary;

  /// Membuka tab Review FSRS (Model 6 baris navigasi III/Review).
  final VoidCallback? onOpenReview;

  /// Jumlah hukum Tajwid aktif (0..10) untuk metrik `Hukum Tajwid X/10`.
  final int tajwidLawCount;

  /// Setelan hidup agar metrik Tajwid & posisi baca mengikuti perubahan di
  /// halaman Setelan tanpa perlu membuka ulang aplikasi.
  final ValueNotifier<SettingsModel>? settingsListenable;

  const HomeScreen({
    super.key,
    this.db,
    this.refreshListenable,
    this.settingsListenable,
    this.onOpenStudy,
    this.onOpenSession,
    this.onReviewCompleted,
    this.onOpenMushaf,
    this.onOpenVocabulary,
    this.onOpenReview,
    this.tajwidLawCount = 10,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  /// Future disimpan agar rebuild biasa (mis. banner/snackbar) tidak memicu
  /// query baru; hanya refresh yang benar-benar meminta data yang memuat ulang.
  late Future<_HomeData> _future;
  _HomeData? _lastData;
  bool _openingDeck = false;
  bool _openingHistory = false;
  bool _creatingDeck = false;

  @override
  void initState() {
    super.initState();
    widget.refreshListenable?.addListener(_onRefreshRequested);
    widget.settingsListenable?.addListener(_onRefreshRequested);
    _future = _tracked(_loadHomeData);
  }

  @override
  void dispose() {
    widget.refreshListenable?.removeListener(_onRefreshRequested);
    widget.settingsListenable?.removeListener(_onRefreshRequested);
    super.dispose();
  }

  void _onRefreshRequested() {
    if (mounted) {
      _reload();
    }
  }

  /// Muat ulang tanpa mengosongkan data yang sudah tampil. Bila permintaan
  /// lama selesai belakangan, FutureBuilder hanya memakai future terbaru.
  void _reload() {
    setState(() {
      _future = _tracked(_loadHomeData);
    });
  }

  /// Future.sync menangkap kegagalan yang dilempar sinkron (mis. koneksi DB
  /// tertutup) agar tidak lolos sebagai exception tak tertangani dari setState.
  Future<_HomeData> _tracked(Future<_HomeData> Function() load) {
    final Future<_HomeData> future = Future<_HomeData>.sync(load)
        .then((_HomeData data) {
          _lastData = data;
          return data;
        });
    // FutureBuilder baru berlangganan pada frame berikutnya. Listener ini
    // mencegah error cepat (mis. DB tertutup) dilaporkan sebagai unhandled;
    // FutureBuilder tetap menerima error yang sama untuk menampilkan retry.
    unawaited(future.then<void>((_) {}, onError: (Object _, StackTrace _) {}));
    return future;
  }

  Future<_HomeData> _loadHomeData() async {
    final Database? db = widget.db;
    if (db == null) {
      return const _HomeData(decks: <_DeckRow>[], frozenCards: 0);
    }

    final List<Map<String, Object?>> rows = await db.query(
      'decks',
      where: 'is_deleted = 0',
      // Tie-break rowid: deck pada detik yang sama tidak bertukar posisi saat
      // Home dimuat ulang berulang kali.
      orderBy: 'created_at_unix ASC, rowid ASC',
    );

    final ReviewService reviewService = ReviewService(db);
    final List<_DeckRow> decks = <_DeckRow>[];

    for (final Map<String, Object?> row in rows) {
      final String deckId = row['id'] as String;

      // F008 finalization: bersihkan freeze yang sudah lewat kadaluarsanya.
      await AmortisationService.unfreezeExpiredCards(db, deckId);

      final int dueCount = await reviewService.getCardsDueCount(deckId);
      decks.add(
        _DeckRow(
          id: deckId,
          name: row['name'] as String? ?? 'Untitled Deck',
          category: row['category'] as String? ?? 'general',
          totalCards: (row['total_cards'] as num?)?.toInt() ?? 0,
          dueCards: dueCount,
          newCards: (row['new_cards'] as num?)?.toInt() ?? 0,
          colorHex: row['color_hex'] as String? ?? '#3498DB',
          iconEmoji: row['icon_emoji'] as String? ?? '📚',
        ),
      );
    }

    final int now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final List<Map<String, Object?>> frozen = await db.rawQuery(
      '''
      SELECT COUNT(*) as cnt, COALESCE(MAX(frozen_until_unix), 0) as mx
      FROM cards
      WHERE frozen_until_unix IS NOT NULL
        AND frozen_until_unix > ?
        AND is_deleted = 0
      ''',
      <Object?>[now],
    );

    final int frozenCards = (frozen.first['cnt'] as num?)?.toInt() ?? 0;
    final int maxFrozen = (frozen.first['mx'] as num?)?.toInt() ?? 0;

    int studySessions = 0;
    int activeDays = 0;
    List<StudyDeckEntry> studyDecks = const <StudyDeckEntry>[];
    List<StudySessionEntry> recentSessions = const <StudySessionEntry>[];
    try {
      final StudyRepositoryImpl studyRepo = StudyRepositoryImpl(db);
      // Home hanya butuh tiga kartu dan tidak menampilkan item lemah. Jangan
      // dekode 500 sesi / jalankan subquery item lemah pada setiap refresh.
      final StudyProgressStats stats = await studyRepo.getStats(
        recentLimit: 3,
        includeWeakItems: false,
      );
      studySessions = stats.totalSessions;
      activeDays = stats.activeDays;
      studyDecks = await studyRepo.getDecks();
      recentSessions = stats.recentSessions;
    } catch (_) {
      // Ringkasan Study bersifat pelengkap; kegagalan tabel progres tidak
      // boleh memblokir daftar deck review yang sudah ada.
    }

    int memorizedVerses = 0;
    QuranLastPosition? lastRead;
    try {
      final QuranMemorizationStore store = QuranMemorizationStore(db);
      final QuranMemorySummary memory = await store.summary();
      memorizedVerses = memory.memorized;
      lastRead = await store.lastPosition();
    } catch (_) {
      // Metrik hafalan bersifat pelengkap; jangan blokir daftar deck.
    }

    int activeLaws = widget.tajwidLawCount;
    final SettingsModel? liveSettings = widget.settingsListenable?.value;
    if (liveSettings != null) {
      activeLaws = 0;
      for (final String key in liveSettings.tajwidLawToggles.keys) {
        if (liveSettings.tajwidLawToggles[key] ?? false) {
          activeLaws++;
        }
      }
    }

    return _HomeData(
      memorizedVerses: memorizedVerses,
      tajwidLawCount: activeLaws,
      lastRead: lastRead,
      decks: decks,
      frozenCards: frozenCards,
      frozenUntil: maxFrozen > 0
          ? DateTime.fromMillisecondsSinceEpoch(maxFrozen * 1000)
          : null,
      studySessions: studySessions,
      activeDays: activeDays,
      studyDecks: studyDecks,
      recentSessions: recentSessions,
    );
  }

  Future<void> _onDeckTap(_DeckRow deck) async {
    // Ketukan ganda tidak boleh menumpuk dua rute ReviewScreen.
    if (_openingDeck) {
      return;
    }
    _openingDeck = true;
    try {
      await Navigator.of(context).push(
        QFlowPageRoute<void>(
          builder: (_) =>
              ReviewScreen(db: widget.db, deckId: deck.id, deckName: deck.name),
        ),
      );
    } finally {
      _openingDeck = false;
    }
    if (!mounted) {
      return;
    }
    // Review mengubah jadwal kartu; muat ulang ringkasan Home setelah kembali.
    // Callback MainScaffold juga menyegarkan tab lain yang menyimpan cache.
    widget.onReviewCompleted?.call();
    if (mounted) {
      _reload();
    }
  }

  Future<void> _openSessionHistory() async {
    final Database? db = widget.db;
    if (db == null || _openingHistory) {
      return;
    }
    _openingHistory = true;
    try {
      final StudySessionEntry? selected =
          await showModalBottomSheet<StudySessionEntry>(
            context: context,
            isScrollControlled: true,
            useSafeArea: true,
            showDragHandle: true,
            builder: (BuildContext context) => FractionallySizedBox(
              heightFactor: 0.86,
              child: _SessionHistorySheet(
                db: db,
                onOpenSession: widget.onOpenSession,
              ),
            ),
          );
      if (selected != null && mounted) {
        widget.onOpenSession?.call(selected);
      }
    } finally {
      _openingHistory = false;
    }
  }

  Future<void> _onCreateNewDeck() async {
    final Database? db = widget.db;
    if (db == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(QFlowL10n.of(context).homeDatabaseUnavailable)),
      );
      return;
    }
    // Ketukan ganda pada FAB tidak boleh membuka dua dialog/INSERT.
    if (_creatingDeck) {
      return;
    }
    _creatingDeck = true;
    try {
      final _NewDeckDraft? draft = await showDialog<_NewDeckDraft>(
        context: context,
        builder: (_) => const _CreateDeckDialog(),
      );
      if (draft == null || !mounted) {
        return;
      }
      await DeckRepositoryImpl(db)
          .createDeck(name: draft.name, category: draft.category);
      if (!mounted) {
        return;
      }
      _reload();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(QFlowL10n.of(context).homeDeckCreated(draft.name)),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(QFlowL10n.of(context).homeDeckCreateFailed('$e')),
          ),
        );
      }
    } finally {
      _creatingDeck = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _onCreateNewDeck,
        elevation: 1,
        icon: const Icon(Icons.add),
        label: Text(QFlowL10n.of(context).createNewDeck),
      ),
      body: FutureBuilder<_HomeData>(
        future: _future,
        builder: (BuildContext context, AsyncSnapshot<_HomeData> snapshot) {
          // Data terakhir dipertahankan saat refresh berjalan agar ringkasan
          // tidak berkedip menjadi spinner pada pembaruan beruntun.
          final _HomeData? current = snapshot.data ?? _lastData;
          if (snapshot.connectionState == ConnectionState.waiting &&
              current == null) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError && current == null) {
            return _HomeErrorState(onRetry: _reload);
          }

          final _HomeData data =
              current ?? const _HomeData(decks: <_DeckRow>[], frozenCards: 0);
          final List<_DeckRow> decks = data.decks;
          final int totalDue = decks.fold<int>(
            0,
            (int sum, _DeckRow deck) => sum + deck.dueCards,
          );

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 116),
            children: <Widget>[
              if (data.frozenCards > 0)
                _FrozenBanner(count: data.frozenCards, until: data.frozenUntil),
              _TodayHero(
                deckCount: decks.length,
                dueCount: totalDue,
                sessions: data.studySessions,
                activeDays: data.activeDays,
              ),
              const SizedBox(height: 14),
              _Model6Hero(
                activeDays: data.activeDays,
                lastReadLabel: data.lastRead?.label,
                qariName: QariProfiles.displayName(
                  widget.settingsListenable?.value.qariId ??
                      SettingsModel.defaultQariId,
                ),
                onOpenMushaf: widget.onOpenMushaf,
              ),
              const SizedBox(height: 12),
              _Model6Metrics(
                memorizedVerses: data.memorizedVerses,
                fsrsQueue: totalDue,
                tajwidLawCount: data.tajwidLawCount,
              ),
              const SizedBox(height: 14),
              _Model6NavRows(
                onOpenMushaf: widget.onOpenMushaf,
                onOpenStudy: widget.onOpenStudy,
                onOpenVocabulary: widget.onOpenVocabulary,
              ),
              const SizedBox(height: 16),
              _DeckListHeader(deckCount: decks.length, dueCount: totalDue),
              const SizedBox(height: 10),
              if (decks.isEmpty)
                const _EmptyDeckState()
              else
                for (final _DeckRow deck in decks)
                  _DeckCard(deck: deck, onTap: () => _onDeckTap(deck)),
              if (data.studyDecks.isNotEmpty) ...<Widget>[
                const SizedBox(height: 16),
                Card(
                  color: Theme.of(context).colorScheme.primaryContainer
                      .withValues(alpha: 0.55),
                  child: ListTile(
                    leading: const Icon(Icons.bookmark_outline),
                    title: Text(
                      QFlowL10n.of(context)
                          .homeStudyDecks(data.studyDecks.length),
                    ),
                    subtitle: Text(
                      QFlowL10n.of(context).homeStudyDecksSubtitle,
                    ),
                    trailing: const Icon(Icons.arrow_forward),
                    onTap: widget.onOpenStudy,
                  ),
                ),
              ],
              if (data.recentSessions.isNotEmpty) ...<Widget>[
                const SizedBox(height: 16),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        QFlowL10n.of(context).homeRecentHeader,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          letterSpacing: 0.7,
                        ),
                      ),
                    ),
                    TextButton(
                      key: const ValueKey<String>('home-history-open'),
                      onPressed: _openSessionHistory,
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                      child: Text(QFlowL10n.of(context).homeSeeAll),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                for (final StudySessionEntry session in data.recentSessions)
                  Card(
                    key: ValueKey<String>('home-recent-${session.contentKey}'),
                    margin: const EdgeInsets.only(bottom: 7),
                    child: ListTile(
                      dense: true,
                      leading: CircleAvatar(
                        radius: 17,
                        backgroundColor: Theme.of(context)
                            .colorScheme
                            .primaryContainer,
                        child: Text(
                          '${session.score}',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        ),
                      ),
                      title: Text(
                        session.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        '${QFlowL10n.of(context).statsDistributionLabel(session.score)} · '
                        '${QFlowL10n.of(context).studyKindLabel(session.kind)}',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: widget.onOpenSession == null
                          ? null
                          : () => widget.onOpenSession!(session),
                    ),
                  ),
              ],
            ],
          );
        },
      ),
    );
  }
}

/// Riwayat bertahap dengan query yang baru berjalan saat sheet dibuka.
/// Halaman pertama 30 sesi; filter memakai ulang query yang sama di SQLite.
class _SessionHistorySheet extends StatefulWidget {
  final Database db;
  final ValueChanged<StudySessionEntry>? onOpenSession;

  const _SessionHistorySheet({required this.db, this.onOpenSession});

  @override
  State<_SessionHistorySheet> createState() => _SessionHistorySheetState();
}

class _SessionHistorySheetState extends State<_SessionHistorySheet> {
  static const int _pageSize = 30;

  final ScrollController _scroll = ScrollController();
  final List<StudySessionEntry> _sessions = <StudySessionEntry>[];
  String? _kindFilter;
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = false;
  String? _error;
  int _requestToken = 0;

  @override
  void initState() {
    super.initState();
    _loadFirstPage();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _loadFirstPage() async {
    final int token = ++_requestToken;
    setState(() {
      _loading = true;
      _error = null;
      _sessions.clear();
      _hasMore = false;
    });
    try {
      final List<StudySessionEntry> rows = await StudyRepositoryImpl(widget.db)
          .getSessionHistory(kind: _kindFilter, limit: _pageSize + 1);
      if (!mounted || token != _requestToken) {
        return;
      }
      setState(() {
        _sessions.addAll(rows.take(_pageSize));
        _hasMore = rows.length > _pageSize;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || token != _requestToken) {
        return;
      }
      setState(() {
        _loading = false;
        _error = QFlowL10n.of(context).homeHistoryLoadFailed('$e');
      });
    }
  }

  Future<void> _loadMore() async {
    if (_loadingMore || !_hasMore) {
      return;
    }
    final int token = _requestToken;
    setState(() => _loadingMore = true);
    try {
      final List<StudySessionEntry> rows = await StudyRepositoryImpl(widget.db)
          .getSessionHistory(
            kind: _kindFilter,
            limit: _pageSize + 1,
            offset: _sessions.length,
          );
      if (!mounted || token != _requestToken) {
        return;
      }
      setState(() {
        _sessions.addAll(rows.take(_pageSize));
        _hasMore = rows.length > _pageSize;
        _loadingMore = false;
      });
    } catch (e) {
      if (!mounted || token != _requestToken) {
        return;
      }
      setState(() {
        _loadingMore = false;
        _error = QFlowL10n.of(context).homeHistoryLoadFailed('$e');
      });
    }
  }

  void _applyFilter(String? kind) {
    if (_kindFilter == kind) {
      return;
    }
    _kindFilter = kind;
    _loadFirstPage();
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                QFlowL10n.of(context).homeHistoryTitle,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 2),
              Text(
                QFlowL10n.of(context).homeHistorySubtitle,
                style: TextStyle(
                  fontSize: 12.5,
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: <Widget>[
                  ChoiceChip(
                    key: const ValueKey<String>('history-filter-all'),
                    label: Text(QFlowL10n.of(context).homeHistoryAll),
                    selected: _kindFilter == null,
                    onSelected: (_) => _applyFilter(null),
                  ),
                  ChoiceChip(
                    key: const ValueKey<String>('history-filter-quran'),
                    label: const Text('Quran'),
                    selected: _kindFilter == 'quran',
                    onSelected: (_) => _applyFilter('quran'),
                  ),
                  ChoiceChip(
                    key: const ValueKey<String>('history-filter-vocabulary'),
                    label: const Text('Vocabulary'),
                    selected: _kindFilter == 'vocabulary',
                    onSelected: (_) => _applyFilter('vocabulary'),
                  ),
                ],
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(child: _buildBody(scheme)),
      ],
    );
  }

  Widget _buildBody(ColorScheme scheme) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _loadFirstPage,
                icon: const Icon(Icons.refresh),
                label: Text(QFlowL10n.of(context).retryAction),
              ),
            ],
          ),
        ),
      );
    }
    if (_sessions.isEmpty) {
      return Center(
        child: Text(
          _kindFilter == null
              ? QFlowL10n.of(context).homeHistoryEmpty
              : QFlowL10n.of(context).homeHistoryEmptyKind(
                  QFlowL10n.of(context).studyKindLabel(_kindFilter!),
                ),
          style: TextStyle(color: scheme.onSurfaceVariant),
        ),
      );
    }
    return ListView.separated(
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
      itemCount: _sessions.length + (_hasMore ? 1 : 0),
      separatorBuilder: (_, _) => const SizedBox(height: 2),
      itemBuilder: (BuildContext context, int index) {
        if (index == _sessions.length) {
          return Center(
            child: _loadingMore
                ? const Padding(
                    padding: EdgeInsets.all(14),
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                : TextButton.icon(
                    key: const ValueKey<String>('history-load-more'),
                    onPressed: _loadMore,
                    icon: const Icon(Icons.expand_more),
                    label: Text(QFlowL10n.of(context).homeHistoryLoadMore),
                  ),
          );
        }
        final StudySessionEntry session = _sessions[index];
        return ListTile(
          key: ValueKey<String>('history-session-${session.id}'),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          leading: CircleAvatar(
            backgroundColor: scheme.primaryContainer,
            child: Text(
              '${session.score}',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                color: scheme.primary,
                fontFeatures: QFlowTheme.tabularFigures,
              ),
            ),
          ),
          title: Text(
            session.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: Text(
            '${QFlowL10n.of(context).studyKindLabel(session.kind)} · '
            '${QFlowL10n.of(context).statsDistributionLabel(session.score)} · '
            '${_formatHistoryDate(context, session.createdAt)}',
          ),
          trailing: widget.onOpenSession == null
              ? null
              : const Icon(Icons.chevron_right),
          onTap: widget.onOpenSession == null
              ? null
              : () => Navigator.of(context).pop(session),
        );
      },
    );
  }

  static String _formatHistoryDate(BuildContext context, DateTime value) {
    final QFlowL10n l10n = QFlowL10n.of(context);
    final DateTime date = value.toLocal();
    final DateTime now = DateTime.now();
    final DateTime today = DateTime(now.year, now.month, now.day);
    final DateTime day = DateTime(date.year, date.month, date.day);
    final int diff = today.difference(day).inDays;
    if (diff == 0) {
      return l10n.homeToday;
    }
    if (diff == 1) {
      return l10n.homeYesterday;
    }
    return '${date.day} ${l10n.monthShort(date.month)} ${date.year}';
  }
}

class _TodayHero extends StatelessWidget {
  final int deckCount;
  final int dueCount;
  final int sessions;
  final int activeDays;

  const _TodayHero({
    required this.deckCount,
    required this.dueCount,
    required this.sessions,
    required this.activeDays,
  });

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final QFlowL10n l10n = QFlowL10n.of(context);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: <Color>[
            scheme.primary,
            scheme.primary.withValues(alpha: 0.84),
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
                size: 16,
                color: scheme.onPrimary.withValues(alpha: 0.9),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  activeDays == 0
                      ? l10n.homeHeroStreakStart
                      : l10n.homeHeroActive(activeDays, sessions),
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
          const SizedBox(height: 9),
          Text(
            l10n.homeHeroTitle,
            style: TextStyle(
              fontSize: 19,
              height: 1.3,
              fontWeight: FontWeight.w800,
              color: scheme.onPrimary,
            ),
          ),
          const SizedBox(height: 13),
          Row(
            children: <Widget>[
              // Angka batas ekstrem tidak boleh membuat Row meluber di layar
              // sempit; setiap metrik melebar dan memotong dengan ellipsis.
              Expanded(
                child: _HeroMetric(
                  value: '$deckCount',
                  label: l10n.homeHeroDeckActive,
                  color: scheme.onPrimary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _HeroMetric(
                  value: '$dueCount',
                  label: l10n.homeHeroCardsDue,
                  color: scheme.onPrimary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _HeroMetric(
                  value: '$sessions',
                  label: l10n.homeHeroSessionsDone,
                  color: scheme.onPrimary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeroMetric extends StatelessWidget {
  final String value;
  final String label;
  final Color color;

  const _HeroMetric({
    required this.value,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: color,
          ),
        ),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 10.5,
            color: color.withValues(alpha: 0.82),
          ),
        ),
      ],
    );
  }
}

class _DeckListHeader extends StatelessWidget {
  final int deckCount;
  final int dueCount;

  const _DeckListHeader({required this.deckCount, required this.dueCount});

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final QFlowL10n l10n = QFlowL10n.of(context);
    return Row(
      children: <Widget>[
        Expanded(
          child: Text(
            l10n.homeDecksHeader(deckCount),
            style: Theme.of(context).textTheme.labelSmall
                ?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: scheme.primary.withValues(alpha: 0.11),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            l10n.homeTotalDue(dueCount),
            style: TextStyle(
              color: scheme.primary,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

class _EmptyDeckState extends StatelessWidget {
  const _EmptyDeckState();

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final QFlowL10n l10n = QFlowL10n.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 30, 24, 30),
        child: Column(
          children: <Widget>[
            Container(
              width: 62,
              height: 62,
              decoration: BoxDecoration(
                color: scheme.primaryContainer,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Icon(Icons.menu_book_outlined, color: scheme.primary),
            ),
            const SizedBox(height: 14),
            Text(
              l10n.homeEmptyDecks,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: scheme.onSurfaceVariant, height: 1.45),
            ),
          ],
        ),
      ),
    );
  }
}

class _FrozenBanner extends StatelessWidget {
  final int count;
  final DateTime? until;

  const _FrozenBanner({required this.count, this.until});

  @override
  Widget build(BuildContext context) {
    final QFlowL10n l10n = QFlowL10n.of(context);
    final String date = _formatDate(until) ?? l10n.homeFrozenLater;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: scheme.tertiary.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: scheme.tertiary.withValues(alpha: 0.28)),
      ),
      child: Row(
        children: <Widget>[
          Icon(Icons.ac_unit, size: 20, color: scheme.tertiary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              l10n.homeFrozenBanner(count, date),
              style: TextStyle(
                color: scheme.tertiary,
                fontWeight: FontWeight.w600,
                fontSize: 12.5,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static String? _formatDate(DateTime? date) {
    if (date == null) {
      return null;
    }
    final String y = date.year.toString().padLeft(4, '0');
    final String m = date.month.toString().padLeft(2, '0');
    final String d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }
}

class _DeckCard extends StatelessWidget {
  final _DeckRow deck;
  final VoidCallback onTap;

  const _DeckCard({required this.deck, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final QFlowL10n l10n = QFlowL10n.of(context);
    final Color accent = _parseHex(deck.colorHex);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(13, 13, 13, 13),
          child: Row(
            children: <Widget>[
              Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(
                    QFlowTheme.concentricRadius(
                      QFlowTheme.cardRadius,
                      13,
                      minRadius: 9,
                    ),
                  ),
                ),
                child: Text(
                  deck.iconEmoji,
                  style: const TextStyle(fontSize: 20),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      deck.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: <Widget>[
                        Text(
                          l10n.homeDeckCards(deck.totalCards),
                          style: TextStyle(
                            fontSize: 12.5,
                            color: scheme.onSurfaceVariant,
                            fontFeatures: QFlowTheme.tabularFigures,
                          ),
                        ),
                        _CategoryTag(category: deck.category),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: deck.dueCards > 0
                      ? scheme.error.withValues(alpha: 0.10)
                      : scheme.primary.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  deck.dueCards > 0
                      ? l10n.homeDeckDue(deck.dueCards)
                      : l10n.homeAllCaughtUp,
                  style: TextStyle(
                    color: deck.dueCards > 0 ? scheme.error : scheme.primary,
                    fontWeight: FontWeight.w700,
                    fontSize: 11.5,
                    fontFeatures: QFlowTheme.tabularFigures,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static Color _parseHex(String hex) {
    String cleaned = hex.replaceAll('#', '');
    if (cleaned.length == 6) {
      cleaned = 'FF$cleaned';
    }
    final int? value = int.tryParse(cleaned, radix: 16);
    return value != null ? Color(value) : const Color(0xFF3498DB);
  }
}

class _NewDeckDraft {
  final String name;
  final String category;

  const _NewDeckDraft({required this.name, required this.category});
}

class _CreateDeckDialog extends StatefulWidget {
  const _CreateDeckDialog();

  @override
  State<_CreateDeckDialog> createState() => _CreateDeckDialogState();
}

class _CreateDeckDialogState extends State<_CreateDeckDialog> {
  final TextEditingController _name = TextEditingController();
  String _category = 'quran';
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _submit() {
    final QFlowL10n l10n = QFlowL10n.of(context);
    final String name = _name.text.trim();
    if (name.length < 2) {
      setState(() => _error = l10n.homeDeckNameTooShort);
      return;
    }
    if (name.length > 80) {
      setState(() => _error = l10n.homeDeckNameTooLong);
      return;
    }
    Navigator.of(context).pop(_NewDeckDraft(name: name, category: _category));
  }

  @override
  Widget build(BuildContext context) {
    final QFlowL10n l10n = QFlowL10n.of(context);
    return AlertDialog(
      title: Text(l10n.createNewDeck),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          TextField(
            controller: _name,
            autofocus: true,
            decoration: InputDecoration(
              labelText: l10n.homeDeckNameLabel,
              errorText: _error,
            ),
            onSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _category,
            decoration: InputDecoration(labelText: l10n.homeCategoryLabel),
            items: <DropdownMenuItem<String>>[
              DropdownMenuItem<String>(
                value: 'quran',
                child: Text(l10n.homeCategoryQuran),
              ),
              DropdownMenuItem<String>(
                value: 'vocabulary',
                child: Text(l10n.homeCategoryVocabulary),
              ),
              DropdownMenuItem<String>(
                value: 'tajwid',
                child: Text(l10n.homeCategoryTajwid),
              ),
              DropdownMenuItem<String>(
                value: 'general',
                child: Text(l10n.homeCategoryGeneral),
              ),
            ],
            onChanged: (String? value) {
              if (value != null) {
                setState(() => _category = value);
              }
            },
          ),
        ],
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.homeCancel),
        ),
        FilledButton(onPressed: _submit, child: Text(l10n.homeCreate)),
      ],
    );
  }
}

/// Kegagalan muat Home tidak boleh menampilkan exception mentah tanpa jalan
/// pulih. Data lokal tidak diubah; pengguna dapat mencoba lagi.
class _HomeErrorState extends StatelessWidget {
  final VoidCallback onRetry;

  const _HomeErrorState({required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Center(
      key: const ValueKey<String>('home-error'),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(Icons.cloud_off_outlined, color: scheme.error, size: 30),
            const SizedBox(height: 10),
            Text(
              QFlowL10n.of(context).homeLoadFailed,
              textAlign: TextAlign.center,
              style: TextStyle(color: scheme.onSurfaceVariant, height: 1.45),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: Text(QFlowL10n.of(context).retryAction),
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryTag extends StatelessWidget {
  final String category;

  const _CategoryTag({required this.category});

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final QFlowL10n l10n = QFlowL10n.of(context);
    final String label = category.trim().isEmpty
        ? l10n.homeCategoryGeneral.toUpperCase()
        : _categoryLabel(l10n, category.trim());
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 9.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.5,
          color: scheme.onSurfaceVariant,
        ),
      ),
    );
  }

  static String _categoryLabel(QFlowL10n l10n, String category) {
    switch (category.toLowerCase()) {
      case 'quran':
        return l10n.homeCategoryQuran.toUpperCase();
      case 'vocabulary':
        return l10n.homeCategoryVocabulary.toUpperCase();
      case 'tajwid':
        return l10n.homeCategoryTajwid.toUpperCase();
      case 'general':
        return l10n.homeCategoryGeneral.toUpperCase();
      default:
        return category.toUpperCase();
    }
  }
}

// ─── Model 6: Hero, Strip Metrik, dan Baris Navigasi Editorial ─────────────

/// Hero Model 6: `Terakhir Dibaca`, streak, dan tombol utama
/// `Lanjutkan Baca Mushaf`.
class _Model6Hero extends StatelessWidget {
  final int activeDays;
  final String? lastReadLabel;
  final String qariName;
  final VoidCallback? onOpenMushaf;

  const _Model6Hero({
    required this.activeDays,
    this.lastReadLabel,
    required this.qariName,
    this.onOpenMushaf,
  });

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final QFlowL10n l10n = QFlowL10n.of(context);
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      key: const ValueKey<String>('home-model6-hero'),
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: <Color>[
            scheme.surfaceContainerLowest,
            scheme.primary.withValues(alpha: isDark ? 0.10 : 0.05),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: const BorderRadiusDirectional.only(
          topStart: Radius.circular(32),
          topEnd: Radius.circular(32),
          bottomStart: Radius.circular(32),
          bottomEnd: Radius.circular(12),
        ),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              _Model6Badge(
                key: const ValueKey<String>('home-last-read-badge'),
                label: l10n.lastReadBadge,
                background: scheme.primary.withValues(alpha: 0.10),
                foreground: scheme.primary,
              ),
              _Model6Badge(
                key: const ValueKey<String>('home-streak-badge'),
                // Sengaja berbeda dari hero ringkas agar tidak ada dua teks
                // identik di layar (Model 6 memakai label editorial).
                label: l10n.istiqamahBadge(activeDays),
                background: scheme.secondary.withValues(alpha: 0.12),
                foreground: scheme.secondary,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            lastReadLabel ?? 'Al-Fatihah : 1',
            key: const ValueKey<String>('home-last-read-title'),
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 4),
          Text(
            l10n.qariHeroSummary(qariName),
            key: const ValueKey<String>('home-qari-summary'),
            style: TextStyle(
              fontSize: 12.5,
              height: 1.5,
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              key: const ValueKey<String>('home-lanjutkan-mushaf'),
              onPressed: onOpenMushaf,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Flexible(
                    child: Text(
                      l10n.continueMushaf,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Text('→'),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Model6Badge extends StatelessWidget {
  final String label;
  final Color background;
  final Color foreground;

  const _Model6Badge({
    super.key,
    required this.label,
    required this.background,
    required this.foreground,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: foreground,
        ),
      ),
    );
  }
}

/// Strip 3 metrik tipografis Model 6: Ayat Hafal, Antrean FSRS, Hukum Tajwid.
class _Model6Metrics extends StatelessWidget {
  final int memorizedVerses;
  final int fsrsQueue;
  final int tajwidLawCount;

  const _Model6Metrics({
    required this.memorizedVerses,
    required this.fsrsQueue,
    required this.tajwidLawCount,
  });

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final QFlowL10n l10n = QFlowL10n.of(context);
    return Container(
      key: const ValueKey<String>('home-model6-metrics'),
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 2),
      decoration: BoxDecoration(
        border: Border.symmetric(
          horizontal: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: _Model6Metric(
              valueKey: const ValueKey<String>('home-metric-memorized'),
              value: '$memorizedVerses',
              label: l10n.metricMemorized,
            ),
          ),
          Expanded(
            child: _Model6Metric(
              valueKey: const ValueKey<String>('home-metric-fsrs'),
              value: '$fsrsQueue',
              label: l10n.metricFsrsQueue,
            ),
          ),
          Expanded(
            child: _Model6Metric(
              valueKey: const ValueKey<String>('home-metric-tajwid'),
              value: '$tajwidLawCount/10',
              label: l10n.metricTajwidLaws,
            ),
          ),
        ],
      ),
    );
  }
}

class _Model6Metric extends StatelessWidget {
  final Key valueKey;
  final String value;
  final String label;

  const _Model6Metric({
    required this.valueKey,
    required this.value,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          value,
          key: valueKey,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontFamily: 'serif',
            fontSize: 26,
            fontWeight: FontWeight.w700,
            height: 1.05,
            color: scheme.onSurface,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
        ),
      ],
    );
  }
}

/// Tiga baris navigasi editorial Model 6 (I, II, III).
class _Model6NavRows extends StatelessWidget {
  final VoidCallback? onOpenMushaf;
  final VoidCallback? onOpenStudy;
  final VoidCallback? onOpenVocabulary;

  const _Model6NavRows({
    this.onOpenMushaf,
    this.onOpenStudy,
    this.onOpenVocabulary,
  });

  @override
  Widget build(BuildContext context) {
    final QFlowL10n l10n = QFlowL10n.of(context);
    return Column(
      key: const ValueKey<String>('home-model6-nav'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          l10n.mainSpaces,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.0,
          ),
        ),
        const SizedBox(height: 4),
        _ChapterRow(
          key: const ValueKey<String>('home-nav-quran'),
          roman: 'I',
          title: l10n.navRowQuranTitle,
          description: l10n.navRowQuranDesc,
          onTap: onOpenMushaf,
        ),
        _ChapterRow(
          key: const ValueKey<String>('home-nav-study'),
          roman: 'II',
          title: l10n.navRowStudyTitle,
          description: l10n.navRowStudyDesc,
          onTap: onOpenStudy,
        ),
        _ChapterRow(
          key: const ValueKey<String>('home-nav-vocab'),
          roman: 'III',
          title: l10n.navRowVocabTitle,
          description: l10n.navRowVocabDesc,
          onTap: onOpenVocabulary,
          showDivider: false,
        ),
      ],
    );
  }
}

class _ChapterRow extends StatelessWidget {
  final String roman;
  final String title;
  final String description;
  final VoidCallback? onTap;
  final bool showDivider;

  const _ChapterRow({
    super.key,
    required this.roman,
    required this.title,
    required this.description,
    this.onTap,
    this.showDivider = true,
  });

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 13),
        decoration: BoxDecoration(
          border: showDivider
              ? Border(bottom: BorderSide(color: scheme.outlineVariant))
              : null,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            SizedBox(
              width: 26,
              child: Text(
                roman,
                style: TextStyle(
                  fontFamily: 'serif',
                  fontStyle: FontStyle.italic,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: scheme.secondary,
                ),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    description,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.4,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '→',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: scheme.primary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
