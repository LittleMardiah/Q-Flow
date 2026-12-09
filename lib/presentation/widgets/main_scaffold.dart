import 'dart:async';

import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';

import '../../data/audio/surah_download_manager.dart';
import '../../data/repositories/quran_memorization_store.dart';
import '../../data/repositories/settings_repository_impl.dart';
import '../../data/repositories/study_repository_impl.dart';
import '../../domain/entities/settings_model.dart';
import '../../domain/entities/tajwid_law_config.dart';
import '../l10n/qflow_l10n.dart';
import '../pages/home_screen.dart';
import '../pages/quran_mushaf_page.dart';
import '../pages/review_hub_screen.dart';
import '../pages/settings_screen.dart';
import '../pages/stats_screen.dart';
import '../pages/study/study_screen.dart';

/// Kerangka utama Model 6 (Bespoke Editorial).
///
/// Chrome terdiri dari:
/// * header ringkas — `ع+` (Mode Nyaman Mata) lalu pintasan Statistik & Setelan;
/// * **Floating Glass Navigation Capsule** 5 tab: Home, Quran, Latihan,
///   Kosakata, Review.
///
/// Statistik dan Setelan tetap menjadi destinasi penuh (dengan `TickerMode`
/// yang sama) tetapi dibuka dari header, bukan dari kapsul, sehingga kapsul
/// bawah selalu lima tab sesuai prototipe.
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

  static const int homeIndex = 0;
  static const int quranIndex = 1;
  static const int studyIndex = 2;
  static const int reviewIndex = 3;
  static const int statsIndex = 4;
  static const int settingsIndex = 5;

  List<String> _localizedTitles(QFlowL10n l10n) => <String>[
    l10n.titleHome,
    l10n.titleQuran,
    l10n.titlePractice,
    l10n.titleReview,
    l10n.titleStats,
    l10n.titleSettings,
  ];

  /// Tab yang langsung dibangun agar ringkasan Home, Statistik, dan Setelan
  /// tersedia sejak awal. Tab baca/latihan dibangun saat pertama dibuka supaya
  /// startup tidak memuat korpus & deck yang belum dibutuhkan.
  static const Set<int> _eagerTabs = <int>{
    homeIndex,
    statsIndex,
    settingsIndex,
  };

  late final AnimationController _tabController;
  final Set<int> _visitedTabs = <int>{homeIndex};
  final Map<int, Widget> _tabCache = <int, Widget>{};

  /// Satu PrimaryScrollController per tab. Semua tab tetap hidup di tree
  /// (Offstage), jadi berbagi controller milik route membuat banyak
  /// ScrollPosition menempel ke satu controller dan ScrollAction keyboard di
  /// Web melempar assertion. Controller per tab menjaga pewarisan `primary`
  /// untuk ListView vertikal tetapi tidak pernah mencampur posisi antar-tab.
  final List<ScrollController> _tabScrollControllers =
      List<ScrollController>.generate(6, (_) => ScrollController());
  final ValueNotifier<SettingsModel> _settingsListenable =
      ValueNotifier<SettingsModel>(const SettingsModel());
  final ValueNotifier<int> _studyRevision = ValueNotifier<int>(0);
  final ValueNotifier<int> _restoreRevision = ValueNotifier<int>(0);
  final ValueNotifier<StudyRouteRequest?> _studyFlowRequest =
      ValueNotifier<StudyRouteRequest?>(null);
  final ValueNotifier<MushafTarget?> _mushafTarget =
      ValueNotifier<MushafTarget?>(null);

  /// Satu indeks unduhan audio dibagi ke tab Quran & Setelan agar hapus/unduh
  /// langsung tercermin tanpa memindai disk berulang kali.
  final SurahDownloadManager _downloads = SurahDownloadManager();
  int _currentTabIndex = homeIndex;
  int? _previousTabIndex;
  int _slideDirection = 1;
  bool _zen = false;
  bool _settingsEdited = false;

  @override
  void initState() {
    super.initState();
    _tabController =
        AnimationController(vsync: this, duration: _tabTransitionDuration)
          ..addStatusListener((AnimationStatus status) {
            if (status == AnimationStatus.completed && mounted) {
              setState(() => _previousTabIndex = null);
            }
          });
    unawaited(_loadInitialSettings());
    unawaited(_downloads.loadIndex());
  }

  Future<void> _loadInitialSettings() async {
    final Database? db = widget.db;
    if (db == null || !db.isOpen) {
      return;
    }
    try {
      final SettingsModel loaded = await SettingsRepositoryImpl(db)
          .getSettings(SettingsRepositoryImpl.defaultUserId);
      if (!mounted || _settingsEdited) {
        return;
      }
      _settingsListenable.value = loaded;
      widget.onSettingsChanged?.call(loaded);
    } catch (_) {
      // Tetap memakai default bila preferensi belum terbaca.
    }
  }

  @override
  void dispose() {
    _settingsListenable.dispose();
    _studyRevision.dispose();
    _restoreRevision.dispose();
    _studyFlowRequest.dispose();
    _mushafTarget.dispose();
    _downloads.dispose();
    _tabController.dispose();
    for (final ScrollController controller in _tabScrollControllers) {
      controller.dispose();
    }
    super.dispose();
  }

  /// Ukuran kotak ketuk setiap aksi header (Material minimum 48 dp).
  static const double _headerActionSize = 48;

  /// Jarak aman tombol aksi terakhir dari tepi viewport.
  static const double _headerEndGap = 8;

  /// Lebar minimum yang disisakan untuk judul sebelum kontrol ukuran huruf
  /// Arab dipadatkan menjadi satu menu.
  static const double _minTitleWidth = 140;

  /// Lebar total empat aksi header + jarak tepi (ع-, ع+, Statistik, Setelan).
  static const double _expandedActionsWidth =
      _headerEndGap + 4 * _headerActionSize;

  /// Jumlah hukum Tajwid aktif (0..10) untuk metrik Home Model 6.
  static int _activeLawCount(SettingsModel settings) {
    int count = 0;
    for (final TajwidLawConfig law in TajwidLawConfig.all) {
      if (settings.tajwidLawToggles[law.key] ?? true) {
        count++;
      }
    }
    return count;
  }

  void _handleSettingsChanged(SettingsModel settings) {
    _settingsEdited = true;
    _settingsListenable.value = settings;
    widget.onSettingsChanged?.call(settings);
  }

  /// `Lanjutkan Baca Mushaf`: buka tab Quran lalu lompat ke posisi terakhir
  /// yang tersimpan di `quran_last_positions`.
  Future<void> _openMushaf() async {
    _selectTab(quranIndex);
    final Database? db = widget.db;
    if (db == null) {
      return;
    }
    try {
      final QuranLastPosition? last = await QuranMemorizationStore(db)
          .lastPosition();
      if (last == null || !mounted) {
        return;
      }
      final List<String> parts = last.verseId.split(':');
      final int? surah = parts.isEmpty ? null : int.tryParse(parts.first);
      final int? ayah = parts.length < 2 ? null : int.tryParse(parts[1]);
      if (surah == null) {
        return;
      }
      _mushafTarget.value = MushafTarget(surah: surah, ayah: ayah ?? 1);
    } catch (_) {
      // Posisi terakhir bersifat kenyamanan; tab Quran tetap dapat dibaca
      // dari awal surah bila tabel belum tersedia.
    }
  }

  /// Tombol cepat `ع-` / `ع+` — mengubah ukuran teks Arab satu langkah
  /// (±2 px dalam rentang 24–42 px) lalu menyimpannya persisten.
  Future<void> _adjustArabicFontSize(double delta) async {
    final SettingsModel current = _settingsListenable.value;
    final double next = (current.arabicFontSize + delta).clamp(
      SettingsModel.defaultArabicFontSizeMin,
      SettingsModel.defaultArabicFontSizeMax,
    );
    if (next == current.arabicFontSize) {
      return;
    }
    final SettingsModel updated = current.copyWith(arabicFontSize: next);
    _handleSettingsChanged(updated);
    if (widget.db != null && widget.db!.isOpen) {
      try {
        await SettingsRepositoryImpl(widget.db!).updateSetting(
          SettingsRepositoryImpl.defaultUserId,
          'arabicFontSize',
          next,
        );
      } catch (_) {
        // Tetap simpan di memori sesi bila DB lokal tidak tersedia.
      }
    }
  }

  void _selectTab(int index) {
    if (index == _currentTabIndex) {
      return;
    }
    setState(() {
      _slideDirection = index > _currentTabIndex ? 1 : -1;
      _previousTabIndex = _currentTabIndex;
      _currentTabIndex = index;
      _visitedTabs.add(index);
      if (index != quranIndex) {
        _zen = false;
      }
    });
    _tabController.forward(from: 0);
  }

  Widget _buildHome() {
    return HomeScreen(
      db: widget.db,
      refreshListenable: _studyRevision,
      settingsListenable: _settingsListenable,
      tajwidLawCount: _activeLawCount(_settingsListenable.value),
      onOpenMushaf: _openMushaf,
      onOpenVocabulary: () {
        _studyFlowRequest.value = const StudyRouteRequest(StudyFlow.vocabulary);
        _selectTab(studyIndex);
      },
      onOpenReview: () => _selectTab(reviewIndex),
      onOpenStudy: () {
        _studyFlowRequest.value = const StudyRouteRequest.quran();
        _selectTab(studyIndex);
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
        _selectTab(studyIndex);
      },
      onReviewCompleted: () => _studyRevision.value++,
    );
  }

  Widget _buildTab(int index) {
    switch (index) {
      case homeIndex:
        return _buildHome();
      case quranIndex:
        return QuranMushafPage(
          db: widget.db,
          settings: _settingsListenable.value,
          embedded: true,
          settingsListenable: _settingsListenable,
          targetListenable: _mushafTarget,
          downloadManager: _downloads,
          onZenChanged: (bool zen) {
            if (mounted && _zen != zen) {
              setState(() => _zen = zen);
            }
          },
        );
      case studyIndex:
        return StudyScreen(
          db: widget.db,
          settingsListenable: _settingsListenable,
          flowRequest: _studyFlowRequest,
          restoreListenable: _restoreRevision,
          onStudyDataChanged: () => _studyRevision.value++,
        );
      case reviewIndex:
        return ReviewHubScreen(
          db: widget.db,
          refreshListenable: _studyRevision,
        );
      case statsIndex:
        return StatsScreen(db: widget.db, refreshListenable: _studyRevision);
      case settingsIndex:
        return SettingsScreen(
          db: widget.db,
          downloadManager: _downloads,
          settingsListenable: _settingsListenable,
          onSettingsChanged: _handleSettingsChanged,
          onOpenStats: () => _selectTab(statsIndex),
          onDataRestored: () {
            _studyRevision.value++;
            _restoreRevision.value++;
          },
        );
      default:
        return const SizedBox.shrink();
    }
  }

  List<Widget> _buildLayers() {
    return <Widget>[
      for (int index = 0; index < 6; index++)
        PrimaryScrollController(
          controller: _tabScrollControllers[index],
          child: _eagerTabs.contains(index) || _visitedTabs.contains(index)
              // Home dibangun ulang agar metrik Tajwid mengikuti Setelan; tab
              // lain di-cache supaya state sesi/deck/posisi baca tidak hilang.
              ? (index == homeIndex
                    ? _buildHome()
                    : _tabCache.putIfAbsent(index, () => _buildTab(index)))
              : const SizedBox.shrink(),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<SettingsModel>(
      valueListenable: _settingsListenable,
      builder: (BuildContext context, SettingsModel liveSettings, _) {
        return QFlowL10nScope(
          languageCode: liveSettings.languageCode,
          child: Builder(
            builder: (BuildContext scopedContext) {
              final QFlowL10n l10n = QFlowL10n.of(scopedContext);
              // Adaptif: rail ramping di tablet/laptop (>=600 dp), bottom bar
              // di layar sempit. Arah RTL/LTR diwarisi scaffolding Material.
              final bool wide = MediaQuery.sizeOf(scopedContext).width >= 600;
              // `ar` membaca kanan→kiri; seluruh chrome (rail/bottom bar dan
              // konten tab) mengikuti arah ini.
              final TextDirection direction = l10n.isArabic
                  ? TextDirection.rtl
                  : TextDirection.ltr;
              final Widget tabs = _TabTransitionStack(
                controller: _tabController,
                currentIndex: _currentTabIndex,
                previousIndex: _previousTabIndex,
                direction: _slideDirection,
                children: _buildLayers(),
              );
              final List<(IconData, IconData, String, String)> navItems =
                  _navItems(l10n);
              // Statistik/Setelan dibuka dari header, bukan destinasi navigasi;
              // BottomNavigationBar mewajibkan indeks 0..3, jadi jatuhkan ke tab
              // pertama saat layar header sedang tampil.
              final int navSelectedIndex = _currentTabIndex < navItems.length
                  ? _currentTabIndex
                  : 0;
              if (!_zen && wide) {
                return Directionality(
                  textDirection: direction,
                  child: Scaffold(
                    appBar: _buildAppBar(l10n),
                    body: Row(
                      children: <Widget>[
                        KeyedSubtree(
                          key: const ValueKey<String>('main-nav-capsule'),
                          child: NavigationRail(
                            key: const ValueKey<String>('main-nav-rail'),
                            // Statistik/Setelan dibuka dari header, bukan
                            // destinasi rail; jangan kirim indeks di luar 0..3.
                            selectedIndex: _currentTabIndex < navItems.length
                                ? _currentTabIndex
                                : null,
                            labelType: NavigationRailLabelType.all,
                            onDestinationSelected: _selectTab,
                            destinations: <NavigationRailDestination>[
                              for (final (IconData, IconData, String, String)
                                  item
                                  in navItems)
                                NavigationRailDestination(
                                  icon: KeyedSubtree(
                                    key: ValueKey<String>(
                                      'main-nav-${item.$4}',
                                    ),
                                    child: Icon(item.$1),
                                  ),
                                  selectedIcon: KeyedSubtree(
                                    key: ValueKey<String>(
                                      'main-nav-selected-${item.$4}',
                                    ),
                                    // Kunci dasar tetap tersedia di ikon aktif
                                    // agar tes lintas lebar konsisten dengan
                                    // BottomNavigationBar.
                                    child: KeyedSubtree(
                                      key: ValueKey<String>(
                                        'main-nav-${item.$4}',
                                      ),
                                      child: Icon(item.$2),
                                    ),
                                  ),
                                  label: Text(item.$3),
                                ),
                            ],
                          ),
                        ),
                        const VerticalDivider(width: 1),
                        Expanded(child: tabs),
                      ],
                    ),
                  ),
                );
              }
              return Directionality(
                textDirection: direction,
                child: Scaffold(
                  appBar: _zen ? null : _buildAppBar(l10n),
                  body: tabs,
                  bottomNavigationBar: _zen
                      ? null
                      : KeyedSubtree(
                          key: const ValueKey<String>('main-nav-capsule'),
                          child: BottomNavigationBar(
                            key: const ValueKey<String>('main-nav-bottom'),
                            type: BottomNavigationBarType.fixed,
                            currentIndex: navSelectedIndex,
                            onTap: _selectTab,
                            items: <BottomNavigationBarItem>[
                              for (final (IconData, IconData, String, String)
                                  item
                                  in navItems)
                                BottomNavigationBarItem(
                                  icon: KeyedSubtree(
                                    key: ValueKey<String>(
                                      'main-nav-${item.$4}',
                                    ),
                                    child: Icon(item.$1),
                                  ),
                                  activeIcon: KeyedSubtree(
                                    key: ValueKey<String>(
                                      'main-nav-selected-${item.$4}',
                                    ),
                                    // Ikon aktif tetap membawa kunci dasar agar
                                    // tap berbasis kunci lama tidak gagal saat
                                    // tab tersebut sedang dipilih.
                                    child: KeyedSubtree(
                                      key: ValueKey<String>(
                                        'main-nav-${item.$4}',
                                      ),
                                      child: Icon(item.$2),
                                    ),
                                  ),
                                  label: item.$3,
                                ),
                            ],
                          ),
                        ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  List<(IconData, IconData, String, String)> _navItems(QFlowL10n l10n) {
    return <(IconData, IconData, String, String)>[
      (Icons.home_outlined, Icons.home, l10n.navHome, 'home'),
      (Icons.menu_book_outlined, Icons.menu_book, l10n.navQuran, 'quran'),
      (Icons.school_outlined, Icons.school, l10n.navPractice, 'study'),
      (
        Icons.auto_awesome_outlined,
        Icons.auto_awesome,
        l10n.navReview,
        'review',
      ),
    ];
  }

  PreferredSizeWidget _buildAppBar(QFlowL10n l10n) {
    final List<String> titles = _localizedTitles(l10n);
    final double width = MediaQuery.sizeOf(context).width;
    final double textScale = MediaQuery.textScalerOf(context).scale(1.0);
    // Empat aksi (ع-, ع+, Statistik, Setelan) + jarak tepi memakan
    // [_expandedActionsWidth] dp; judul harus tetap mendapat
    // [_minTitleWidth] dp. Di bawah itu (atau saat teks sistem diperbesar)
    // kontrol ukuran huruf dipadatkan ke satu menu agar judul dan
    // `⚙ Setelan` tidak pernah berhimpit/terpotong.
    final bool compactActions =
        width < _expandedActionsWidth + _minTitleWidth || textScale > 1.3;
    return AppBar(
      // Jarak aman dari tepi kanan viewport: di Chrome tepi kanan dapat
      // tertutup scrollbar dokumen (≈15 dp) yang tidak meneruskan pointer ke
      // kanvas Flutter. Tanpa jarak ini tombol `⚙` bisa berada persis di
      // bawah scrollbar sehingga mati walau kotak ketuknya 48 dp.
      actionsPadding: const EdgeInsetsDirectional.only(end: _headerEndGap),
      title: ClipRect(
        // Judul tidak boleh melukis/menangkap pointer melewati slotnya saat
        // transisi `AnimatedSwitcher` (dua judul hidup bersamaan) di layar
        // sempit.
        child: AnimatedSwitcher(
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
            titles[_currentTabIndex],
            key: ValueKey<String>('$_currentTabIndex-${l10n.languageCode}'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
      actions: <Widget>[
        if (!(_settingsListenable.value.hideArabicFontControls ||
                _settingsListenable.value.calmMushafMode) &&
            compactActions)
          SizedBox.square(
            dimension: _headerActionSize,
            child: PopupMenuButton<String>(
              key: const ValueKey<String>('main-ayn-menu'),
              tooltip: l10n.comfortEyesTooltip,
              padding: EdgeInsets.zero,
              onSelected: (String value) {
                _adjustArabicFontSize(value == 'plus' ? 2 : -2);
              },
              itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
                PopupMenuItem<String>(
                  value: 'plus',
                  child: Text(l10n.comfortEyesTooltip),
                ),
                PopupMenuItem<String>(
                  value: 'minus',
                  child: Text(l10n.shrinkArabicTooltip),
                ),
              ],
              icon: const Text(
                'ع',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
            ),
          )
        else if (!(_settingsListenable.value.hideArabicFontControls ||
            _settingsListenable.value.calmMushafMode)) ...<Widget>[
          _HeaderActionButton(
            key: const ValueKey<String>('main-ayn-minus'),
            tooltip: l10n.shrinkArabicTooltip,
            onPressed:
                _settingsListenable.value.arabicFontSize <=
                    SettingsModel.defaultArabicFontSizeMin
                ? null
                : () => _adjustArabicFontSize(-2),
            icon: const Text(
              'ع-',
              style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
            ),
          ),
          _HeaderActionButton(
            key: const ValueKey<String>('main-ayn-plus'),
            tooltip: l10n.comfortEyesTooltip,
            onPressed:
                _settingsListenable.value.arabicFontSize >=
                    SettingsModel.defaultArabicFontSizeMax
                ? null
                : () => _adjustArabicFontSize(2),
            icon: const Text(
              'ع+',
              style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
            ),
          ),
        ],
        _HeaderActionButton(
          key: const ValueKey<String>('main-stats-shortcut'),
          tooltip: l10n.navStats,
          onPressed: () => _selectTab(statsIndex),
          icon: Icon(
            _currentTabIndex == statsIndex
                ? Icons.insights
                : Icons.insights_outlined,
            size: 20,
            color: _currentTabIndex == statsIndex
                ? Theme.of(context).colorScheme.primary
                : null,
          ),
        ),
        _HeaderActionButton(
          key: const ValueKey<String>('main-settings-shortcut'),
          tooltip: l10n.navSettings,
          onPressed: () => _selectTab(settingsIndex),
          icon: Icon(
            _currentTabIndex == settingsIndex
                ? Icons.settings
                : Icons.settings_outlined,
            size: 20,
            color: _currentTabIndex == settingsIndex
                ? Theme.of(context).colorScheme.primary
                : null,
          ),
        ),
      ],
    );
  }
}

/// Satu aksi header dengan kotak ketuk yang **sama** dengan kotak yang
/// dilukis (48×48 dp).
///
/// `IconButton` Material 3 dengan `visualDensity: compact` hanya melukis
/// 40×40; sisa 8 dp area ketuk dibentuk `_InputPadding` yang transparan dan
/// tidak terlihat saat audit layout. Di Web kotak transparan itu mudah
/// terpotong tepi `AppBar`/jendela sehingga klik pertama jatuh di luar area
/// yang benar-benar merespons. Widget ini mengunci render box ke 48×48,
/// mematikan `_InputPadding` (`shrinkWrap`), dan menaruh ikon 20 dp di
/// tengahnya — area yang dilukis, area yang di-hit-test, dan area yang
/// terlihat jadi identik.
class _HeaderActionButton extends StatelessWidget {
  final String tooltip;
  final VoidCallback? onPressed;
  final Widget icon;

  const _HeaderActionButton({
    super.key,
    required this.tooltip,
    required this.onPressed,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    const Size box = Size.square(_MainScaffoldState._headerActionSize);
    return SizedBox.fromSize(
      size: box,
      child: IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        padding: EdgeInsets.zero,
        visualDensity: VisualDensity.standard,
        style: IconButton.styleFrom(
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          minimumSize: box,
          maximumSize: box,
          padding: EdgeInsets.zero,
        ),
        icon: icon,
      ),
    );
  }
}

/// Kapsul navigasi kaca mengambang 5 tab (Model 6).
/// Fade + slide 200 ms antar tab.
///
/// Semua tab yang sudah dikunjungi tetap berada di tree (state tidak hilang),
/// tetapi hanya tab aktif/keluar yang dilukis. TickerMode mematikan animasi
/// dan audio tab yang tidak terlihat.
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
                // Controller primary sudah terpisah per tab di `_buildLayers`.
                child: children[index],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
