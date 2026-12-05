import 'dart:async';
import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';

import '../../data/repositories/statistics_repository_impl.dart';
import '../../data/repositories/study_repository_impl.dart';
import '../l10n/qflow_l10n.dart';
import '../theme/qflow_semantic_colors.dart';

class StatsScreen extends StatefulWidget {
  final Database? db;

  /// Perubahan progres Study/restore membuat tab statistik memuat ulang data.
  final ValueNotifier<int>? refreshListenable;

  /// Di Web (di mana SQLite lokal tidak tersedia), tampilkan state kosong
  /// yang rapi alih-alih error `Database not available`.
  final bool allowEmptyWhenNoDb;

  const StatsScreen({
    super.key,
    this.db,
    this.refreshListenable,
    this.allowEmptyWhenNoDb = kIsWeb,
  });

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  int _revision = 0;

  static const int _tabCount = 5;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: _tabCount, vsync: this);
    widget.refreshListenable?.addListener(_refreshStats);
  }

  @override
  void didUpdateWidget(covariant StatsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshListenable != widget.refreshListenable) {
      oldWidget.refreshListenable?.removeListener(_refreshStats);
      widget.refreshListenable?.addListener(_refreshStats);
    }
  }

  @override
  void dispose() {
    widget.refreshListenable?.removeListener(_refreshStats);
    _tabController.dispose();
    super.dispose();
  }

  void _refreshStats() {
    if (mounted) {
      setState(() => _revision++);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool canPop = Navigator.of(context).canPop();
    final QFlowL10n l10n = QFlowL10n.of(context);
    final List<String> tabLabels = l10n.statsTabs;
    return Scaffold(
      appBar: canPop ? AppBar(title: Text(l10n.titleStats)) : null,
      body: Column(
        children: <Widget>[
          Material(
            color: Theme.of(context).colorScheme.surface,
            child: TabBar(
              controller: _tabController,
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              tabs: tabLabels.map((String t) => Tab(text: t)).toList(),
            ),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: <Widget>[
                KeyedSubtree(
                  key: ValueKey<String>('stats-overview-$_revision'),
                  child: _OverviewTab(
                    db: widget.db,
                    allowEmptyWhenNoDb: widget.allowEmptyWhenNoDb,
                  ),
                ),
                KeyedSubtree(
                  key: ValueKey<String>('stats-study-$_revision'),
                  child: _StudyTab(
                    db: widget.db,
                    allowEmptyWhenNoDb: widget.allowEmptyWhenNoDb,
                  ),
                ),
                KeyedSubtree(
                  key: ValueKey<String>('stats-retention-$_revision'),
                  child: _RetentionTab(
                    db: widget.db,
                    allowEmptyWhenNoDb: widget.allowEmptyWhenNoDb,
                  ),
                ),
                KeyedSubtree(
                  key: ValueKey<String>('stats-ease-$_revision'),
                  child: _EaseFactorTab(
                    db: widget.db,
                    allowEmptyWhenNoDb: widget.allowEmptyWhenNoDb,
                  ),
                ),
                KeyedSubtree(
                  key: ValueKey<String>('stats-streak-$_revision'),
                  child: _StreakTab(
                    db: widget.db,
                    allowEmptyWhenNoDb: widget.allowEmptyWhenNoDb,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

typedef _AsyncBuilder<T> = Widget Function(BuildContext context, T data);
typedef _AsyncLoader<T> = Future<T> Function(StatisticsRepositoryImpl repo);

class _StatsLoader<T> extends StatefulWidget {
  final Database? db;
  final bool allowEmptyWhenNoDb;
  final _AsyncLoader<T> load;
  final bool Function(T data) isEmpty;
  final Widget empty;
  final _AsyncBuilder<T> builder;

  const _StatsLoader({
    required this.db,
    this.allowEmptyWhenNoDb = false,
    required this.load,
    required this.isEmpty,
    required this.empty,
    required this.builder,
  });

  @override
  State<_StatsLoader<T>> createState() => _StatsLoaderState<T>();
}

class _StatsLoaderState<T> extends State<_StatsLoader<T>> {
  late Future<T?> _future;
  bool _inFlight = false;

  @override
  void initState() {
    super.initState();
    _future = _start();
  }

  Future<T?> _load() async {
    final Database? db = widget.db;
    if (db == null) {
      if (widget.allowEmptyWhenNoDb) {
        return null;
      }
      throw StateError('Database not available');
    }
    return widget.load(StatisticsRepositoryImpl(db));
  }

  /// `Future.sync` + listener error: kegagalan yang selesai sebelum
  /// FutureBuilder berlangganan (mis. retry saat DB tertutup) tidak dilaporkan
  /// sebagai unhandled, namun tetap diteruskan ke FutureBuilder.
  Future<T?> _start() {
    final Future<T?> future = Future<T?>.sync(_load);
    _inFlight = true;
    unawaited(
      future.then<void>(
        (_) => _inFlight = false,
        onError: (Object _, StackTrace _) => _inFlight = false,
      ),
    );
    return future;
  }

  void _retry() {
    // Ketukan berulang saat permintaan masih berjalan diabaikan agar tidak
    // menumpuk query dan memicu kedip spinner berulang.
    if (_inFlight) return;
    setState(() {
      _future = _start();
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<T?>(
      future: _future,
      builder: (BuildContext context, AsyncSnapshot<T?> snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError) {
          return _buildError(context, onRetry: _retry);
        }

        final T? data = snapshot.data;
        if (data == null || widget.isEmpty(data)) {
          return widget.empty;
        }

        return widget.builder(context, data);
      },
    );
  }
}

Widget _buildError(BuildContext context, {required VoidCallback onRetry}) {
  final QFlowL10n l10n = QFlowL10n.of(context);
  return Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.error_outline, size: 48, color: Colors.blueGrey),
          const SizedBox(height: 12),
          Text(l10n.statsErrorMessage, textAlign: TextAlign.center),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: Text(l10n.statsTryAgain),
          ),
        ],
      ),
    ),
  );
}

Widget _buildEmpty(IconData icon, String message) {
  return Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 48, color: Colors.blueGrey),
          const SizedBox(height: 12),
          Text(message, textAlign: TextAlign.center),
        ],
      ),
    ),
  );
}

// ─── Overview ────────────────────────────────────────────────────────────

class _OverviewData {
  final RetentionRateResult retention;
  final DueCardsForecast forecast;
  final DailyStreakResult streak;

  const _OverviewData({
    required this.retention,
    required this.forecast,
    required this.streak,
  });
}

class _OverviewTab extends StatelessWidget {
  final Database? db;
  final bool allowEmptyWhenNoDb;

  const _OverviewTab({this.db, this.allowEmptyWhenNoDb = false});

  @override
  Widget build(BuildContext context) {
    return _StatsLoader<_OverviewData>(
      db: db,
      allowEmptyWhenNoDb: allowEmptyWhenNoDb,
      load: (repo) async {
        final RetentionRateResult retention = await repo.getRetentionRate();
        final DueCardsForecast forecast = await repo.getDueCardsForecast();
        final DailyStreakResult streak = await repo.getDailyStreak();
        return _OverviewData(
          retention: retention,
          forecast: forecast,
          streak: streak,
        );
      },
      isEmpty: (data) => data.retention.totalReviews == 0,
      empty: _buildEmpty(
        Icons.insights,
        QFlowL10n.of(context).statsEmptyMessage,
      ),
      builder: (context, data) {
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _RetentionRateCard(data: data.retention),
            const SizedBox(height: 16),
            _DueForecastCard(forecast: data.forecast),
            const SizedBox(height: 16),
            _StreakBadgeCard(streak: data.streak),
          ],
        );
      },
    );
  }
}

class _RetentionRateCard extends StatelessWidget {
  final RetentionRateResult data;

  const _RetentionRateCard({required this.data});

  Color _retentionColor(double percent, QFlowSemanticColors semantic) {
    if (percent > 70) return semantic.success;
    if (percent >= 50) return semantic.warning;
    return semantic.danger;
  }

  @override
  Widget build(BuildContext context) {
    final QFlowL10n l10n = QFlowL10n.of(context);
    final Color color = _retentionColor(
      data.retentionPercent,
      QFlowSemanticColors.of(context),
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              QFlowL10n.of(context).statsRetentionTitle,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text(
              '${data.retentionPercent.toStringAsFixed(1)}%',
              style: TextStyle(
                fontSize: 52,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              l10n.statsReviewsPassed(
                data.successfulReviews,
                data.totalReviews,
              ),
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }
}

class _DueForecastCard extends StatelessWidget {
  final DueCardsForecast forecast;

  const _DueForecastCard({required this.forecast});

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final QFlowL10n l10n = QFlowL10n.of(context);
    final List<_ForecastBar> bars = [
      _ForecastBar(
        label: l10n.statsForecastToday,
        value: forecast.dueToday,
        color: scheme.primary,
      ),
      _ForecastBar(
        label: l10n.statsForecastDays(7),
        value: forecast.dueIn7Days,
        color: scheme.tertiary,
      ),
      _ForecastBar(
        label: l10n.statsForecastDays(14),
        value: forecast.dueIn14Days,
        color: scheme.secondary,
      ),
      _ForecastBar(
        label: l10n.statsForecastDays(30),
        value: forecast.dueIn30Days,
        color: scheme.primary,
      ),
    ];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              QFlowL10n.of(context).statsForecastTitle,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 180,
              child: BarChart(
                BarChartData(
                  alignment: BarChartAlignment.spaceAround,
                  maxY: _forecastMaxY(bars),
                  minY: 0,
                  barGroups: List<BarChartGroupData>.generate(bars.length, (
                    int i,
                  ) {
                    final _ForecastBar bar = bars[i];
                    return BarChartGroupData(
                      x: i,
                      barRods: [
                        BarChartRodData(
                          toY: bar.value.toDouble(),
                          color: bar.color,
                          width: 24,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ],
                    );
                  }),
                  titlesData: FlTitlesData(
                    leftTitles: const AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 38,
                      ),
                    ),
                    rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 32,
                        getTitlesWidget: (double value, TitleMeta meta) {
                          final int index = value.toInt();
                          if (index < 0 || index >= bars.length) {
                            return const SizedBox.shrink();
                          }
                          return Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              bars[index].label,
                              style: const TextStyle(fontSize: 11),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  gridData: const FlGridData(
                    show: true,
                    drawVerticalLine: false,
                  ),
                  borderData: FlBorderData(show: false),
                  barTouchData: BarTouchData(
                    touchTooltipData: BarTouchTooltipData(
                      getTooltipColor: (_) => scheme.inverseSurface,
                      getTooltipItem:
                          (
                            BarChartGroupData group,
                            int groupIndex,
                            BarChartRodData rod,
                            int rodIndex,
                          ) {
                            return BarTooltipItem(
                              l10n.statsCards(rod.toY.toInt()),
                              TextStyle(color: scheme.onInverseSurface),
                            );
                          },
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  double _forecastMaxY(List<_ForecastBar> bars) {
    final int maxBar = bars.map((_ForecastBar b) => b.value).reduce(math.max);
    if (maxBar <= 0) return 10;
    return (maxBar * 1.2).ceilToDouble();
  }
}

class _ForecastBar {
  final String label;
  final int value;
  final Color color;

  const _ForecastBar({
    required this.label,
    required this.value,
    required this.color,
  });
}

class _StreakBadgeCard extends StatelessWidget {
  final DailyStreakResult streak;

  const _StreakBadgeCard({required this.streak});

  @override
  Widget build(BuildContext context) {
    final QFlowL10n l10n = QFlowL10n.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            const CircleAvatar(
              radius: 28,
              backgroundColor: Color(0xFFFFF3E0),
              child: Icon(
                Icons.local_fire_department,
                color: Color(0xFFE65100),
                size: 32,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              flex: 3,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${streak.currentStreak}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.headlineMedium
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  Text(
                    l10n.statsStreakUnit(streak.currentStreak),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 4,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    l10n.statsBestStreak(streak.longestStreak),
                    maxLines: 2,
                    textAlign: TextAlign.end,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    l10n.statsLongestAllTime,
                    maxLines: 2,
                    textAlign: TextAlign.end,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Study (3-level evaluation) ───────────────────────────────────────────

class _StudyTab extends StatelessWidget {
  final Database? db;
  final bool allowEmptyWhenNoDb;

  const _StudyTab({this.db, this.allowEmptyWhenNoDb = false});

  @override
  Widget build(BuildContext context) {
    return _StatsLoader<StudyProgressStats>(
      db: db,
      allowEmptyWhenNoDb: allowEmptyWhenNoDb,
      load: (_) => StudyRepositoryImpl(db!).getStats(),
      isEmpty: (stats) => stats.totalSessions == 0,
      empty: _buildEmpty(
        Icons.school_outlined,
        QFlowL10n.of(context).statsStudyEmpty,
      ),
      builder: (context, stats) => _StudyStatsBody(stats: stats),
    );
  }
}

class _StudyStatsBody extends StatelessWidget {
  final StudyProgressStats stats;

  const _StudyStatsBody({required this.stats});

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final int retention = stats.totalSessions == 0
        ? 0
        : (((stats.veryStrong + stats.fairlyStrong) / stats.totalSessions) *
                  100)
              .round();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: <Widget>[
                SizedBox(
                  width: 92,
                  height: 92,
                  child: Stack(
                    fit: StackFit.expand,
                    children: <Widget>[
                      CircularProgressIndicator(
                        value: retention / 100,
                        strokeWidth: 9,
                        backgroundColor: scheme.surfaceContainerHighest,
                        color: scheme.primary,
                      ),
                      Center(
                        child: Text(
                          '$retention%',
                          style: TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.w800,
                            color: scheme.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 18),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        QFlowL10n.of(context).statsStudyRetentionTitle,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        QFlowL10n.of(context).statsSessionSummary(
                          stats.totalSessions,
                          stats.activeDays,
                          stats.weakItems.length,
                        ),
                        style: TextStyle(
                          fontSize: 12.5,
                          height: 1.45,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        _ScoreDistributionCard(stats: stats),
        const SizedBox(height: 12),
        _SessionFrequencyCard(
          sessions: stats.recentSessions,
          totalSessions: stats.totalSessions,
        ),
        const SizedBox(height: 12),
        _WeakItemsCard(items: stats.weakItems),
      ],
    );
  }
}

class _ScoreDistributionCard extends StatelessWidget {
  final StudyProgressStats stats;

  const _ScoreDistributionCard({required this.stats});

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final QFlowSemanticColors semantic = QFlowSemanticColors.of(context);
    final QFlowL10n l10n = QFlowL10n.of(context);
    final List<_DistributionRow> rows = <_DistributionRow>[
      _DistributionRow(
        label: l10n.statsDistributionLabel(3),
        count: stats.veryStrong,
        percent: stats.percentOf(stats.veryStrong),
        color: scheme.primary,
      ),
      _DistributionRow(
        label: l10n.statsDistributionLabel(2),
        count: stats.fairlyStrong,
        percent: stats.percentOf(stats.fairlyStrong),
        color: semantic.warning,
      ),
      _DistributionRow(
        label: l10n.statsDistributionLabel(1),
        count: stats.notRemembered,
        percent: stats.percentOf(stats.notRemembered),
        color: semantic.danger,
      ),
    ];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              l10n.statsDistributionTitle,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 14),
            for (final _DistributionRow row in rows) ...<Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      row.label,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Flexible(
                    child: Text(
                      '${row.count} · ${row.percent}%',
                      maxLines: 1,
                      textAlign: TextAlign.end,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: row.color,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  minHeight: 8,
                  value: row.percent / 100,
                  backgroundColor: scheme.surfaceContainerHighest,
                  color: row.color,
                ),
              ),
              const SizedBox(height: 13),
            ],
          ],
        ),
      ),
    );
  }
}

class _DistributionRow {
  final String label;
  final int count;
  final int percent;
  final Color color;

  const _DistributionRow({
    required this.label,
    required this.count,
    required this.percent,
    required this.color,
  });
}

class _SessionFrequencyCard extends StatelessWidget {
  final List<StudySessionEntry> sessions;
  final int totalSessions;

  const _SessionFrequencyCard({
    required this.sessions,
    required this.totalSessions,
  });

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final DateTime today = DateUtils.dateOnly(DateTime.now());
    final List<int> counts = List<int>.filled(7, 0);
    for (final StudySessionEntry session in sessions) {
      final int diff = today
          .difference(DateUtils.dateOnly(session.createdAt))
          .inDays;
      if (diff >= 0 && diff < 7) {
        counts[6 - diff]++;
      }
    }
    final int maxCount = counts.fold<int>(1, math.max);
    final QFlowL10n l10n = QFlowL10n.of(context);
    final List<String> labels = <String>['6', '5', '4', '3', '2', '1', 'K'];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              l10n.statsSessionFrequencyTitle,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(
              sessions.length < totalSessions
                  ? l10n.statsSessionsShown(sessions.length, totalSessions)
                  : l10n.statsAllSessions(sessions.length),
              style: TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 110,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  for (int i = 0; i < 7; i++)
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: <Widget>[
                          Text(
                            '${counts[i]}',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 3),
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            height: 6 + (counts[i] / maxCount) * 60,
                            margin: const EdgeInsets.symmetric(horizontal: 5),
                            decoration: BoxDecoration(
                              color: counts[i] == 0
                                  ? scheme.surfaceContainerHighest
                                  : scheme.primary,
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(5),
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            labels[i],
                            style: TextStyle(
                              fontSize: 9.5,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WeakItemsCard extends StatelessWidget {
  final List<StudyWeakItem> items;

  const _WeakItemsCard({required this.items});

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final QFlowL10n l10n = QFlowL10n.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              l10n.statsWeakTitle,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(
              l10n.statsWeakDesc,
              style: TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 10),
            if (items.isEmpty)
              Text(
                l10n.statsNoWeakItems,
                style: TextStyle(
                  fontSize: 12.5,
                  color: scheme.onSurfaceVariant,
                ),
              )
            else
              for (final StudyWeakItem item in items.take(6))
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  leading: Icon(Icons.replay, color: scheme.error, size: 20),
                  title: Text(
                    item.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    item.surah == null
                        ? l10n.statsWeakRetry
                        : '${item.surah} : ${item.ayah}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

// ─── Retention ───────────────────────────────────────────────────────────

class _RetentionTab extends StatelessWidget {
  final Database? db;
  final bool allowEmptyWhenNoDb;

  const _RetentionTab({this.db, this.allowEmptyWhenNoDb = false});

  @override
  Widget build(BuildContext context) {
    return _StatsLoader<List<DailyRetentionPoint>>(
      db: db,
      allowEmptyWhenNoDb: allowEmptyWhenNoDb,
      load: (repo) => repo.getRetentionTrend(lookbackDays: 30),
      isEmpty: (points) => points.isEmpty,
      empty: _buildEmpty(
        Icons.show_chart,
        QFlowL10n.of(context).statsEmptyMessage,
      ),
      builder: (context, points) {
        final QFlowL10n l10n = QFlowL10n.of(context);
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.statsDailyRetentionTitle,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      l10n.statsDailyRetentionDesc,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      height: 240,
                      child: _RetentionLineChart(points: points),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _RetentionLineChart extends StatelessWidget {
  final List<DailyRetentionPoint> points;

  const _RetentionLineChart({required this.points});

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final int n = points.length;
    final List<FlSpot> spots = <FlSpot>[
      for (int i = 0; i < n; i++)
        FlSpot(i.toDouble(), points[i].retentionPercent),
    ];
    final double maxX = n > 1 ? (n - 1).toDouble() : 1.0;

    return LineChart(
      LineChartData(
        minX: 0,
        maxX: maxX,
        minY: 0,
        maxY: 100,
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            isCurved: true,
            curveSmoothness: 0.35,
            color: scheme.primary,
            barWidth: 3,
            isStrokeCapRound: true,
            dotData: const FlDotData(show: true),
            belowBarData: BarAreaData(
              show: true,
              color: scheme.primary.withValues(alpha: 0.12),
            ),
          ),
        ],
        titlesData: FlTitlesData(
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 38,
              getTitlesWidget: (double value, TitleMeta meta) {
                return Text(
                  '${value.toInt()}%',
                  style: TextStyle(
                    fontSize: 10,
                    color: scheme.onSurfaceVariant,
                  ),
                );
              },
            ),
          ),
          rightTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          topTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 28,
              interval: n > 1 ? n / 4 : 1,
              getTitlesWidget: (double value, TitleMeta meta) {
                final int index = value.round();
                if (index < 0 || index >= n) return const SizedBox.shrink();
                final String date = points[index].date;
                final String label = date.length >= 10
                    ? date.substring(5)
                    : date;
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(label, style: const TextStyle(fontSize: 10)),
                );
              },
            ),
          ),
        ),
        gridData: const FlGridData(show: true, drawVerticalLine: false),
        borderData: FlBorderData(show: false),
        lineTouchData: LineTouchData(
          enabled: spots.isNotEmpty,
          touchTooltipData: LineTouchTooltipData(
            getTooltipColor: (_) => scheme.inverseSurface,
            getTooltipItems: (List<LineBarSpot> touchedSpots) {
              return touchedSpots.map((LineBarSpot spot) {
                final int index = spot.x.round();
                if (index < 0 || index >= n) {
                  return LineTooltipItem(
                    spot.y.toStringAsFixed(1),
                    TextStyle(color: scheme.onInverseSurface),
                  );
                }
                return LineTooltipItem(
                  '${points[index].date}: '
                  '${points[index].retentionPercent.toStringAsFixed(1)}%',
                  TextStyle(color: scheme.onInverseSurface),
                );
              }).toList();
            },
          ),
        ),
      ),
    );
  }
}

// ─── Ease Factor ─────────────────────────────────────────────────────────

class _EaseFactorTab extends StatelessWidget {
  final Database? db;
  final bool allowEmptyWhenNoDb;

  const _EaseFactorTab({this.db, this.allowEmptyWhenNoDb = false});

  @override
  Widget build(BuildContext context) {
    return _StatsLoader<EaseFactorBreakdown>(
      db: db,
      allowEmptyWhenNoDb: allowEmptyWhenNoDb,
      load: (repo) => repo.getEaseFactorBreakdown(),
      isEmpty: (data) => data.easy == 0 && data.normal == 0 && data.hard == 0,
      empty: _buildEmpty(
        Icons.bar_chart,
        QFlowL10n.of(context).statsEmptyMessage,
      ),
      builder: (context, data) {
        final QFlowL10n l10n = QFlowL10n.of(context);
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.statsEaseDistTitle,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      l10n.statsEaseDistDesc,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 16),
                    _EaseHistogram(breakdown: data),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _EaseHistogram extends StatelessWidget {
  final EaseFactorBreakdown breakdown;

  const _EaseHistogram({required this.breakdown});

  @override
  Widget build(BuildContext context) {
    final QFlowSemanticColors semantic = QFlowSemanticColors.of(context);
    final QFlowL10n l10n = QFlowL10n.of(context);
    final List<_EaseBucket> buckets = [
      _EaseBucket(
        label: l10n.statsEaseEasy,
        count: breakdown.easy,
        color: semantic.success,
      ),
      _EaseBucket(
        label: l10n.statsEaseNormal,
        count: breakdown.normal,
        color: semantic.warning,
      ),
      _EaseBucket(
        label: l10n.statsEaseHard,
        count: breakdown.hard,
        color: semantic.danger,
      ),
    ];
    final int maxCount = buckets
        .map((_EaseBucket b) => b.count)
        .reduce(math.max);
    final double scale = maxCount == 0 ? 1 : 100.0 / maxCount;

    return Column(
      children: [
        for (final _EaseBucket bucket in buckets) ...[
          _EaseBucketRow(bucket: bucket, scale: scale),
          const SizedBox(height: 12),
        ],
      ],
    );
  }
}

class _EaseBucket {
  final String label;
  final int count;
  final Color color;

  const _EaseBucket({
    required this.label,
    required this.count,
    required this.color,
  });
}

class _EaseBucketRow extends StatelessWidget {
  final _EaseBucket bucket;
  final double scale;

  const _EaseBucketRow({required this.bucket, required this.scale});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 64,
          child: Text(
            bucket.label,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: (bucket.count * scale) / 100.0,
              minHeight: 18,
              backgroundColor: bucket.color.withValues(alpha: 0.15),
              color: bucket.color,
            ),
          ),
        ),
        const SizedBox(width: 12),
        SizedBox(
          width: 40,
          child: Text(
            '${bucket.count}',
            textAlign: TextAlign.end,
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
        ),
      ],
    );
  }
}

// ─── Streak ──────────────────────────────────────────────────────────────

class _StreakTab extends StatelessWidget {
  final Database? db;
  final bool allowEmptyWhenNoDb;

  const _StreakTab({this.db, this.allowEmptyWhenNoDb = false});

  @override
  Widget build(BuildContext context) {
    return _StatsLoader<DailyStreakResult>(
      db: db,
      allowEmptyWhenNoDb: allowEmptyWhenNoDb,
      load: (repo) => repo.getDailyStreak(),
      isEmpty: (data) => false,
      empty: _buildEmpty(
        Icons.local_fire_department,
        QFlowL10n.of(context).statsEmptyMessage,
      ),
      builder: (context, data) {
        final ColorScheme scheme = Theme.of(context).colorScheme;
        final QFlowL10n l10n = QFlowL10n.of(context);
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _StreakMetricCard(
              icon: Icons.local_fire_department,
              iconColor: scheme.onTertiaryContainer,
              iconBackground: scheme.tertiaryContainer,
              title: l10n.statsCurrentStreak,
              value: data.currentStreak,
            ),
            const SizedBox(height: 16),
            _StreakMetricCard(
              icon: Icons.emoji_events,
              iconColor: scheme.onSecondaryContainer,
              iconBackground: scheme.secondaryContainer,
              title: l10n.statsLongestStreak,
              value: data.longestStreak,
            ),
          ],
        );
      },
    );
  }
}

class _StreakMetricCard extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final Color iconBackground;
  final String title;
  final int value;

  const _StreakMetricCard({
    required this.icon,
    required this.iconColor,
    required this.iconBackground,
    required this.title,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final QFlowL10n l10n = QFlowL10n.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            CircleAvatar(
              radius: 28,
              backgroundColor: iconBackground,
              child: Icon(icon, color: iconColor, size: 32),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    l10n.settingsDays(value),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.headlineSmall
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
