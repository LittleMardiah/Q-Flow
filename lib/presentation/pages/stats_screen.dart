import 'package:flutter/material.dart';

class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key});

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
        children: const [
          _OverviewTab(),
          _RetentionTab(),
          _EaseFactorTab(),
          _StreakTab(),
        ],
      ),
    );
  }
}

class _OverviewTab extends StatelessWidget {
  const _OverviewTab();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.dashboard, size: 64, color: Colors.blueGrey),
          SizedBox(height: 16),
          Text(
            'Statistics dashboard coming in Phase 4 Day 3-4.',
            style: TextStyle(fontSize: 16),
          ),
        ],
      ),
    );
  }
}

class _RetentionTab extends StatelessWidget {
  const _RetentionTab();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Text(
        'Retention rate trend (last 30 days) — coming Day 3-4.',
        style: TextStyle(fontSize: 14),
      ),
    );
  }
}

class _EaseFactorTab extends StatelessWidget {
  const _EaseFactorTab();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Text(
        'Ease factor distribution histogram — coming Day 3-4.',
        style: TextStyle(fontSize: 14),
      ),
    );
  }
}

class _StreakTab extends StatelessWidget {
  const _StreakTab();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Text(
        'Daily streak tracker — coming Day 3-4.',
        style: TextStyle(fontSize: 14),
      ),
    );
  }
}
