import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';

import '../../data/repositories/statistics_repository_impl.dart';

class StatsScreen extends StatefulWidget {
  final Database? db;

  const StatsScreen({super.key, this.db});

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  static const _tabs = ['Overview', 'Retention', 'Ease Factor', 'Streak'];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: _tabs.length, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Statistics'),
        bottom: TabBar(
          controller: _tabController,
          tabs: _tabs.map((t) => Tab(text: t)).toList(),
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _OverviewTab(db: widget.db),
          _RetentionTab(db: widget.db),
          _EaseFactorTab(db: widget.db),
          _StreakTab(db: widget.db),
        ],
      ),
    );
  }
}

const String _errorMessage = 'Failed to load statistics. Please try again.';
const String _emptyMessage =
    'No review data yet. Start studying to see your progress.';

typedef _AsyncBuilder<T> = Widget Function(BuildContext context, T data);
typedef _AsyncLoader<T> = Future<T> Function(StatisticsRepositoryImpl repo);

class _StatsLoader<T> extends StatefulWidget {
  final Database? db;
  final _AsyncLoader<T> load;
  final bool Function(T data) isEmpty;
  final Widget empty;
  final _AsyncBuilder<T> builder;

  const _StatsLoader({
    required this.db,
    required this.load,
    required this.isEmpty,
    required this.empty,
    required this.builder,
  });

  @override
  State<_StatsLoader<T>> createState() => _StatsLoaderState<T>();
}

class _StatsLoaderState<T> extends State<_StatsLoader<T>> {
  late Future<T> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<T> _load() async {
    final Database? db = widget.db;
    if (db == null) {
      throw StateError('Database not available');
    }
    return widget.load(StatisticsRepositoryImpl(db));
  }

  void _retry() {
    setState(() {
      _future = _load();
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<T>(
      future: _future,
      builder: (BuildContext context, AsyncSnapshot<T> snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError) {
          return _buildError(onRetry: _retry);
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

Widget _buildError({required VoidCallback onRetry}) {
  return Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.error_outline, size: 48, color: Colors.blueGrey),
          const SizedBox(height: 12),
          const Text(
            _errorMessage,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: const Text('Try again'),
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
          Text(
            message,
            textAlign: TextAlign.center,
          ),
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

  const _OverviewTab({this.db});

  @override
  Widget build(BuildContext context) {
    return _StatsLoader<_OverviewData>(
      db: db,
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
      empty: _buildEmpty(Icons.insights, _emptyMessage),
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

  Color _retentionColor(double percent) {
    if (percent > 70) return const Color(0xFF2E7D32);
    if (percent >= 50) return const Color(0xFFF9A825);
    return const Color(0xFFE53935);
  }

  @override
  Widget build(BuildContext context) {
    final Color color = _retentionColor(data.retentionPercent);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Retention Rate (30 days)',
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
              '${data.successfulReviews}/${data.totalReviews} reviews passed',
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
    final List<_ForecastBar> bars = [
      _ForecastBar(
        label: 'Today',
        value: forecast.dueToday,
        color: scheme.primary,
      ),
      _ForecastBar(
        label: '7 days',
        value: forecast.dueIn7Days,
        color: scheme.tertiary,
      ),
      _ForecastBar(
        label: '14 days',
        value: forecast.dueIn14Days,
        color: scheme.secondary,
      ),
      _ForecastBar(
        label: '30 days',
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
              'Due Cards Forecast',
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
                  barGroups: List<BarChartGroupData>.generate(bars.length, (int i) {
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
                      getTooltipItem: (BarChartGroupData group, int groupIndex,
                          BarChartRodData rod, int rodIndex) {
                        return BarTooltipItem(
                          '${rod.toY.toInt()} cards',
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
    final int maxBar = bars
        .map((_ForecastBar b) => b.value)
        .reduce(math.max);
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
    final String unit = streak.currentStreak == 1 ? 'day' : 'days';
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
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${streak.currentStreak}',
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
                Text(
                  'day streak',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
            ),
            const Spacer(),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  'Best: ${streak.longestStreak} $unit',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  'Longest streak all-time',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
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

  const _RetentionTab({this.db});

  @override
  Widget build(BuildContext context) {
    return _StatsLoader<List<DailyRetentionPoint>>(
      db: db,
      load: (repo) => repo.getRetentionTrend(lookbackDays: 30),
      isEmpty: (points) => points.isEmpty,
      empty: _buildEmpty(Icons.show_chart, _emptyMessage),
      builder: (context, points) {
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
                      'Daily Retention (last 30 days)',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Percentage of reviews with score >= 3 per day.',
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
                final String label =
                    date.length >= 10 ? date.substring(5) : date;
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    label,
                    style: const TextStyle(fontSize: 10),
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

  const _EaseFactorTab({this.db});

  @override
  Widget build(BuildContext context) {
    return _StatsLoader<EaseFactorBreakdown>(
      db: db,
      load: (repo) => repo.getEaseFactorBreakdown(),
      isEmpty: (data) =>
          data.easy == 0 && data.normal == 0 && data.hard == 0,
      empty: _buildEmpty(Icons.bar_chart, _emptyMessage),
      builder: (context, data) {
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
                      'Ease Factor Distribution',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Review scores bucketed into easy / normal / hard.',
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
    final List<_EaseBucket> buckets = [
      _EaseBucket(label: 'Easy', count: breakdown.easy, color: const Color(0xFF2E7D32)),
      _EaseBucket(label: 'Normal', count: breakdown.normal, color: const Color(0xFFF9A825)),
      _EaseBucket(label: 'Hard', count: breakdown.hard, color: const Color(0xFFE53935)),
    ];
    final int maxCount =
        buckets.map((_EaseBucket b) => b.count).reduce(math.max);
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
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),
        ),
      ],
    );
  }
}

// ─── Streak ──────────────────────────────────────────────────────────────

class _StreakTab extends StatelessWidget {
  final Database? db;

  const _StreakTab({this.db});

  @override
  Widget build(BuildContext context) {
    return _StatsLoader<DailyStreakResult>(
      db: db,
      load: (repo) => repo.getDailyStreak(),
      isEmpty: (data) => false,
      empty: _buildEmpty(Icons.local_fire_department, _emptyMessage),
      builder: (context, data) {
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _StreakMetricCard(
              icon: Icons.local_fire_department,
              iconColor: const Color(0xFFE65100),
              iconBackground: const Color(0xFFFFF3E0),
              title: 'Current Streak',
              value: data.currentStreak,
            ),
            const SizedBox(height: 16),
            _StreakMetricCard(
              icon: Icons.emoji_events,
              iconColor: const Color(0xFF6D4C41),
              iconBackground: const Color(0xFFEFEBE9),
              title: 'Longest Streak',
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
    final String unit = value == 1 ? 'day' : 'days';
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
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 4),
                Text(
                  '$value $unit',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}