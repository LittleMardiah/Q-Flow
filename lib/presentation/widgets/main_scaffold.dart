import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';

import '../../data/repositories/study_repository_impl.dart';
import '../../domain/entities/settings_model.dart';
import '../pages/home_screen.dart';
import '../pages/settings_screen.dart';
import '../pages/stats_screen.dart';
import '../pages/study/study_screen.dart';

class MainScaffold extends StatefulWidget {
  final Database? db;
  final ValueChanged<SettingsModel>? onSettingsChanged;

  const MainScaffold({super.key, this.db, this.onSettingsChanged});

  @override
  State<MainScaffold> createState() => _MainScaffoldState();
}

class _MainScaffoldState extends State<MainScaffold>
    with SingleTickerProviderStateMixin {
  static const Duration _tabTransitionDuration = Duration(milliseconds: 200);

  static const List<String> _tabTitles = <String>[
    'Home',
    'Study',
    'Statistics',
    'Settings',
  ];

  late final AnimationController _tabController;
  late final List<Widget> _tabs;
  final ValueNotifier<SettingsModel> _settingsListenable =
      ValueNotifier<SettingsModel>(const SettingsModel());
  final ValueNotifier<int> _studyRevision = ValueNotifier<int>(0);
  final ValueNotifier<int> _restoreRevision = ValueNotifier<int>(0);
  final ValueNotifier<StudyRouteRequest?> _studyFlowRequest =
      ValueNotifier<StudyRouteRequest?>(null);
  int _currentTabIndex = 0;
  int? _previousTabIndex;
  int _slideDirection = 1;

  @override
  void initState() {
    super.initState();
    _tabs = <Widget>[
      HomeScreen(
        db: widget.db,
        refreshListenable: _studyRevision,
        onOpenStudy: () {
          _studyFlowRequest.value = const StudyRouteRequest.quran();
          _selectTab(1);
        },
        onOpenSession: (StudySessionEntry session) {
          switch (session.kind) {
            case 'vocabulary':
              _studyFlowRequest.value = StudyRouteRequest.vocabulary(
                session.title,
              );
            case 'tajwid':
              const String prefix = 'tajwid:';
              final String key = session.contentKey.trim();
              _studyFlowRequest.value = StudyRouteRequest.tajwid(
                verseId: key.startsWith(prefix)
                    ? key.substring(prefix.length)
                    : key,
              );
            default:
              _studyFlowRequest.value = StudyRouteRequest.quran(
                verseId: session.contentKey,
              );
          }
          _selectTab(1);
        },
        onReviewCompleted: () => _studyRevision.value++,
      ),
      StudyScreen(
        db: widget.db,
        settingsListenable: _settingsListenable,
        flowRequest: _studyFlowRequest,
        restoreListenable: _restoreRevision,
        onStudyDataChanged: () => _studyRevision.value++,
      ),
      StatsScreen(db: widget.db, refreshListenable: _studyRevision),
      SettingsScreen(
        db: widget.db,
        onSettingsChanged: (SettingsModel settings) {
          _settingsListenable.value = settings;
          widget.onSettingsChanged?.call(settings);
        },
        onDataRestored: () {
          _studyRevision.value++;
          _restoreRevision.value++;
        },
      ),
    ];
    _tabController =
        AnimationController(vsync: this, duration: _tabTransitionDuration)
          ..addStatusListener((AnimationStatus status) {
            if (status == AnimationStatus.completed && mounted) {
              setState(() => _previousTabIndex = null);
            }
          });
  }

  @override
  void dispose() {
    _settingsListenable.dispose();
    _studyRevision.dispose();
    _restoreRevision.dispose();
    _studyFlowRequest.dispose();
    _tabController.dispose();
    super.dispose();
  }

  void _selectTab(int index) {
    if (index == _currentTabIndex) {
      return;
    }
    setState(() {
      _slideDirection = index > _currentTabIndex ? 1 : -1;
      _previousTabIndex = _currentTabIndex;
      _currentTabIndex = index;
    });
    _tabController.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: AnimatedSwitcher(
          duration: const Duration(milliseconds: 180),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          layoutBuilder: (Widget? current, List<Widget> previous) {
            return Stack(
              alignment: Alignment.centerLeft,
              children: <Widget>[...previous, ?current],
            );
          },
          transitionBuilder: (Widget child, Animation<double> animation) {
            return FadeTransition(
              opacity: animation,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 0.12),
                  end: Offset.zero,
                ).animate(animation),
                child: child,
              ),
            );
          },
          child: Text(
            _tabTitles[_currentTabIndex],
            key: ValueKey<int>(_currentTabIndex),
          ),
        ),
      ),
      body: _TabTransitionStack(
        controller: _tabController,
        currentIndex: _currentTabIndex,
        previousIndex: _previousTabIndex,
        direction: _slideDirection,
        children: _tabs,
      ),
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(
              color:
                  Theme.of(context).dividerTheme.color ??
                  Theme.of(context).colorScheme.outlineVariant,
            ),
          ),
        ),
        child: SafeArea(
          top: false,
          child: BottomNavigationBar(
            currentIndex: _currentTabIndex,
            onTap: _selectTab,
            items: const <BottomNavigationBarItem>[
              BottomNavigationBarItem(
                icon: Icon(Icons.home_outlined),
                activeIcon: Icon(Icons.home),
                label: 'Home',
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.school_outlined),
                activeIcon: Icon(Icons.school),
                label: 'Study',
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.bar_chart_outlined),
                activeIcon: Icon(Icons.bar_chart),
                label: 'Stats',
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.settings_outlined),
                activeIcon: Icon(Icons.settings),
                label: 'Settings',
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Fade + slide 200 ms antar tab.
///
/// Semua tab tetap berada di tree (state tidak hilang seperti AnimatedSwitcher
/// yang membuang child lama), tetapi hanya tab aktif/keluar yang dilukis.
/// TickerMode mematikan animasi tab yang tidak terlihat agar ringan di T3.
class _TabTransitionStack extends StatelessWidget {
  final AnimationController controller;
  final int currentIndex;
  final int? previousIndex;
  final int direction;
  final List<Widget> children;

  const _TabTransitionStack({
    required this.controller,
    required this.currentIndex,
    required this.previousIndex,
    required this.direction,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (BuildContext context, Widget? child) {
        final bool animating = previousIndex != null;
        final double value = animating ? controller.value : 1.0;
        final double incoming = Curves.easeOutCubic.transform(value);
        final double outgoing = Curves.easeInCubic.transform(value);

        return Stack(
          fit: StackFit.expand,
          children: <Widget>[
            for (int index = 0; index < children.length; index++)
              _buildLayer(
                index: index,
                opacity: index == currentIndex ? incoming : 1.0 - outgoing,
                offset: index == currentIndex
                    ? (1.0 - incoming) * 10.0 * direction
                    : -6.0 * outgoing * direction,
                visible: index == currentIndex || index == previousIndex,
              ),
          ],
        );
      },
    );
  }

  Widget _buildLayer({
    required int index,
    required double opacity,
    required double offset,
    required bool visible,
  }) {
    final bool isActive = index == currentIndex;
    return Offstage(
      offstage: !visible,
      child: TickerMode(
        enabled: isActive,
        child: ExcludeSemantics(
          excluding: !isActive,
          child: IgnorePointer(
            ignoring: !isActive,
            child: Opacity(
              opacity: opacity.clamp(0.0, 1.0),
              child: Transform.translate(
                offset: Offset(offset, 0),
                child: children[index],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
