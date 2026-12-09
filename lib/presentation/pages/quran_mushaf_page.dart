import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:sqflite/sqflite.dart';

import '../../data/audio/qari_audio_service.dart';
import '../../data/audio/qari_profiles.dart';
import '../../data/audio/surah_download_manager.dart';
import '../../data/corpus/tajwid_catalog.dart';
import '../../data/repositories/quran_corpus_repository.dart';
import '../../data/repositories/quran_memorization_store.dart';
import '../../domain/entities/qflow_content.dart';
import '../../domain/entities/settings_model.dart';
import '../../domain/entities/tajwid_law_config.dart';
import '../l10n/qflow_l10n.dart';
import '../theme/qflow_theme.dart';
import '../widgets/quran_study_widgets.dart';

/// Permintaan lompat ke surah/ayat tertentu (mis. `Lanjutkan Baca Mushaf`).
class MushafTarget {
  final int surah;
  final int ayah;

  const MushafTarget({required this.surah, required this.ayah});
}

/// Tujuan lanjutan murottal setelah satu ayat selesai diputar.
@immutable
class MushafAdvanceTarget {
  final int surah;
  final int ayah;

  const MushafAdvanceTarget(this.surah, this.ayah);

  @override
  String toString() => 'MushafAdvanceTarget($surah:$ayah)';

  @override
  bool operator ==(Object other) =>
      other is MushafAdvanceTarget &&
      other.surah == surah &&
      other.ayah == ayah;

  @override
  int get hashCode => Object.hash(surah, ayah);
}

/// Ayat yang dilanjutkan setelah [ayah] pada [surah] selesai diputar:
/// ayat berikutnya di surah yang sama, atau ayat 1 surah berikutnya pada akhir
/// surah. Mengembalikan `null` di akhir surah 114 agar pemutaran berhenti rapi
/// (tidak pernah memuat surah 115 dan tidak memutar lingkaran tanpa batas).
MushafAdvanceTarget? nextMushafTarget({
  required int surah,
  required int ayah,
  required int lastAyah,
}) {
  if (ayah < lastAyah) {
    return MushafAdvanceTarget(surah, ayah + 1);
  }
  if (surah >= 114) {
    return null;
  }
  return MushafAdvanceTarget(surah + 1, 1);
}

/// Perkiraan offset gulir untuk ayat ke-[index] saat item belum dibangun
/// `ListView.builder` (mis. lompat jauh ke ayat 60). Perkiraan ini hanya titik
/// awal; posisi tepat dirapikan setelah item ter-layout.
double estimatedVerseScrollOffset({
  required int index,
  required int itemCount,
  required double maxScrollExtent,
}) {
  if (itemCount <= 1 || maxScrollExtent <= 0) {
    return 0;
  }
  final double ratio = (index / (itemCount - 1)).clamp(0.0, 1.0);
  return maxScrollExtent * ratio;
}

/// Durasi perpindahan halus ke ayat aktif saat `smoothCenterScroll` aktif.
const Duration mushafSmoothCenterScrollDuration = Duration(milliseconds: 380);

/// Kurva perpindahan halus ke ayat aktif (tidak patah/plek).
const Curve mushafSmoothCenterScrollCurve = Curves.easeInOutCubic;

/// Dua tata letak baca Model 6.
enum QuranMushafMode {
  /// Lembaran: seluruh ayat satu surah mengalir menyatu seperti halaman mushaf.
  flow,

  /// Fokus Ayat: satu ayat besar di tengah layar dengan navigasi jempol.
  focus,
}

/// Model 6 — Baca Quran (Mushaf Bertajwid Full Surah).
///
/// Mendukung seluruh surah 1..114 dengan dua tata letak baca, kontrol ringkas
/// (pemilih surah, toggle Tajwid X/10, Terjemah, Zen, rail nomor ayat), rule
/// spotlight interaktif, kapsul audio Qari, dan penyimpanan otomatis posisi
/// terakhir dibaca pada tabel `quran_last_positions`.
///
/// Audio dimiliki oleh [QariAudioService] yang diinjeksi; service dihentikan
/// saat halaman dibuang sehingga kapsul tidak pernah tertinggal (semantik
/// `TickerMode` pada pemakaian tab).
class QuranMushafPage extends StatefulWidget {
  final Database? db;
  final SettingsModel settings;

  /// Tata letak awal. Tetap dapat diganti pengguna lewat segmented switch.
  final QuranMushafMode initialMode;

  /// Surah awal 1..114.
  final int initialSurah;

  /// Ayat awal; dipakai untuk melanjutkan posisi terakhir dibaca.
  final int initialAyah;

  /// Service audio yang dapat diinjeksi test.
  final QariAudioService? audioService;

  /// Store posisi terakhir yang dapat diinjeksi test.
  final QuranMemorizationStore? memorization;

  /// Korpus yang sudah diinisialisasi; dapat diinjeksi test agar seeding
  /// 114 surah tidak berjalan di dalam pump widget.
  final QuranCorpusRepository? corpus;

  /// Saat true, halaman menjadi tab (bukan rute): header internal dan tombol
  /// kembali disembunyikan karena chrome disediakan `MainScaffold`.
  final bool embedded;

  /// Sumber setelan hidup: perubahan Qari / ukuran huruf / 10 hukum Tajwid di
  /// Setelan langsung dipakai tanpa membangun ulang halaman.
  final ValueListenable<SettingsModel>? settingsListenable;

  /// Permintaan lompat dari Home (`Lanjutkan Baca Mushaf`).
  final ValueNotifier<MushafTarget?>? targetListenable;

  /// Dipanggil saat Mode Zen berubah agar scaffold dapat menyembunyikan
  /// header & dock navigasi.
  final ValueChanged<bool>? onZenChanged;

  /// Manajer unduhan audio surah Qari (dibagi dengan layar Setelan).
  final SurahDownloadManager? downloadManager;

  const QuranMushafPage({
    super.key,
    required this.db,
    required this.settings,
    this.initialMode = QuranMushafMode.flow,
    this.initialSurah = 1,
    this.initialAyah = 1,
    this.audioService,
    this.memorization,
    this.corpus,
    this.embedded = false,
    this.settingsListenable,
    this.targetListenable,
    this.onZenChanged,
    this.downloadManager,
  });

  @override
  State<QuranMushafPage> createState() => _QuranMushafPageState();
}

class _QuranMushafPageState extends State<QuranMushafPage> {
  late final QuranCorpusRepository _corpus;
  late final QariAudioService _audio;
  late final QuranMemorizationStore _memorization;
  late final bool _ownsAudio;
  late final SurahDownloadManager _downloads;
  late final bool _ownsDownloads;
  late SettingsModel _settings;
  bool _tickerActive = true;

  List<QuranSurahOption> _surahs = const <QuranSurahOption>[];
  List<QuranVerse> _verses = const <QuranVerse>[];
  List<int> _needsReviewAyahs = const <int>[];
  Set<String> _bookmarkedIds = <String>{};
  int _surahNumber = 1;
  int _ayah = 1;
  QuranMushafMode _mode = QuranMushafMode.flow;
  bool _showTajwid = true;
  bool _showTranslation = false;
  bool _zen = false;

  /// Bahasa Arab sebagai bahasa UI: baris terjemahan tidak ditampilkan agar
  /// teks Uthmani tampil bersih dan tidak bocor terjemahan Indonesia.
  bool get _isArabicUi => _settings.languageCode == 'ar';
  bool get _showTranslationLine => _showTranslation && !_isArabicUi;
  String? _spotlightLaw;
  bool _loading = true;
  String? _error;
  int _loadToken = 0;
  String? _handledCompletedVerseId;
  bool _autoAdvancing = false;

  /// Auto-scroll ayat aktif ke tengah viewport (Center Focus).
  final ScrollController _flowScroll = ScrollController();
  final Map<String, GlobalKey> _verseKeys = <String, GlobalKey>{};
  bool _userScrollHeld = false;
  Timer? _userScrollTimer;

  /// Jeda otomatis antar-ayat (Off/2 dtk/4 dtk) untuk latihan hafalan.
  int _gapSeconds = 0;
  int _gapRemaining = 0;
  Timer? _gapTimer;
  VoidCallback? _pendingAdvance;

  /// Ringkasan sesi baca/murojaah ringan (tanpa tabel baru).
  final Set<String> _sessionVerseIds = <String>{};
  final Set<int> _sessionSurahNumbers = <int>{};

  @override
  void initState() {
    super.initState();
    _corpus =
        widget.corpus ??
        QuranCorpusRepository(db: widget.db, loadFullCorpusFromAsset: true);
    _memorization = widget.memorization ?? QuranMemorizationStore(widget.db);
    _ownsAudio = widget.audioService == null;
    _ownsDownloads = widget.downloadManager == null;
    _downloads = widget.downloadManager ?? SurahDownloadManager();
    _downloads.addListener(_onDownloadsChanged);
    unawaited(_downloads.loadIndex());
    _audio =
        widget.audioService ??
        QariAudioService(
          resolveStreamUrls:
              ({required String qariId, required QuranVerse verse}) =>
                  QariProfiles.streamUrlsFor(
                    qariId: qariId,
                    surahNumber: verse.surahNumber ?? _surahNumber,
                    ayah: verse.ayah,
                  ),
        );
    _settings = widget.settingsListenable?.value ?? widget.settings;
    _mode = widget.initialMode;
    _showTranslation = _settings.showTranslation;
    _showTajwid = _enabledLawCount > 0;
    final MushafTarget? pendingTarget = widget.targetListenable?.value;
    if (pendingTarget != null) {
      _surahNumber = pendingTarget.surah.clamp(1, 114);
      _ayah = pendingTarget.ayah < 1 ? 1 : pendingTarget.ayah;
      widget.targetListenable!.value = null;
    } else {
      _surahNumber = widget.initialSurah.clamp(1, 114);
      _ayah = widget.initialAyah < 1 ? 1 : widget.initialAyah;
    }
    _audio.addListener(_onAudioChanged);
    widget.settingsListenable?.addListener(_onSettingsChanged);
    widget.targetListenable?.addListener(_onTargetRequested);
    HardwareKeyboard.instance.addHandler(_onHardwareKey);
    unawaited(_bootstrap());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Semantik `TickerMode`: tab yang tidak terlihat mematikan ticker subtree.
    // Audio Qari wajib berhenti saat pengguna berpindah tab, bukan hanya saat
    // halaman dibuang.
    final bool active = TickerMode.valuesOf(context).enabled;
    if (_tickerActive && !active) {
      unawaited(_audio.stop());
    }
    _tickerActive = active;
  }

  void _onDownloadsChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  void _onSettingsChanged() {
    final SettingsModel? next = widget.settingsListenable?.value;
    if (next == null || !mounted) {
      return;
    }
    final bool qariChanged = next.qariId != _settings.qariId;
    final bool smoothChanged =
        next.smoothCenterScroll != _settings.smoothCenterScroll;
    final bool translationChanged =
        next.showTranslation != _settings.showTranslation;
    final int previousEnabledCount = _enabledLawCount;
    setState(() {
      _settings = next;
      if (translationChanged) {
        _showTranslation = next.showTranslation;
      }
      final int nextEnabledCount = _enabledLawCount;
      if (previousEnabledCount == 0 && nextEnabledCount > 0) {
        _showTajwid = true;
      }
      if (nextEnabledCount == 0 ||
          (_spotlightLaw != null && !_lawEnabled(_spotlightLaw!))) {
        _spotlightLaw = null;
      }
    });
    if (qariChanged) {
      unawaited(_audio.stop());
    }
    if (smoothChanged && !next.smoothCenterScroll) {
      // Matikan animasi yang sedang berjalan lalu lompat langsung ke ayat
      // aktif, agar toggle tidak menyisakan gulir setengah jalan.
      _followActiveVerse(animate: false);
    }
    if (next.languageCode == 'en') {
      unawaited(_ensureEnglishTranslations());
    }
  }

  void _onTargetRequested() {
    final MushafTarget? target = widget.targetListenable?.value;
    if (target == null || !mounted) {
      return;
    }
    widget.targetListenable?.value = null;
    unawaited(_jumpTo(target.surah, target.ayah));
  }

  Future<void> _jumpTo(int surah, int ayah) async {
    // Lompat manual selalu membatalkan jeda otomatis yang tertunda.
    _cancelGap();
    final int target = surah.clamp(1, 114);
    if (target != _surahNumber) {
      final int token = ++_loadToken;
      setState(() {
        _surahNumber = target;
        _ayah = 1;
        _spotlightLaw = null;
        _loading = true;
        _error = null;
      });
      unawaited(_audio.stop());
      try {
        final List<QuranVerse> verses = await _corpus.versesForSurah(target);
        final List<int> reviewAyahs = await _loadNeedsReviewAyahs(verses);
        final Set<String> bookmarks = await _loadBookmarkedIds(verses);
        if (!mounted || token != _loadToken) {
          return;
        }
        setState(() {
          _verses = verses;
          _needsReviewAyahs = reviewAyahs;
          _bookmarkedIds = bookmarks;
          _loading = false;
        });
        _syncVerseKeys();
      } catch (e) {
        if (!mounted || token != _loadToken) {
          return;
        }
        setState(() {
          _loading = false;
          _error = QFlowL10n.of(context).quranSurahLoadFailed('$e');
        });
        return;
      }
    }
    if (!mounted) {
      return;
    }
    final int maxAyah = _verses.isEmpty ? 1 : _verses.last.ayah;
    final int clamped = ayah.clamp(1, maxAyah);
    setState(() => _ayah = clamped);
    _noteSessionVerse(_verseAt(clamped));
    _followActiveVerse(animate: false, onlyWhenHidden: true);
    unawaited(_rememberPosition(_verseAt(clamped)));
  }

  @override
  void dispose() {
    widget.settingsListenable?.removeListener(_onSettingsChanged);
    widget.targetListenable?.removeListener(_onTargetRequested);
    _audio.removeListener(_onAudioChanged);
    _downloads.removeListener(_onDownloadsChanged);
    if (_ownsDownloads) {
      _downloads.dispose();
    }
    HardwareKeyboard.instance.removeHandler(_onHardwareKey);
    _userScrollTimer?.cancel();
    _gapTimer?.cancel();
    _flowScroll.dispose();
    // Semantik TickerMode: audio wajib berhenti saat halaman/tab ditinggalkan.
    unawaited(_audio.stop());
    if (_ownsAudio) {
      _audio.dispose();
    }
    super.dispose();
  }

  /// Pintasan keyboard aman (Web/desktop): Space = Play/Pause, panah kiri/kanan
  /// = ayat sebelumnya/berikutnya, Ctrl/Cmd + panah = surah sebelumnya/
  /// berikutnya. Dinonaktifkan saat fokus berada di `EditableText`/`TextField`
  /// dan saat tab halaman tidak aktif, sehingga tidak menyerobot pengetikan
  /// atau tab lain.
  bool _onHardwareKey(KeyEvent event) {
    if (event is! KeyDownEvent || !mounted || !_tickerActive) {
      return false;
    }
    if (_isEditingText()) {
      return false;
    }
    final HardwareKeyboard keyboard = HardwareKeyboard.instance;
    final bool jumpSurah = keyboard.isControlPressed || keyboard.isMetaPressed;
    if (event.logicalKey == LogicalKeyboardKey.space) {
      unawaited(_handlePlayPause());
      return true;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowLeft) {
      unawaited(jumpSurah ? _goToAdjacentSurah(-1) : _playAdjacentAyah(-1));
      return true;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowRight) {
      unawaited(jumpSurah ? _goToAdjacentSurah(1) : _playAdjacentAyah(1));
      return true;
    }
    return false;
  }

  bool _isEditingText() {
    final BuildContext? focusContext =
        FocusManager.instance.primaryFocus?.context;
    if (focusContext == null) {
      return false;
    }
    if (focusContext.widget is EditableText) {
      return true;
    }
    bool editing = false;
    focusContext.visitAncestorElements((Element element) {
      if (element.widget is EditableText) {
        editing = true;
        return false;
      }
      return true;
    });
    return editing;
  }

  void _noteSessionVerse(QuranVerse? verse) {
    if (verse == null) {
      return;
    }
    _sessionVerseIds.add(verse.id);
    final int? surah = verse.surahNumber;
    if (surah != null) {
      _sessionSurahNumbers.add(surah);
    }
  }

  void _resetSession() {
    _sessionVerseIds.clear();
    _sessionSurahNumbers.clear();
  }

  void _onAudioChanged() {
    if (!mounted) {
      return;
    }
    final QariAudioState state = _audio.state;
    final QariAudioStatus previousStatus = _lastAudioStatus;
    _lastAudioStatus = state.status;
    if ((state.status == QariAudioStatus.paused ||
            state.status == QariAudioStatus.idle) &&
        previousStatus != state.status) {
      // Pause/Stop membatalkan gulir halus yang sedang berjalan agar daftar
      // tidak terus bergerak di belakang pengguna.
      _cancelCenterScroll();
    }
    if (state.status == QariAudioStatus.idle) {
      _cancelGap();
    }
    if (state.status != QariAudioStatus.completed) {
      // Setiap pemutaran baru (loading/playing/paused/idle) membuka kembali
      // kesempatan auto-advance untuk ayat yang sama.
      _handledCompletedVerseId = null;
    } else if (state.verseId != null &&
        state.verseId != _handledCompletedVerseId) {
      // Satu penyelesaian ayat hanya boleh memicu satu perpindahan, agar
      // notifikasi ulang tidak melompati dua ayat sekaligus.
      _handledCompletedVerseId = state.verseId;
      unawaited(_autoAdvanceAfterCompletion(state.verseId!));
    }
    // Center Focus: setiap perpindahan ayat saat memutar/menjeda mengikuti
    // ayat aktif ke tengah layar (bukan saat `completed`, karena ayat itu
    // sudah selesai dan akan dilanjutkan ke ayat berikutnya).
    final String? audioVerseId = state.verseId;
    if (audioVerseId != null &&
        audioVerseId != _followedVerseId &&
        (state.status == QariAudioStatus.playing ||
            state.status == QariAudioStatus.paused)) {
      _followedVerseId = audioVerseId;
      _followActiveVerse();
    }
    setState(() {});
  }

  /// Id ayat yang terakhir diikuti auto-scroll; mencegah `notifyListeners`
  /// berulang menggulir daftar berkali-kali untuk ayat yang sama.
  String? _followedVerseId;

  /// Nomor permintaan pemusatan ayat. Setiap navigasi baru menaikkannya agar
  /// animasi/post-frame lama tidak kembali merebut posisi gulir (mis. saat
  /// pengguna menekan panah lagi sebelum animasi sebelumnya selesai).
  int _centerRequestId = 0;

  /// Status audio sebelumnya, untuk mendeteksi transisi Pause/Stop.
  QariAudioStatus _lastAudioStatus = QariAudioStatus.idle;

  bool get _smoothCenterScroll => _settings.smoothCenterScroll;

  /// Batalkan permintaan pemusatan yang tertunda dan hentikan animasi gulir
  /// yang sedang berjalan tanpa menggeser posisi saat ini.
  void _cancelCenterScroll() {
    _centerRequestId++;
    if (!_flowScroll.hasClients) {
      return;
    }
    final ScrollPosition position = _flowScroll.position;
    if (position.isScrollingNotifier.value) {
      position.jumpTo(position.pixels);
    }
  }

  bool _onFlowScrollNotification(ScrollNotification notification) {
    if (notification.depth != 0) {
      return false;
    }
    if (notification is ScrollStartNotification &&
        notification.dragDetails != null) {
      // Pengguna sedang menggulir manual: jangan rebutan posisi.
      _centerRequestId++;
      _userScrollTimer?.cancel();
      _userScrollHeld = true;
    } else if (notification is ScrollEndNotification && _userScrollHeld) {
      _userScrollTimer?.cancel();
      _userScrollTimer = Timer(const Duration(milliseconds: 700), () {
        _userScrollHeld = false;
      });
    }
    return false;
  }

  void _syncVerseKeys() {
    for (final QuranVerse verse in _verses) {
      _verseKeys.putIfAbsent(
        verse.id,
        () => GlobalKey(debugLabel: 'mushaf-center-${verse.id}'),
      );
    }
  }

  /// Menggulir ayat aktif (`_ayah`) secara halus ke sekitar tengah viewport.
  ///
  /// - Tidak berjalan saat pengguna sedang menggulir manual.
  /// - Aman saat daftar belum ter-layout (`hasClients` diperiksa di frame
  ///   setelah build; tidak ada controller `primary` yang dipakai bersama).
  /// - Jika ayat belum dibangun `ListView.builder`, lompat ke perkiraan posisi
  ///   lalu rapikan sekali setelah item benar-benar ter-layout.
  /// [onlyWhenHidden] dipakai lompat eksplisit: bila ayat target sudah terlihat
  /// di viewport, jangan menggulir sama sekali; bila tersembunyi, pusatkan.
  void _followActiveVerse({bool animate = true, bool onlyWhenHidden = false}) {
    if (!mounted || _mode != QuranMushafMode.flow) {
      return;
    }
    final int requestId = ++_centerRequestId;
    // Nonaktif = lompat langsung tanpa animasi (hemat resource low-range).
    final bool effectiveAnimate = animate && _smoothCenterScroll;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          requestId != _centerRequestId ||
          _userScrollHeld ||
          !_flowScroll.hasClients) {
        return;
      }
      final QuranVerse? verse = _verseAt(_ayah);
      if (verse == null) {
        return;
      }
      if (onlyWhenHidden && _isVerseVisible(verse.id)) {
        return;
      }
      _centerVerse(
        verse.id,
        animate: effectiveAnimate,
        attempt: 0,
        requestId: requestId,
      );
    });
  }

  bool _isVerseVisible(String verseId) {
    final BuildContext? target = _verseKeys[verseId]?.currentContext;
    final Object? viewportObject = _flowScroll.position.context.storageContext
        .findRenderObject();
    final RenderObject? object = target?.findRenderObject();
    if (object is! RenderBox ||
        !object.attached ||
        viewportObject is! RenderBox ||
        !viewportObject.attached) {
      return false;
    }
    final Rect verseRect = object.localToGlobal(Offset.zero) & object.size;
    final Rect viewportRect =
        viewportObject.localToGlobal(Offset.zero) & viewportObject.size;
    return viewportRect.contains(verseRect.center);
  }

  /// Ayat jauh belum dibangun `ListView.builder`, sehingga `maxScrollExtent`
  /// masih perkiraan. Lompat proporsional lalu ulangi beberapa frame: setiap
  /// lompatan membangun item di sekitar posisi baru dan memperbaiki perkiraan
  /// extent, sampai ayat target punya konteks dan bisa dipusatkan tepat.
  void _centerVerse(
    String verseId, {
    required bool animate,
    required int attempt,
    required int requestId,
  }) {
    if (!mounted ||
        requestId != _centerRequestId ||
        _userScrollHeld ||
        !_flowScroll.hasClients) {
      return;
    }
    final ScrollPosition position = _flowScroll.position;
    final BuildContext? target = _verseKeys[verseId]?.currentContext;
    if (target != null) {
      final double? centered = _centerOffsetOf(target);
      if (centered == null) {
        return;
      }
      final bool offCenter = (centered - position.pixels).abs() >= 1;
      if (animate) {
        if (!offCenter) {
          return;
        }
        unawaited(
          _flowScroll
              .animateTo(
                centered,
                duration: mushafSmoothCenterScrollDuration,
                curve: mushafSmoothCenterScrollCurve,
              )
              .then<void>((_) {
                if (mounted) {
                  _centerVerse(
                    verseId,
                    animate: false,
                    attempt: 0,
                    requestId: requestId,
                  );
                }
              }, onError: (Object _) {}),
        );
        return;
      }
      if (offCenter) {
        _flowScroll.jumpTo(centered);
      }
      // Sliver memperkirakan ulang offset item selama beberapa frame pertama
      // setelah lompatan jauh, jadi validasi diteruskan sampai stabil agar
      // ayat benar-benar berhenti di tengah (bukan 170 px meleset).
      if (attempt < 16) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _centerVerse(
            verseId,
            animate: false,
            attempt: attempt + 1,
            requestId: requestId,
          );
        });
      }
      return;
    }
    if (attempt >= 12) {
      return;
    }
    final int index = _verses.indexWhere(
      (QuranVerse verse) => verse.id == verseId,
    );
    if (index < 0) {
      return;
    }
    final double? fromBuilt = _estimatedOffsetFromBuilt(index);
    final double estimated =
        fromBuilt ??
        estimatedVerseScrollOffset(
          index: index,
          itemCount: _verses.length,
          maxScrollExtent: position.maxScrollExtent,
        );
    final double next = estimated.clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if ((next - position.pixels).abs() < 1) {
      return;
    }
    _flowScroll.jumpTo(next);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _centerVerse(
        verseId,
        animate: animate,
        attempt: attempt + 1,
        requestId: requestId,
      );
    });
  }

  /// Perkiraan offset konten ayat ke-[targetIndex] dari posisi item yang
  /// sudah ter-layout.
  ///
  /// `maxScrollExtent` pada `ListView.builder` masih estimasi dan bisa plateau
  /// (berosilasi) sebelum ayat target terbangun; interpolasi/ekstrapolasi dari
  /// item nyata jauh lebih akurat, lalu `_centerVerse` tetap merapikan tepat.
  double? _estimatedOffsetFromBuilt(int targetIndex) {
    final List<(int, double)> built = <(int, double)>[];
    for (final MapEntry<String, GlobalKey> entry in _verseKeys.entries) {
      final BuildContext? ctx = entry.value.currentContext;
      if (ctx == null) {
        continue;
      }
      final RenderObject? object = ctx.findRenderObject();
      if (object is! RenderBox || !object.attached) {
        continue;
      }
      final int index = _verses.indexWhere(
        (QuranVerse verse) => verse.id == entry.key,
      );
      if (index < 0) {
        continue;
      }
      built.add((
        index,
        RenderAbstractViewport.of(object).getOffsetToReveal(object, 0).offset,
      ));
    }
    if (built.isEmpty) {
      return null;
    }
    built.sort(((int, double) a, (int, double) b) => a.$1.compareTo(b.$1));
    (int, double)? lower;
    (int, double)? upper;
    for (final (int, double) item in built) {
      if (item.$1 <= targetIndex) {
        lower = item;
      }
      if (item.$1 >= targetIndex && upper == null) {
        upper = item;
      }
    }
    if (lower != null && upper != null && upper.$1 > lower.$1) {
      final double ratio = (targetIndex - lower.$1) / (upper.$1 - lower.$1);
      return lower.$2 + (upper.$2 - lower.$2) * ratio;
    }
    final (int, double) anchor = targetIndex < built.first.$1
        ? built.first
        : built.last;
    double averageExtent = 0;
    if (built.length >= 2) {
      final (int, double) first = built.first;
      final (int, double) last = built.last;
      if (last.$1 > first.$1) {
        averageExtent = (last.$2 - first.$2) / (last.$1 - first.$1);
      }
    }
    if (averageExtent <= 0) {
      averageExtent = _flowScroll.position.viewportDimension * 0.6;
    }
    return anchor.$2 + (targetIndex - anchor.$1) * averageExtent;
  }

  /// Offset gulir yang menempatkan [target] tepat di tengah viewport.
  double? _centerOffsetOf(BuildContext target) {
    final RenderObject? object = target.findRenderObject();
    if (object is! RenderBox || !object.attached) {
      return null;
    }
    final ScrollPosition position = _flowScroll.position;
    final RenderAbstractViewport viewport = RenderAbstractViewport.of(object);
    final double offset = viewport.getOffsetToReveal(object, 0.5).offset;
    return offset.clamp(position.minScrollExtent, position.maxScrollExtent);
  }

  /// Padding bawah daftar ayat; dinaikkan saat mini player aktif agar ayat
  /// terakhir tetap nyaman dibaca dan tidak menempel ke kontrol pemutar.
  double get _flowBottomPadding =>
      _audio.state.status == QariAudioStatus.idle ? 28 : 104;

  /// Melanjutkan murottal setelah ayat saat ini selesai diputar (termasuk
  /// setelah pengulangan murojaah): ayat berikutnya di surah yang sama, atau
  /// ayat 1 surah berikutnya saat akhir surah. Di akhir surah 114 pemutaran
  /// berhenti dengan status `completed` dan pesan selesai — tidak ada muat
  /// surah 115 maupun loop tak terbatas.
  Future<void> _autoAdvanceAfterCompletion(String verseId) async {
    if (_autoAdvancing || !mounted) {
      return;
    }
    final int index = _verses.indexWhere(
      (QuranVerse verse) => verse.id == verseId,
    );
    if (index < 0) {
      return;
    }
    // Jangan menimpa navigasi manual yang terjadi saat audio selesai.
    if (_verseAt(_ayah)?.id != verseId) {
      return;
    }
    final int surah = _verses[index].surahNumber ?? _surahNumber;
    final MushafAdvanceTarget? target = nextMushafTarget(
      surah: surah,
      ayah: _verses[index].ayah,
      lastAyah: _verses.last.ayah,
    );
    _autoAdvancing = true;
    try {
      if (target == null) {
        _showSnack(QFlowL10n.of(context).mushafLastSurahCompleted);
        return;
      }
      Future<void> advance() async {
        if (!mounted) {
          return;
        }
        if (target.surah == surah) {
          final QuranVerse? next = _verseAt(target.ayah);
          if (next != null) {
            await _toggleAudio(next);
          }
          return;
        }
        await _playFirstVerseOfSurah(target.surah);
      }

      // Jeda opsional untuk latihan hafalan; tidak berlaku saat Loop 1 Ayat
      // atau saat pengguna sudah berpindah manual (dibatalkan).
      if (_gapSeconds > 0 && !_audio.loopSingleVerse) {
        _startGap(advance);
        return;
      }
      await advance();
    } finally {
      _autoAdvancing = false;
    }
  }

  void _cycleGap() {
    final int next = _gapSeconds == 0 ? 2 : (_gapSeconds == 2 ? 4 : 0);
    if (next == 0) {
      _cancelGap();
    }
    setState(() => _gapSeconds = next);
  }

  /// Menghitung mundur jeda lalu menjalankan [action]. Pembatalan (Pause/Stop/
  /// navigasi manual) membuang timer tanpa memajukan ayat.
  void _startGap(Future<void> Function() action) {
    _cancelGap();
    setState(() {
      _gapRemaining = _gapSeconds;
      _pendingAdvance = () => unawaited(action());
    });
    _gapTimer = Timer.periodic(const Duration(seconds: 1), (Timer timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_gapRemaining <= 1) {
        timer.cancel();
        _gapTimer = null;
        final VoidCallback? pending = _pendingAdvance;
        setState(() {
          _gapRemaining = 0;
          _pendingAdvance = null;
        });
        pending?.call();
      } else {
        setState(() => _gapRemaining -= 1);
      }
    });
  }

  void _cancelGap() {
    _gapTimer?.cancel();
    _gapTimer = null;
    _pendingAdvance = null;
    if (_gapRemaining != 0 && mounted) {
      setState(() => _gapRemaining = 0);
    }
  }

  /// Teks status ringan untuk pemutar: jeda, memuat, prefetch, fallback CDN.
  String? _audioStatusLabel(QFlowL10n l10n) {
    if (_gapRemaining > 0) {
      return l10n.playerGapWaiting(_gapRemaining);
    }
    if (_audio.state.status == QariAudioStatus.loading) {
      return l10n.playerStatusLoading;
    }
    if (_audio.prefetching) {
      return l10n.playerStatusPrefetching;
    }
    if (_audio.prefetchFailed) {
      return l10n.playerStatusSlowNetwork;
    }
    if (_audio.usingFallbackSource) {
      return l10n.playerStatusFallback;
    }
    if (_audio.streaming) {
      return l10n.playerStatusStreaming;
    }
    return null;
  }

  Future<void> _openSessionSummary() async {
    final QFlowL10n l10n = QFlowL10n.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextDirection textDirection = Directionality.of(context);
    final QuranVerse? current = _verseAt(_ayah);
    final int surah = current?.surahNumber ?? _surahNumber;
    final int lastAyah = _verses.isEmpty ? 1 : _verses.last.ayah;
    final MushafAdvanceTarget? target = nextMushafTarget(
      surah: surah,
      ayah: _ayah,
      lastAyah: lastAyah,
    );
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (BuildContext sheetContext) => Directionality(
        textDirection: textDirection,
        child: Padding(
          key: const ValueKey<String>('mushaf-session-summary-sheet'),
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                l10n.sessionSummaryTitle,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                l10n.sessionSummaryVerses(_sessionVerseIds.length),
                key: const ValueKey<String>('mushaf-session-verses'),
                style: const TextStyle(
                  fontSize: 13,
                  fontFeatures: QFlowTheme.tabularFigures,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                l10n.sessionSummarySurahs(_sessionSurahNumbers.length),
                key: const ValueKey<String>('mushaf-session-surahs'),
                style: const TextStyle(
                  fontSize: 13,
                  fontFeatures: QFlowTheme.tabularFigures,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                l10n.sessionSummaryCurrent(current?.reference ?? ''),
                key: const ValueKey<String>('mushaf-session-current'),
                style: TextStyle(
                  fontSize: 12,
                  color: scheme.onSurfaceVariant,
                  fontFeatures: QFlowTheme.tabularFigures,
                ),
              ),
              const SizedBox(height: 14),
              FilledButton.icon(
                key: const ValueKey<String>('mushaf-session-next'),
                onPressed: () {
                  Navigator.of(sheetContext).pop();
                  if (target == null) {
                    _showSnack(l10n.sessionLastTarget);
                  } else if (target.surah == surah) {
                    final QuranVerse? next = _verseAt(target.ayah);
                    if (next != null) {
                      unawaited(_toggleAudio(next));
                    }
                  } else {
                    unawaited(_playFirstVerseOfSurah(target.surah));
                  }
                },
                icon: _directionalMediaIcon(
                  sheetContext,
                  Icons.skip_next,
                  size: 18,
                  textDirection: textDirection,
                ),
                label: Text(l10n.sessionNext),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                key: const ValueKey<String>('mushaf-session-repeat'),
                onPressed: () {
                  Navigator.of(sheetContext).pop();
                  _resetSession();
                  unawaited(_loadSurah(_surahNumber));
                },
                icon: const Icon(Icons.replay, size: 18),
                label: Text(l10n.sessionRepeatSurah),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Memuat surah berikutnya lalu langsung memutar ayat pertamanya, dipakai
  /// transisi otomatis di akhir surah (bukan loop 1 ayat).
  Future<void> _playFirstVerseOfSurah(int surah) async {
    final int target = surah.clamp(1, 114);
    final int token = ++_loadToken;
    setState(() {
      _surahNumber = target;
      _ayah = 1;
      _spotlightLaw = null;
      _loading = true;
      _error = null;
    });
    unawaited(_audio.stop());
    try {
      final List<QuranVerse> verses = await _corpus.versesForSurah(target);
      final List<int> reviewAyahs = await _loadNeedsReviewAyahs(verses);
      final Set<String> bookmarks = await _loadBookmarkedIds(verses);
      if (!mounted || token != _loadToken) {
        return;
      }
      setState(() {
        _verses = verses;
        _needsReviewAyahs = reviewAyahs;
        _bookmarkedIds = bookmarks;
        _ayah = verses.isEmpty ? 1 : verses.first.ayah;
        _loading = false;
      });
      _syncVerseKeys();
      _followActiveVerse(animate: false);
      if (verses.isEmpty) {
        return;
      }
      await _toggleAudio(verses.first);
    } catch (e) {
      if (!mounted || token != _loadToken) {
        return;
      }
      setState(() {
        _loading = false;
        _error = QFlowL10n.of(context).quranSurahLoadFailed('$e');
      });
    }
  }

  int get _enabledLawCount {
    int count = 0;
    for (final TajwidLawConfig law in TajwidLawConfig.all) {
      if (_settings.tajwidLawToggles[law.key] ?? true) {
        count++;
      }
    }
    return count;
  }

  bool _lawEnabled(String key) => _settings.tajwidLawToggles[key] ?? true;

  Future<void> _bootstrap() async {
    final int token = ++_loadToken;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await _corpus.initialize();
      List<QuranSurahOption> options = await _corpus.surahOptions();
      if (options.isEmpty) {
        options = QFlowDefaultSurahs.options;
      }
      final List<QuranVerse> verses = await _corpus.versesForSurah(
        _surahNumber,
      );
      final List<int> reviewAyahs = await _loadNeedsReviewAyahs(verses);
      final Set<String> bookmarks = await _loadBookmarkedIds(verses);
      if (!mounted || token != _loadToken) {
        return;
      }
      final int maxAyah = verses.isEmpty ? 1 : verses.last.ayah;
      setState(() {
        _surahs = options;
        _verses = verses;
        _needsReviewAyahs = reviewAyahs;
        _bookmarkedIds = bookmarks;
        _ayah = _ayah.clamp(1, maxAyah);
        _loading = false;
      });
      _syncVerseKeys();
      _noteSessionVerse(_verseAt(_ayah));
    } catch (e) {
      if (!mounted || token != _loadToken) {
        return;
      }
      setState(() {
        _loading = false;
        _error = QFlowL10n.of(context).mushafCorpusLoadFailed;
      });
    }
  }

  Future<void> _loadSurah(int surahNumber) async {
    _cancelGap();
    final int token = ++_loadToken;
    setState(() {
      _surahNumber = surahNumber;
      _ayah = 1;
      _spotlightLaw = null;
      _loading = true;
      _error = null;
    });
    unawaited(_audio.stop());
    try {
      final List<QuranVerse> verses = await _corpus.versesForSurah(surahNumber);
      final List<int> reviewAyahs = await _loadNeedsReviewAyahs(verses);
      final Set<String> bookmarks = await _loadBookmarkedIds(verses);
      if (!mounted || token != _loadToken) {
        return;
      }
      setState(() {
        _verses = verses;
        _needsReviewAyahs = reviewAyahs;
        _bookmarkedIds = bookmarks;
        _ayah = verses.isEmpty ? 1 : verses.first.ayah;
        _loading = false;
      });
      _syncVerseKeys();
      _noteSessionVerse(verses.isEmpty ? null : verses.first);
      await _rememberPosition(verses.isEmpty ? null : verses.first);
    } catch (e) {
      if (!mounted || token != _loadToken) {
        return;
      }
      setState(() {
        _loading = false;
        _error = 'Gagal memuat surah: $e';
      });
    }
  }

  Future<Set<String>> _loadBookmarkedIds(List<QuranVerse> verses) async {
    if (verses.isEmpty) {
      return <String>{};
    }
    try {
      return await _memorization.bookmarkedIds(
        verses.map((QuranVerse verse) => verse.id),
      );
    } catch (_) {
      return <String>{};
    }
  }

  Future<List<int>> _loadNeedsReviewAyahs(List<QuranVerse> verses) async {
    if (verses.isEmpty) {
      return const <int>[];
    }
    try {
      final Map<String, QuranMemoryStatus> marks = await _memorization
          .statusesFor(verses.map((QuranVerse v) => v.id));
      final List<int> ayahs = <int>[
        for (final QuranVerse verse in verses)
          if (marks[verse.id] == QuranMemoryStatus.needsReview) verse.ayah,
      ];
      ayahs.sort();
      return ayahs;
    } catch (_) {
      return const <int>[];
    }
  }

  void _jumpNextNeedsReview() {
    if (_needsReviewAyahs.isEmpty) {
      return;
    }
    final int next = _needsReviewAyahs.firstWhere(
      (int ayah) => ayah > _ayah,
      orElse: () => _needsReviewAyahs.first,
    );
    _goToAyah(next);
  }

  void _cycleRepeat() {
    final int next = _audio.repeatCount >= 3 ? 1 : _audio.repeatCount + 1;
    _audio.setRepeatCount(next);
  }

  Future<void> _openQuickJumpSheet() async {
    final MushafTarget? target = await showModalBottomSheet<MushafTarget>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (BuildContext context) => _MushafQuickJumpSheet(
        surahs: _surahs.isEmpty ? QFlowDefaultSurahs.options : _surahs,
        resolveJuz: _corpus.firstVerseOfJuz,
      ),
    );
    if (target != null && mounted) {
      await _jumpTo(target.surah, target.ayah);
    }
  }

  Future<void> _rememberPosition(QuranVerse? verse) async {
    if (verse == null) {
      return;
    }
    try {
      await _memorization.saveLastPosition(verse.id, label: verse.reference);
    } catch (_) {
      // Posisi terakhir bersifat kenyamanan; kegagalan simpan tidak boleh
      // menjatuhkan layar baca.
    }
  }

  void _goToAyah(int ayah) {
    if (ayah == _ayah) {
      return;
    }
    final QuranVerse? verse = _verseAt(ayah);
    _cancelGap();
    setState(() => _ayah = ayah);
    _noteSessionVerse(verse);
    unawaited(_audio.stop());
    unawaited(_rememberPosition(verse));
  }

  QuranVerse? _verseAt(int ayah) {
    for (final QuranVerse verse in _verses) {
      if (verse.ayah == ayah) {
        return verse;
      }
    }
    return null;
  }

  QuranVerse? get _activeVerse => _verseAt(_ayah);

  /// Hukum yang dimatikan lewat Setelan dirender netral (tanpa warna/ketuk).
  Set<TajwidRule> get _mutedRules =>
      TajwidLawRules.mutedFor(_settings.tajwidLawToggles);

  void _setZen(bool value) {
    if (_zen == value) {
      return;
    }
    setState(() => _zen = value);
    widget.onZenChanged?.call(value);
  }

  Future<void> _toggleAudio(
    QuranVerse verse, {
    bool promptDownload = true,
  }) async {
    // Aksi manual/perpindahan baru membatalkan jeda otomatis yang tertunda.
    _cancelGap();
    if (promptDownload && _audio.state.status == QariAudioStatus.idle) {
      final bool handled = await _maybePromptOfflinePlayback(verse);
      if (handled || !mounted) {
        return;
      }
    }
    if (_ayah != verse.ayah) {
      setState(() => _ayah = verse.ayah);
    }
    _noteSessionVerse(verse);
    // Ketukan eksplisit pada ayat/segel pemutar adalah niat pengguna untuk
    // menyimak ayat itu: buang jendela tahan-gulir manual lalu pusatkan.
    _userScrollTimer?.cancel();
    _userScrollHeld = false;
    _followActiveVerse();
    unawaited(_rememberPosition(verse));
    final String qariId =
        QariProfiles.find(_settings.qariId)?.id ?? QariProfiles.alafasy.id;
    final QariAudioResult result = await _audio.toggle(
      verse: verse,
      qariId: qariId,
      qariName: QariProfiles.displayName(qariId),
    );
    if (!mounted) {
      return;
    }
    if (result.status == QariAudioStatus.missing ||
        result.status == QariAudioStatus.error) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              result.message ?? QFlowL10n.of(context).audioUnavailableFallback,
            ),
          ),
        );
    }
    if (result.status == QariAudioStatus.playing) {
      _prefetchUpcoming();
    }
    setState(() {});
  }

  String get _qariId =>
      QariProfiles.find(_settings.qariId)?.id ?? QariProfiles.alafasy.id;

  /// Saat pengguna menekan Play pada ayat yang belum tersedia lokal: tawarkan
  /// Unduh Surah atau Putar Online. Mengembalikan `true` bila permintaan sudah
  /// ditangani (dialog/unduhan), `false` bila boleh langsung diputar.
  Future<bool> _maybePromptOfflinePlayback(QuranVerse verse) async {
    if (!_downloads.isSupported || _downloads.indexFailed) {
      return false;
    }
    await _downloads.loadIndex();
    if (!mounted || _downloads.indexFailed) {
      return false;
    }
    final String qariId = _qariId;
    final int surah = verse.surahNumber ?? _surahNumber;
    final int totalAyahs = _verses.isEmpty ? verse.ayah : _verses.last.ayah;
    if (_downloads.isSurahDownloaded(qariId, surah, totalAyahs: totalAyahs)) {
      return false;
    }
    if (await _audio.hasLocalAudioFor(qariId: qariId, verse: verse)) {
      return false;
    }
    if (!mounted) {
      return true;
    }
    final QFlowL10n l10n = QFlowL10n.of(context);
    final _PlaybackChoice? choice = await showModalBottomSheet<_PlaybackChoice>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (BuildContext sheetContext) => Padding(
        key: const ValueKey<String>('mushaf-offline-choice'),
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              l10n.downloadSheetTitle,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            Text(
              l10n.downloadSheetBody(
                'QS. $surah',
                QariProfiles.displayName(qariId),
              ),
              style: TextStyle(
                fontSize: 12,
                height: 1.45,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            if (!_downloads.isSupported)
              Text(
                l10n.downloadUnsupported,
                key: const ValueKey<String>('mushaf-download-unsupported'),
                style: TextStyle(
                  fontSize: 11.5,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              )
            else
              FilledButton.icon(
                key: const ValueKey<String>('mushaf-download-surah'),
                onPressed: () =>
                    Navigator.of(sheetContext).pop(_PlaybackChoice.download),
                icon: const Icon(Icons.download_for_offline_outlined, size: 18),
                label: Text(l10n.downloadSurah),
              ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              key: const ValueKey<String>('mushaf-play-online'),
              onPressed: () =>
                  Navigator.of(sheetContext).pop(_PlaybackChoice.online),
              icon: const Icon(Icons.wifi, size: 18),
              label: Text(l10n.playOnline),
            ),
          ],
        ),
      ),
    );
    if (!mounted || choice == null) {
      return true;
    }
    if (choice == _PlaybackChoice.online) {
      return false;
    }
    final SurahDownloadTask task = _downloads.downloadSurah(
      qariId: qariId,
      surahNumber: surah,
      ayahs: _verses.map((QuranVerse v) => v.ayah).toList(growable: false),
      urlFor: (int ayah) =>
          QariProfiles.streamUrlFor(
            qariId: qariId,
            surahNumber: surah,
            ayah: ayah,
          ) ??
          '',
      totalAyahs: totalAyahs,
    );
    final bool? downloaded = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) =>
          _SurahDownloadDialog(task: task, l10n: l10n),
    );
    if (!mounted) {
      return true;
    }
    if (downloaded == true) {
      await _toggleAudio(verse, promptDownload: false);
    } else if (task.isCancelled) {
      _showSnack(l10n.downloadCanceled);
    } else {
      _showSnack(l10n.downloadFailed);
    }
    return true;
  }

  /// Indeks ayat yang sedang diputar; jatuh ke ayat aktif bila pemutar idle.
  int get _audioVerseIndex {
    final String? verseId = _audio.state.verseId;
    if (verseId != null) {
      final int index = _verses.indexWhere(
        (QuranVerse verse) => verse.id == verseId,
      );
      if (index >= 0) {
        return index;
      }
    }
    return _verses.indexWhere((QuranVerse verse) => verse.ayah == _ayah);
  }

  /// Siapkan ayat berikutnya (atau ayat ini saat Loop 1 Ayat) lebih awal agar
  /// transisi antar-ayat nyaris tanpa jeda; kegagalan diabaikan service.
  void _prefetchUpcoming() {
    final int index = _audioVerseIndex;
    if (index < 0) {
      return;
    }
    if (_audio.loopSingleVerse) {
      unawaited(_audio.prefetch(verse: _verses[index], qariId: _qariId));
      return;
    }
    if (index + 1 < _verses.length) {
      unawaited(_audio.prefetch(verse: _verses[index + 1], qariId: _qariId));
    }
  }

  Future<void> _handlePlayPause() async {
    // Saat jeda antar-ayat berjalan, tombol Putar mempercepat target berikutnya
    // (bukan memulai ulang ayat yang sudah selesai).
    final VoidCallback? pending = _pendingAdvance;
    if (pending != null) {
      _cancelGap();
      pending();
      return;
    }
    final QuranVerse? verse = _verseAt(_ayah) ?? _activeVerse;
    if (verse == null) {
      return;
    }
    await _toggleAudio(verse);
  }

  Future<void> _playAdjacentAyah(int delta) async {
    final int index = _audioVerseIndex;
    if (index < 0) {
      return;
    }
    final int next = index + delta;
    if (next < 0 || next >= _verses.length) {
      return;
    }
    await _toggleAudio(_verses[next]);
  }

  Future<void> _goToAdjacentSurah(int delta) async {
    final int target = (_surahNumber + delta).clamp(1, 114);
    if (target == _surahNumber) {
      return;
    }
    await _loadSurah(target);
  }

  void _toggleLoopSingle() {
    _cancelGap();
    final bool next = !_audio.loopSingleVerse;
    _audio.setLoopSingleVerse(next);
    final int index = _audioVerseIndex;
    if (next && index >= 0) {
      unawaited(_audio.prefetch(verse: _verses[index], qariId: _qariId));
    }
    setState(() {});
  }

  /// Kembali ke ayat terakhir yang dibaca/diputar (`quran_last_positions`).
  Future<void> _resumeLastPosition() async {
    final QFlowL10n l10n = QFlowL10n.of(context);
    QuranLastPosition? last;
    try {
      last = await _memorization.lastPosition();
    } catch (_) {
      last = null;
    }
    if (!mounted) {
      return;
    }
    if (last == null) {
      _showSnack(l10n.resumeLastPositionEmpty);
      return;
    }
    final List<String> parts = last.verseId.split(':');
    final int? surah = parts.isEmpty ? null : int.tryParse(parts.first);
    final int? ayah = parts.length < 2 ? null : int.tryParse(parts[1]);
    if (surah == null) {
      _showSnack(l10n.resumeLastPositionEmpty);
      return;
    }
    await _jumpTo(surah, ayah ?? 1);
    if (mounted) {
      _showSnack(
        l10n.resumeLastPositionLabel(
          last.label.isEmpty ? last.verseId : last.label,
        ),
      );
    }
  }

  void _showSnack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _toggleBookmark(QuranVerse verse) async {
    final QFlowL10n l10n = QFlowL10n.of(context);
    final bool next = !_bookmarkedIds.contains(verse.id);
    setState(() {
      if (next) {
        _bookmarkedIds = <String>{..._bookmarkedIds, verse.id};
      } else {
        _bookmarkedIds = <String>{..._bookmarkedIds}..remove(verse.id);
      }
    });
    try {
      await _memorization.setBookmarked(verse.id, next);
    } catch (_) {
      // Penanda bersifat kenyamanan; kegagalan simpan tidak menjatuhkan UI.
    }
    if (!mounted) {
      return;
    }
    _showSnack(
      next
          ? l10n.bookmarkAdded(verse.reference)
          : l10n.bookmarkRemoved(verse.reference),
    );
  }

  Future<void> _openBookmarksSheet() async {
    final QFlowL10n l10n = QFlowL10n.of(context);
    List<String> ids;
    try {
      ids = await _memorization.allBookmarkVerseIds();
    } catch (_) {
      ids = const <String>[];
    }
    final List<QuranVerse> verses = <QuranVerse>[];
    for (final String id in ids) {
      try {
        final QuranVerse? verse = await _corpus.verseById(id);
        if (verse != null) {
          verses.add(verse);
        }
      } catch (_) {
        // Id lama yang tidak ada di korpus dilewati.
      }
    }
    if (!mounted) {
      return;
    }
    final MushafTarget? target = await showModalBottomSheet<MushafTarget>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (BuildContext sheetContext) => ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 420),
        child: Column(
          key: const ValueKey<String>('mushaf-bookmarks-sheet'),
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                l10n.bookmarkTitle,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            if (verses.isEmpty)
              Padding(
                padding: const EdgeInsets.all(20),
                child: Text(l10n.bookmarkEmpty, textAlign: TextAlign.center),
              )
            else
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: verses.length,
                  itemBuilder: (BuildContext context, int index) {
                    final QuranVerse verse = verses[index];
                    return ListTile(
                      key: ValueKey<String>('mushaf-bookmark-item-${verse.id}'),
                      dense: true,
                      leading: Icon(
                        Icons.bookmark,
                        size: 18,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      title: Text(verse.reference),
                      subtitle: Text(
                        verse.plainArabic,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textDirection: TextDirection.rtl,
                      ),
                      onTap: () => Navigator.of(sheetContext).pop(
                        MushafTarget(
                          surah: verse.surahNumber ?? 1,
                          ayah: verse.ayah,
                        ),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
    if (target != null && mounted) {
      await _jumpTo(target.surah, target.ayah);
    }
  }

  void _toggleSpotlight(String key) {
    if (!_lawEnabled(key)) {
      return;
    }
    setState(() {
      _spotlightLaw = _spotlightLaw == key ? null : key;
    });
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: <Widget>[
            if (!_zen && !widget.embedded) _buildHeader(scheme),
            if (_audio.state.status != QariAudioStatus.idle)
              _buildAudioIsland(scheme),
            Expanded(child: _buildBody(scheme)),
            if (_zen) _buildZenExit(scheme),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(ColorScheme scheme) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 8, 4),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  QFlowL10n.of(context).mushafKicker,
                  key: const ValueKey<String>('mushaf-kicker'),
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.1,
                    color: scheme.secondary,
                  ),
                ),
                Text(
                  QFlowL10n.of(context).mushafHeading,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
              ],
            ),
          ),
          IconButton(
            key: const ValueKey<String>('mushaf-back'),
            tooltip: QFlowL10n.of(context).backTooltip,
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const Icon(Icons.arrow_back_rounded, size: 20),
          ),
        ],
      ),
    );
  }

  /// Membalik ikon arah media (`first_page`, `skip_previous`, `skip_next`,
  /// `last_page`) saat RTL aktif karena ikon-ikon tersebut tidak memiliki
  /// `matchTextDirection: true` di Material Icons.
  Widget _directionalMediaIcon(
    BuildContext context,
    IconData icon, {
    required double size,
    Color? color,
    TextDirection? textDirection,
  }) {
    final bool isRtl =
        (textDirection ?? Directionality.of(context)) == TextDirection.rtl;
    return Transform.flip(
      flipX: isRtl,
      child: Icon(icon, size: size, color: color),
    );
  }

  Widget _buildAudioIsland(ColorScheme scheme) {
    final QFlowL10n l10n = QFlowL10n.of(context);
    final QariAudioState state = _audio.state;
    final bool playing = state.status == QariAudioStatus.playing;
    final bool loading = state.status == QariAudioStatus.loading;
    QuranVerse? audioVerse;
    for (final QuranVerse verse in _verses) {
      if (verse.id == state.verseId) {
        audioVerse = verse;
        break;
      }
    }
    final int surahNumber = audioVerse?.surahNumber ?? _surahNumber;
    String surahName = audioVerse?.surah ?? '';
    if (surahName.isEmpty) {
      for (final QuranSurahOption option in _surahs) {
        if (option.number == surahNumber) {
          surahName = option.name;
          break;
        }
      }
    }
    final bool loop = _audio.loopSingleVerse;
    return Container(
      key: const ValueKey<String>('mushaf-audio-island'),
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 6),
      padding: const EdgeInsetsDirectional.fromSTEB(14, 4, 4, 4),
      decoration: BoxDecoration(
        color: scheme.primary,
        borderRadius: BorderRadius.circular(26),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              if (loading)
                SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: scheme.onPrimary,
                  ),
                )
              else
                Icon(
                  playing ? Icons.graphic_eq : Icons.pause_circle_outline,
                  size: 16,
                  color: scheme.onPrimary,
                ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      '${audioVerse?.reference ?? _verseAt(_ayah)?.reference ?? ''}'
                      ' · ${QariProfiles.displayName(_settings.qariId)}',
                      key: const ValueKey<String>('mushaf-audio-island-label'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: scheme.onPrimary,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      l10n.playerSurahLabel(surahNumber, surahName),
                      key: const ValueKey<String>('mushaf-audio-island-surah'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: scheme.onPrimary.withValues(alpha: 0.75),
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              TextButton(
                key: const ValueKey<String>('mushaf-audio-repeat'),
                onPressed: _cycleRepeat,
                style: TextButton.styleFrom(
                  foregroundColor: scheme.onPrimary,
                  minimumSize: const Size(0, 32),
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                ),
                child: Text(
                  state.targetRepeats > 1
                      ? '${state.currentRepeat}/${state.targetRepeats}x'
                      : '${_audio.repeatCount}x',
                  style: const TextStyle(
                    fontSize: 11,
                    fontFeatures: QFlowTheme.tabularFigures,
                  ),
                ),
              ),
              IconButton(
                key: const ValueKey<String>('mushaf-audio-stop'),
                tooltip: l10n.playerClose,
                onPressed: () => unawaited(_audio.stop()),
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints.tightFor(
                  width: 32,
                  height: 32,
                ),
                icon: Icon(Icons.close, size: 16, color: scheme.onPrimary),
              ),
            ],
          ),
          Wrap(
            alignment: WrapAlignment.spaceEvenly,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              IconButton(
                key: const ValueKey<String>('mushaf-audio-prev-surah'),
                tooltip: l10n.playerPrevSurah,
                onPressed: _surahNumber <= 1
                    ? null
                    : () => unawaited(_goToAdjacentSurah(-1)),
                visualDensity: VisualDensity.compact,
                icon: _directionalMediaIcon(
                  context,
                  Icons.first_page,
                  size: 20,
                  color: scheme.onPrimary,
                ),
              ),
              IconButton(
                key: const ValueKey<String>('mushaf-audio-prev-ayah'),
                tooltip: l10n.playerPrevAyah,
                onPressed: _audioVerseIndex <= 0
                    ? null
                    : () => unawaited(_playAdjacentAyah(-1)),
                visualDensity: VisualDensity.compact,
                icon: _directionalMediaIcon(
                  context,
                  Icons.skip_previous,
                  size: 22,
                  color: scheme.onPrimary,
                ),
              ),
              IconButton.filled(
                key: const ValueKey<String>('mushaf-audio-playpause'),
                tooltip: playing ? l10n.playerPause : l10n.playerPlay,
                onPressed: () => unawaited(_handlePlayPause()),
                style: IconButton.styleFrom(
                  backgroundColor: scheme.onPrimary,
                  foregroundColor: scheme.primary,
                  minimumSize: const Size(40, 40),
                  maximumSize: const Size(40, 40),
                  padding: EdgeInsets.zero,
                ),
                icon: Icon(playing ? Icons.pause : Icons.play_arrow, size: 22),
              ),
              IconButton(
                key: const ValueKey<String>('mushaf-audio-next-ayah'),
                tooltip: l10n.playerNextAyah,
                onPressed:
                    _audioVerseIndex < 0 ||
                        _audioVerseIndex >= _verses.length - 1
                    ? null
                    : () => unawaited(_playAdjacentAyah(1)),
                visualDensity: VisualDensity.compact,
                icon: _directionalMediaIcon(
                  context,
                  Icons.skip_next,
                  size: 22,
                  color: scheme.onPrimary,
                ),
              ),
              IconButton(
                key: const ValueKey<String>('mushaf-audio-next-surah'),
                tooltip: l10n.playerNextSurah,
                onPressed: _surahNumber >= 114
                    ? null
                    : () => unawaited(_goToAdjacentSurah(1)),
                visualDensity: VisualDensity.compact,
                icon: _directionalMediaIcon(
                  context,
                  Icons.last_page,
                  size: 20,
                  color: scheme.onPrimary,
                ),
              ),
              IconButton(
                key: const ValueKey<String>('mushaf-audio-loop'),
                tooltip: loop ? l10n.playerLoopAyahOn : l10n.playerLoopAyah,
                onPressed: _toggleLoopSingle,
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  Icons.repeat_one,
                  size: 20,
                  color: loop
                      ? scheme.onPrimary
                      : scheme.onPrimary.withValues(alpha: 0.55),
                ),
              ),
              TextButton(
                key: const ValueKey<String>('mushaf-audio-gap'),
                onPressed: _cycleGap,
                style: TextButton.styleFrom(
                  foregroundColor: scheme.onPrimary,
                  minimumSize: const Size(0, 32),
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                ),
                child: Text(
                  l10n.playerGapLabel(_gapSeconds),
                  style: const TextStyle(
                    fontSize: 11,
                    fontFeatures: QFlowTheme.tabularFigures,
                  ),
                ),
              ),
            ],
          ),
          if (_audioStatusLabel(l10n) case final String status)
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(2, 0, 8, 4),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  status,
                  key: const ValueKey<String>('mushaf-audio-status'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: scheme.onPrimary.withValues(alpha: 0.85),
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    fontFeatures: QFlowTheme.tabularFigures,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildZenExit(ColorScheme scheme) {
    return Align(
      alignment: AlignmentDirectional.bottomEnd,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: FilledButton.icon(
          key: const ValueKey<String>('mushaf-zen-exit'),
          onPressed: () => _setZen(false),
          icon: const Icon(Icons.close, size: 16),
          label: Text(QFlowL10n.of(context).exitZen),
        ),
      ),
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
                onPressed: _bootstrap,
                icon: const Icon(Icons.refresh),
                label: Text(QFlowL10n.of(context).retryLabel),
              ),
            ],
          ),
        ),
      );
    }
    return _mode == QuranMushafMode.flow
        ? _buildFlow(scheme)
        : _buildFocus(scheme);
  }

  Widget _buildControls(ColorScheme scheme) {
    final bool calm = _settings.calmMushafMode;
    final bool hideSecondary = calm || _settings.hideSecondaryShortcuts;
    final double textScale = MediaQuery.textScalerOf(context)
        .scale(1.0)
        .clamp(1.0, 2.0);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              final bool stack = constraints.maxWidth < 340 || textScale > 1.3;
              if (stack) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    _buildSurahPicker(scheme),
                    const SizedBox(height: 6),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: _buildModeSwitch(scheme),
                    ),
                  ],
                );
              }
              return Row(
                children: <Widget>[
                  Expanded(child: _buildSurahPicker(scheme)),
                  const SizedBox(width: 8),
                  _buildModeSwitch(scheme),
                ],
              );
            },
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              if (!calm) ...<Widget>[
                _togglePill(
                  key: const ValueKey<String>('mushaf-tajwid-toggle'),
                  label: QFlowL10n.of(context)
                      .mushafTajwidToggle(_enabledLawCount),
                  active: _showTajwid && _enabledLawCount > 0,
                  onTap: () => setState(() => _showTajwid = !_showTajwid),
                ),
                if (!_isArabicUi)
                  _togglePill(
                    key: const ValueKey<String>('mushaf-translation-toggle'),
                    label: QFlowL10n.of(context).toggleTranslation,
                    active: _showTranslationLine,
                    onTap: () =>
                        setState(() => _showTranslation = !_showTranslation),
                  ),
                _togglePill(
                  key: const ValueKey<String>('mushaf-zen-toggle'),
                  label: QFlowL10n.of(context).toggleZen,
                  active: _zen,
                  onTap: () => _setZen(!_zen),
                ),
                if (_needsReviewAyahs.isNotEmpty)
                  _togglePill(
                    key: const ValueKey<String>('mushaf-review-jump'),
                    label: QFlowL10n.of(context)
                        .reviewJumpLabel(_needsReviewAyahs.length),
                    active: _needsReviewAyahs.contains(_ayah),
                    onTap: _jumpNextNeedsReview,
                  ),
                _togglePill(
                  key: const ValueKey<String>('mushaf-quick-jump'),
                  label: QFlowL10n.of(context).quickJump,
                  active: false,
                  onTap: () => unawaited(_openQuickJumpSheet()),
                ),
                _togglePill(
                  key: const ValueKey<String>('mushaf-resume-last'),
                  label: QFlowL10n.of(context).resumeLastPosition,
                  active: false,
                  onTap: () => unawaited(_resumeLastPosition()),
                ),
              ],
              if (!hideSecondary) ...<Widget>[
                _togglePill(
                  key: const ValueKey<String>('mushaf-session-summary'),
                  label: QFlowL10n.of(context).sessionSummary,
                  active: false,
                  onTap: () => unawaited(_openSessionSummary()),
                ),
                _togglePill(
                  key: const ValueKey<String>('mushaf-bookmark-jump'),
                  label: _bookmarkedIds.isEmpty
                      ? QFlowL10n.of(context).bookmarkJump
                      : '${QFlowL10n.of(context).bookmarkJump} '
                            '(${_bookmarkedIds.length})',
                  active: _bookmarkedIds.contains(_activeVerse?.id),
                  onTap: () => unawaited(_openBookmarksSheet()),
                ),
              ],
            ],
          ),
          if (_showTajwid) ...<Widget>[
            _buildLegend(scheme),
            if (_spotlightLaw != null) _buildSpotlightBanner(scheme),
          ],
          _buildAyahRail(scheme),
        ],
      ),
    );
  }

  Widget _buildSurahPicker(ColorScheme scheme) {
    return DropdownButtonFormField<int>(
      key: const ValueKey<String>('mushaf-surah-picker'),
      initialValue: _surahNumber,
      isExpanded: true,
      decoration: InputDecoration(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(999),
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(999),
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      items: <DropdownMenuItem<int>>[
        for (final QuranSurahOption option in _surahs)
          DropdownMenuItem<int>(
            value: option.number,
            child: Text(
              option.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
      ],
      onChanged: (int? value) {
        if (value != null) {
          unawaited(_loadSurah(value));
        }
      },
    );
  }

  Widget _buildModeSwitch(ColorScheme scheme) {
    return Container(
      key: const ValueKey<String>('mushaf-mode-switch'),
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Flexible(
            child: _modeButton(
              QFlowL10n.of(context).modeFlow,
              QuranMushafMode.flow,
              scheme,
            ),
          ),
          Flexible(
            child: _modeButton(
              QFlowL10n.of(context).modeFocus,
              QuranMushafMode.focus,
              scheme,
            ),
          ),
        ],
      ),
    );
  }

  Widget _modeButton(String label, QuranMushafMode mode, ColorScheme scheme) {
    final bool active = _mode == mode;
    return GestureDetector(
      key: ValueKey<String>('mushaf-mode-${mode.name}'),
      onTap: () => setState(() => _mode = mode),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: active ? scheme.surface : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: active ? scheme.onSurface : scheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }

  Widget _togglePill({
    required Key key,
    required String label,
    required bool active,
    required VoidCallback onTap,
  }) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return GestureDetector(
      key: key,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: active ? scheme.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: active ? scheme.primary : scheme.outlineVariant,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: active ? scheme.onPrimary : scheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }

  Widget _buildLegend(ColorScheme scheme) {
    final List<TajwidLawConfig> enabled = TajwidLawConfig.all
        .where((TajwidLawConfig law) => _lawEnabled(law.key))
        .toList(growable: false);
    if (enabled.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Text(
          QFlowL10n.of(context).mushafLegendDisabled,
          key: const ValueKey<String>('mushaf-legend-empty'),
          style: TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant),
        ),
      );
    }
    final double textScale = MediaQuery.textScalerOf(context)
        .scale(1.0)
        .clamp(1.0, 2.0);
    return SizedBox(
      height: (34 * textScale).ceilToDouble(),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: enabled.length,
        separatorBuilder: (_, _) => const SizedBox(width: 6),
        itemBuilder: (BuildContext context, int index) {
          final TajwidLawConfig law = enabled[index];
          final bool selected = _spotlightLaw == law.key;
          final bool dimmedPill = _spotlightLaw != null && !selected;
          final Color color = Theme.of(context).brightness == Brightness.dark
              ? law.colorDark
              : law.colorLight;
          return Opacity(
            opacity: dimmedPill ? 0.62 : 1.0,
            child: GestureDetector(
              key: ValueKey<String>('mushaf-law-${law.key}'),
              onTap: () => _toggleSpotlight(law.key),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: selected ? color.withValues(alpha: 0.14) : null,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: selected ? color : scheme.outlineVariant,
                    width: selected ? 1.5 : 1,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      QFlowL10n.of(context).tajwidLawName(law.key),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: selected
                            ? FontWeight.w800
                            : FontWeight.w600,
                        color: selected ? color : scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildSpotlightBanner(ColorScheme scheme) {
    final String? key = _spotlightLaw;
    final TajwidLawConfig? law = key == null
        ? null
        : TajwidLawConfig.forKey(key);
    if (key == null || law == null) {
      return const SizedBox.shrink();
    }
    final int matchCount = _verses
        .where((QuranVerse v) => _verseHasLaw(v, key))
        .length;
    final Color color = Theme.of(context).brightness == Brightness.dark
        ? law.colorDark
        : law.colorLight;
    final QFlowL10n l10n = QFlowL10n.of(context);
    final String statusText = l10n.spotlightStatus(
      l10n.tajwidLawName(law.key),
      matchCount,
      _verses.length,
    );
    return Container(
      key: const ValueKey<String>('mushaf-spotlight-banner'),
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 4,
        children: <Widget>[
          Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(Icons.filter_alt_outlined, size: 15, color: color),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  statusText,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: scheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
          GestureDetector(
            key: const ValueKey<String>('mushaf-spotlight-reset'),
            onTap: () => setState(() => _spotlightLaw = null),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: scheme.surface,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: Text(
                l10n.spotlightReset,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: scheme.primary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAyahRail(ColorScheme scheme) {
    if (_verses.isEmpty) {
      return const SizedBox.shrink();
    }
    final double textScale = MediaQuery.textScalerOf(context)
        .scale(1.0)
        .clamp(1.0, 2.0);
    return SizedBox(
      height: (34 * textScale).ceilToDouble(),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.only(top: 4),
        itemCount: _verses.length,
        separatorBuilder: (_, _) => const SizedBox(width: 5),
        itemBuilder: (BuildContext context, int index) {
          final QuranVerse verse = _verses[index];
          final bool active = verse.ayah == _ayah;
          return GestureDetector(
            key: ValueKey<String>('mushaf-rail-${verse.ayah}'),
            onTap: () => _goToAyah(verse.ayah),
            child: Container(
              constraints: const BoxConstraints(minWidth: 32),
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              decoration: BoxDecoration(
                color: active ? scheme.primary : Colors.transparent,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: active ? scheme.primary : scheme.outlineVariant,
                ),
              ),
              child: Text(
                '${verse.ayah}',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: active ? scheme.onPrimary : scheme.onSurfaceVariant,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildFlow(ColorScheme scheme) {
    final int headerOffset = _zen ? 0 : 1;
    if (_verses.isEmpty) {
      return ListView(
        key: const ValueKey<String>('mushaf-flow'),
        padding: const EdgeInsets.only(bottom: 24),
        children: <Widget>[
          if (!_zen) _buildControls(scheme),
          Padding(
            padding: const EdgeInsets.all(24),
            child: Center(child: Text(QFlowL10n.of(context).surahUnavailable)),
          ),
        ],
      );
    }
    return NotificationListener<ScrollNotification>(
      onNotification: _onFlowScrollNotification,
      child: Center(
        child: ConstrainedBox(
          key: const ValueKey<String>('mushaf-reading-column'),
          // Kolom baca ideal di tablet/laptop: baris Arab & terjemahan tidak
          // memanjang dari ujung ke ujung layar.
          constraints: const BoxConstraints(maxWidth: 680),
          child: ListView.builder(
            key: const ValueKey<String>('mushaf-flow'),
            controller: _flowScroll,
            padding: EdgeInsets.only(bottom: _flowBottomPadding),
            itemCount: _verses.length + headerOffset,
            itemBuilder: (BuildContext context, int index) {
              if (!_zen && index == 0) {
                return _buildControls(scheme);
              }
              final QuranVerse verse = _verses[index - headerOffset];
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    // Kunci hanya membungkus blok ayat Arab (tanpa baris
                    // terjemahan) agar Center Focus memusatkan ayat yang sedang
                    // diputar, bukan seluruh item beserta terjemahannya.
                    KeyedSubtree(
                      key: _verseKeys[verse.id],
                      child: _buildFlowingVerse(verse, scheme),
                    ),
                    if (_showTranslationLine)
                      Padding(
                        padding: const EdgeInsets.only(
                          bottom: 14,
                          left: 2,
                          right: 2,
                        ),
                        child: Text(
                          _corpus.localizedTranslation(
                            verse,
                            languageCode: _settings.languageCode,
                          ),
                          key: ValueKey<String>(
                            'mushaf-translation-${verse.id}',
                          ),
                          style: TextStyle(
                            fontSize: _settings.translationFontSize,
                            height: 1.55,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Future<void> _ensureEnglishTranslations() async {
    await _corpus.ensureEnglishTranslations();
    if (mounted) {
      setState(() {});
    }
  }

  static const List<String> _waqfSymbols = <String>[
    'ۖ',
    'ۗ',
    'ۘ',
    'ۙ',
    'ۚ',
    'ۛ',
  ];

  static List<String> _waqfSignsIn(String arabic) {
    final List<String> found = <String>[];
    for (final String symbol in _waqfSymbols) {
      if (arabic.contains(symbol)) {
        found.add(symbol);
      }
    }
    return found;
  }

  Future<void> _copyToClipboard(String text, String confirmation) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(confirmation)));
  }

  Future<void> _openVerseActionsSheet(QuranVerse verse) async {
    final QFlowL10n l10n = QFlowL10n.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final String translation = _corpus.localizedTranslation(
      verse,
      languageCode: _settings.languageCode,
    );
    final List<String> waqfSigns = _waqfSignsIn(verse.plainArabic);
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (BuildContext sheetContext) {
        return SafeArea(
          child: SingleChildScrollView(
            key: const ValueKey<String>('mushaf-verse-action-sheet'),
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  verse.reference,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: scheme.primary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  verse.plainArabic,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.right,
                  textDirection: TextDirection.rtl,
                  style: QFlowArabicTypography.style(
                    fontSize: 18,
                    height: 1.7,
                    color: scheme.onSurface,
                  ),
                ),
                if (waqfSigns.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 8),
                  Container(
                    key: const ValueKey<String>('mushaf-action-waqf-info'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.primary.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        for (final String symbol in waqfSigns)
                          if (l10n.waqfDescription(symbol) != null)
                            Text(
                              l10n.waqfDescription(symbol)!,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Divider(color: scheme.outlineVariant, height: 1),
                ListTile(
                  key: const ValueKey<String>('mushaf-action-play'),
                  leading: Icon(
                    Icons.play_circle_outline,
                    color: scheme.primary,
                  ),
                  title: Text(l10n.verseActionPlay),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    unawaited(_toggleAudio(verse));
                  },
                ),
                ListTile(
                  key: const ValueKey<String>('mushaf-action-bookmark'),
                  leading: Icon(
                    _bookmarkedIds.contains(verse.id)
                        ? Icons.bookmark
                        : Icons.bookmark_border,
                    color: scheme.primary,
                  ),
                  title: Text(
                    _bookmarkedIds.contains(verse.id)
                        ? l10n.bookmarkRemove
                        : l10n.bookmarkAction,
                  ),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    unawaited(_toggleBookmark(verse));
                  },
                ),
                ListTile(
                  key: const ValueKey<String>('mushaf-action-copy-arabic'),
                  leading: const Icon(Icons.copy_outlined),
                  title: Text(l10n.verseActionCopyArabic),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    unawaited(
                      _copyToClipboard(verse.plainArabic, l10n.copiedArabicMsg),
                    );
                  },
                ),
                ListTile(
                  key: const ValueKey<String>('mushaf-action-copy-translation'),
                  leading: const Icon(Icons.translate_outlined),
                  title: Text(l10n.verseActionCopyTranslation),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    unawaited(
                      _copyToClipboard(
                        '$translation (${verse.reference})',
                        l10n.copiedTranslationMsg,
                      ),
                    );
                  },
                ),
                ListTile(
                  key: const ValueKey<String>('mushaf-action-share'),
                  leading: const Icon(Icons.share_outlined),
                  title: Text(l10n.verseActionShare),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    final String shareText =
                        '${verse.plainArabic}\n\n'
                        '"$translation"\n'
                        '— QS. ${verse.reference} (Q-Flow)';
                    unawaited(_copyToClipboard(shareText, l10n.sharedVerseMsg));
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildFlowingVerse(QuranVerse verse, ColorScheme scheme) {
    final bool dimmed =
        _spotlightLaw != null && !_verseHasLaw(verse, _spotlightLaw!);
    final bool active = verse.ayah == _ayah;
    final bool dark = scheme.brightness == Brightness.dark;
    final bool nowPlaying =
        _audio.state.verseId == verse.id &&
        _audio.state.status != QariAudioStatus.idle;
    return Opacity(
      opacity: dimmed ? 0.52 : 1,
      child: GestureDetector(
        key: ValueKey<String>('mushaf-verse-${verse.id}'),
        behavior: HitTestBehavior.opaque,
        onTap: () {
          _goToAyah(verse.ayah);
          unawaited(_openVerseActionsSheet(verse));
        },
        child: Container(
          key: ValueKey<String>('mushaf-verse-surface-${verse.id}'),
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          // Sorotan ayat aktif: tint lembut + garis tepi jelas. Alpha tetap
          // rendah agar teks Uthmani Amiri tetap terbaca di mode terang
          // maupun gelap (Basalt Night).
          decoration: active
              ? BoxDecoration(
                  color: scheme.primary.withValues(alpha: dark ? 0.18 : 0.09),
                  borderRadius: BorderRadius.circular(QFlowTheme.controlRadius),
                  border: Border.all(
                    color: scheme.primary.withValues(alpha: dark ? 0.7 : 0.45),
                    width: 1.2,
                  ),
                )
              : null,
          child: QuranArabicText(
            verse: verse,
            showTajwid: _showTajwid && _enabledLawCount > 0,
            fontSize: _settings.arabicFontSize,
            textAlign: TextAlign.right,
            tajwidDetailEnabled: _spotlightLaw == null,
            mutedRules: _mutedRules,
            spotlightRules: _spotlightLaw == null
                ? null
                : TajwidLawRules.rulesForKey(_spotlightLaw!),
            scrollable: false,
            trailingSpan: WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  if (nowPlaying)
                    Padding(
                      padding: const EdgeInsets.only(right: 4, left: 2),
                      child: Icon(
                        Icons.graphic_eq,
                        key: ValueKey<String>('mushaf-now-playing-${verse.id}'),
                        size: 14,
                        color: scheme.primary,
                        semanticLabel: QFlowL10n.of(context).playerNowPlaying,
                      ),
                    ),
                  GestureDetector(
                    key: ValueKey<String>('mushaf-seal-${verse.ayah}'),
                    onTap: () => unawaited(_toggleAudio(verse)),
                    child: Padding(
                      padding: const EdgeInsets.only(right: 6, left: 2),
                      child: Text(
                        '﴿${_arabicNumber(verse.ayah)}﴾',
                        style: TextStyle(
                          fontFamily: 'Amiri',
                          fontFamilyFallback: const <String>[
                            'Noto Naskh Arabic',
                            'serif',
                          ],
                          fontSize: _settings.arabicFontSize * 0.78,
                          color: scheme.secondary,
                          fontWeight: FontWeight.w700,
                          height: 1.2,
                        ),
                      ),
                    ),
                  ),
                  GestureDetector(
                    key: ValueKey<String>('mushaf-verse-menu-${verse.id}'),
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      _goToAyah(verse.ayah);
                      unawaited(_openVerseActionsSheet(verse));
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 2,
                      ),
                      child: Icon(
                        Icons.more_horiz,
                        size: 16,
                        color: scheme.onSurfaceVariant,
                        semanticLabel: QFlowL10n.of(context)
                            .verseActionsTooltip,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Nama hukum pada `TajwidCatalog` yang mewakili satu kunci Model 6.
  ///
  /// `Mad Far'i` mencakup seluruh turunan mad panjang (lazim/munfasil/badal)
  /// sehingga spotlight tidak kehilangan ayat yang memakai salah satunya.
  static const Map<String, List<String>> _catalogLawsByKey =
      <String, List<String>>{
        'ikhfa': <String>['Ikhfa'],
        'qalqalah': <String>['Qalqalah'],
        'idgham_bi': <String>['Idgham Bighunnah'],
        'idgham_bila': <String>['Idgham Bilaghunnah'],
        'iqlab': <String>['Iqlab'],
        'mad_thabii': <String>['Mad Thabi’i'],
        'mad_farqi': <String>['Mad Lazim', 'Mad Munfasil', 'Mad Badal'],
        'izhar': <String>['Izhar Halqi'],
        'ghunnah': <String>['Ghunnah'],
        'idgham_mimi': <String>['Ikhfa Syafawi'],
      };

  bool _verseHasLaw(QuranVerse verse, String lawKey) {
    final List<String>? wanted = _catalogLawsByKey[lawKey];
    if (wanted == null) {
      return false;
    }
    final List<String> laws = TajwidCatalog.verifiedLawsForVerse(
      verse.audioKey,
      verse.arabic,
    );
    return laws.any(wanted.contains);
  }

  Widget _buildFocus(ColorScheme scheme) {
    final QuranVerse? verse = _activeVerse;
    if (verse == null) {
      return ListView(
        key: const ValueKey<String>('mushaf-focus'),
        children: <Widget>[
          if (!_zen) _buildControls(scheme),
          Padding(
            padding: const EdgeInsets.all(24),
            child: Center(child: Text(QFlowL10n.of(context).verseUnavailable)),
          ),
        ],
      );
    }
    final int index = _verses.indexOf(verse);
    return SingleChildScrollView(
      key: const ValueKey<String>('mushaf-focus'),
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (!_zen) _buildControls(scheme),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Container(
                  padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
                  decoration: BoxDecoration(
                    color: scheme.surface,
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(32),
                      topRight: Radius.circular(32),
                      bottomLeft: Radius.circular(32),
                      bottomRight: Radius.circular(12),
                    ),
                    border: Border.all(color: scheme.outlineVariant),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        runSpacing: 4,
                        children: <Widget>[
                          Text(
                            verse.reference,
                            key: const ValueKey<String>(
                              'mushaf-focus-reference',
                            ),
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: scheme.primary,
                            ),
                          ),
                          Wrap(
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 8,
                            children: <Widget>[
                              GestureDetector(
                                key: const ValueKey<String>(
                                  'mushaf-focus-audio',
                                ),
                                onTap: () => unawaited(_toggleAudio(verse)),
                                child: Text(
                                  _audio.state.verseId == verse.id &&
                                          _audio.state.status ==
                                              QariAudioStatus.playing
                                      ? QFlowL10n.of(context).pauseAudio
                                      : QFlowL10n.of(context).playQari,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: scheme.secondary,
                                  ),
                                ),
                              ),
                              GestureDetector(
                                key: ValueKey<String>(
                                  'mushaf-focus-menu-${verse.id}',
                                ),
                                behavior: HitTestBehavior.opaque,
                                onTap: () =>
                                    unawaited(_openVerseActionsSheet(verse)),
                                child: Padding(
                                  padding: const EdgeInsets.all(2),
                                  child: Icon(
                                    Icons.more_horiz,
                                    size: 18,
                                    color: scheme.onSurfaceVariant,
                                    semanticLabel: QFlowL10n.of(context)
                                        .verseActionsTooltip,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      GestureDetector(
                        key: ValueKey<String>('mushaf-focus-verse-${verse.id}'),
                        behavior: HitTestBehavior.opaque,
                        onTap: () => unawaited(_openVerseActionsSheet(verse)),
                        child: QuranArabicText(
                          verse: verse,
                          showTajwid: _showTajwid && _enabledLawCount > 0,
                          fontSize: _settings.arabicFontSize,
                          maxHeight: 420,
                          textAlign: TextAlign.center,
                          tajwidDetailEnabled: _spotlightLaw == null,
                          mutedRules: _mutedRules,
                          spotlightRules: _spotlightLaw == null
                              ? null
                              : TajwidLawRules.rulesForKey(_spotlightLaw!),
                        ),
                      ),
                      if (_showTranslationLine) ...<Widget>[
                        const SizedBox(height: 14),
                        Divider(color: scheme.outlineVariant, height: 1),
                        const SizedBox(height: 12),
                        Text(
                          _corpus.localizedTranslation(
                            verse,
                            languageCode: _settings.languageCode,
                          ),
                          key: ValueKey<String>('mushaf-focus-translation'),
                          style: TextStyle(
                            fontSize: _settings.translationFontSize,
                            height: 1.6,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: OutlinedButton(
                        key: const ValueKey<String>('mushaf-focus-prev'),
                        onPressed: index <= 0
                            ? null
                            : () => _goToAyah(_verses[index - 1].ayah),
                        child: Text(
                          QFlowL10n.of(context).prevAyah,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton(
                        key: const ValueKey<String>('mushaf-focus-next'),
                        onPressed: index >= _verses.length - 1
                            ? null
                            : () => _goToAyah(_verses[index + 1].ayah),
                        child: Text(
                          QFlowL10n.of(context).nextAyah,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static String _arabicNumber(int value) {
    const List<String> digits = <String>[
      '٠',
      '١',
      '٢',
      '٣',
      '٤',
      '٥',
      '٦',
      '٧',
      '٨',
      '٩',
    ];
    return '$value'
        .split('')
        .map((String c) => digits[int.tryParse(c) ?? 0])
        .join();
  }
}

/// Cadangan minimal daftar surah ketika korpus benar-benar kosong.
abstract final class QFlowDefaultSurahs {
  static const List<QuranSurahOption> options = <QuranSurahOption>[
    QuranSurahOption(number: 1, name: 'Al-Fatihah', ayahCount: 7),
    QuranSurahOption(number: 112, name: 'Al-Ikhlas', ayahCount: 4),
  ];
}

/// Lembar lompat cepat surah/ayat (`67:3`, nomor surah, atau nama surah).
class _MushafQuickJumpSheet extends StatefulWidget {
  final List<QuranSurahOption> surahs;
  final Future<QuranVerse?> Function(int juz) resolveJuz;

  const _MushafQuickJumpSheet({required this.surahs, required this.resolveJuz});

  @override
  State<_MushafQuickJumpSheet> createState() => _MushafQuickJumpSheetState();
}

class _MushafQuickJumpSheetState extends State<_MushafQuickJumpSheet> {
  final TextEditingController _controller = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  MushafTarget? _parseDirectRef(String input) {
    final RegExpMatch? match = RegExp(r'^\s*(\d{1,3})\s*[:.]\s*(\d{1,3})\s*$')
        .firstMatch(input);
    if (match == null) {
      return null;
    }
    final int? surah = int.tryParse(match.group(1)!);
    final int? ayah = int.tryParse(match.group(2)!);
    if (surah == null || ayah == null || surah < 1 || surah > 114 || ayah < 1) {
      return null;
    }
    return MushafTarget(surah: surah, ayah: ayah);
  }

  List<QuranSurahOption> _filteredSurahs() {
    final String q = _query.trim().toLowerCase();
    if (q.isEmpty) {
      return widget.surahs;
    }
    return widget.surahs
        .where(
          (QuranSurahOption s) =>
              s.name.toLowerCase().contains(q) ||
              '${s.number}' == q ||
              s.label.toLowerCase().contains(q),
        )
        .toList(growable: false);
  }

  /// Melompat ke ayat pertama Juz terpilih memakai data korpus (bukan peta
  /// halaman hard-coded), jadi tetap akurat untuk semua 30 Juz.
  Future<void> _jumpToJuz(int juz) async {
    final QuranVerse? verse = await widget.resolveJuz(juz);
    if (!mounted) {
      return;
    }
    if (verse == null) {
      Navigator.of(context).pop();
      return;
    }
    Navigator.of(context)
        .pop(MushafTarget(surah: verse.surahNumber ?? 1, ayah: verse.ayah));
  }

  void _submit() {
    final MushafTarget? direct = _parseDirectRef(_query);
    if (direct != null) {
      Navigator.of(context).pop(direct);
      return;
    }
    final List<QuranSurahOption> matches = _filteredSurahs();
    if (matches.isNotEmpty) {
      Navigator.of(context)
          .pop(MushafTarget(surah: matches.first.number, ayah: 1));
    }
  }

  @override
  Widget build(BuildContext context) {
    final MushafTarget? direct = _parseDirectRef(_query);
    final List<QuranSurahOption> matches = _filteredSurahs();
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        MediaQuery.viewInsetsOf(context).bottom + 16,
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 420),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            TextField(
              key: const ValueKey<String>('mushaf-quick-jump-input'),
              controller: _controller,
              autofocus: true,
              textInputAction: TextInputAction.go,
              decoration: InputDecoration(
                hintText: QFlowL10n.of(context).quickJumpHint,
                prefixIcon: const Icon(Icons.search, size: 18),
              ),
              onChanged: (String value) => setState(() => _query = value),
              onSubmitted: (_) => _submit(),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<int>(
              key: const ValueKey<String>('mushaf-jump-juz'),
              initialValue: null,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: QFlowL10n.of(context).quickJumpJuz,
                prefixIcon: const Icon(Icons.menu_book_outlined, size: 18),
                isDense: true,
              ),
              items: <DropdownMenuItem<int>>[
                for (int juz = 1; juz <= 30; juz += 1)
                  DropdownMenuItem<int>(
                    value: juz,
                    child: Text(QFlowL10n.of(context).juzLabel(juz)),
                  ),
              ],
              onChanged: (int? juz) {
                if (juz != null) {
                  unawaited(_jumpToJuz(juz));
                }
              },
            ),
            const SizedBox(height: 8),
            if (direct != null)
              ListTile(
                key: const ValueKey<String>('mushaf-quick-jump-direct'),
                dense: true,
                leading: const Icon(Icons.bolt_outlined, size: 18),
                title: Text(
                  QFlowL10n.of(context)
                      .jumpToSurahAyah(direct.surah, direct.ayah),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                onTap: () => Navigator.of(context).pop(direct),
              ),
            Flexible(
              child: matches.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: Text(
                        QFlowL10n.of(context).surahNotFound,
                        textAlign: TextAlign.center,
                      ),
                    )
                  : ListView.builder(
                      shrinkWrap: true,
                      itemCount: matches.length,
                      itemBuilder: (BuildContext context, int index) {
                        final QuranSurahOption option = matches[index];
                        return ListTile(
                          key: ValueKey<String>(
                            'mushaf-jump-surah-${option.number}',
                          ),
                          dense: true,
                          title: Text(
                            option.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          onTap: () => Navigator.of(context)
                              .pop(MushafTarget(surah: option.number, ayah: 1)),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Pilihan saat audio surah belum tersedia lokal.
enum _PlaybackChoice { download, online }

/// Dialog progres unduhan surah dengan tombol batal.
class _SurahDownloadDialog extends StatefulWidget {
  const _SurahDownloadDialog({required this.task, required this.l10n});

  final SurahDownloadTask task;
  final QFlowL10n l10n;

  @override
  State<_SurahDownloadDialog> createState() => _SurahDownloadDialogState();
}

class _SurahDownloadDialogState extends State<_SurahDownloadDialog> {
  /// Cegah pop ganda: tombol Batal menutup dialog lebih dulu, lalu callback
  /// `done` tidak boleh mem-pop route halaman di belakangnya.
  bool _closed = false;

  @override
  void initState() {
    super.initState();
    widget.task.progress.addListener(_onProgress);
    widget.task.done.then((bool success) {
      if (mounted) {
        _close(success);
      }
    });
  }

  void _close(bool result) {
    if (_closed) {
      return;
    }
    _closed = true;
    Navigator.of(context).pop(result);
  }

  void _onProgress() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    widget.task.progress.removeListener(_onProgress);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final double progress = widget.task.progress.value;
    final int total = widget.task.totalAyahs;
    final int done = (progress * total).round().clamp(0, total);
    return AlertDialog(
      key: const ValueKey<String>('mushaf-download-progress'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          LinearProgressIndicator(value: progress <= 0 ? null : progress),
          const SizedBox(height: 12),
          Text(widget.l10n.downloadProgressLabel(done, total)),
        ],
      ),
      actions: <Widget>[
        TextButton(
          key: const ValueKey<String>('mushaf-download-cancel'),
          onPressed: () {
            widget.task.cancel();
            _close(false);
          },
          child: Text(widget.l10n.downloadCancel),
        ),
      ],
    );
  }
}
