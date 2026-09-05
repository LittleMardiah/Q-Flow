import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';

import '../../domain/entities/settings_model.dart';
import '../pages/home_screen.dart';
import '../pages/settings_screen.dart';
import '../pages/stats_screen.dart';

class MainScaffold extends StatefulWidget {
  final Database? db;
  final ValueChanged<SettingsModel>? onSettingsChanged;

  const MainScaffold({super.key, this.db, this.onSettingsChanged});

  @override
  State<MainScaffold> createState() => _MainScaffoldState();
}

class _MainScaffoldState extends State<MainScaffold> {
  int _currentTabIndex = 0;

  static const List<String> _tabTitles = <String>[
    'Home',
    'Study',
    'Stats',
    'Settings',
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_tabTitles[_currentTabIndex]),
      ),
      body: IndexedStack(
        index: _currentTabIndex,
        children: <Widget>[
          HomeScreen(db: widget.db),
          _StudyPlaceholderScreen(),
          StatsScreen(db: widget.db),
          SettingsScreen(
            db: widget.db,
            onSettingsChanged: widget.onSettingsChanged,
          ),
        ],
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentTabIndex,
        onTap: (int index) {
          setState(() => _currentTabIndex = index);
        },
        type: BottomNavigationBarType.fixed,
        items: const <BottomNavigationBarItem>[
          BottomNavigationBarItem(icon: Icon(Icons.home), label: 'Home'),
          BottomNavigationBarItem(icon: Icon(Icons.school), label: 'Study'),
          BottomNavigationBarItem(icon: Icon(Icons.bar_chart), label: 'Stats'),
          BottomNavigationBarItem(
            icon: Icon(Icons.settings),
            label: 'Settings',
          ),
        ],
      ),
    );
  }
}

class _StudyPlaceholderScreen extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            const Icon(Icons.school, size: 64, color: Colors.blueGrey),
            const SizedBox(height: 16),
            const Text(
              'Study',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'Select a deck from the Home tab to start a review session.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
