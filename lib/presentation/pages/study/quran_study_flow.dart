import 'dart:async';

import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';

import '../../../data/audio/qari_audio_service.dart';
import '../../../data/corpus/tajwid_catalog.dart';
import '../../../data/repositories/quran_corpus_repository.dart';
import '../../../data/repositories/quran_memorization_store.dart';
import '../../../data/repositories/study_repository_impl.dart';
import '../../../domain/entities/qflow_content.dart';
import '../../../domain/entities/settings_model.dart';
import '../../../domain/usecases/quran_global_memorized_review.dart';
import '../../../domain/usecases/quran_global_note_review.dart';
import '../../../domain/usecases/quran_memorized_navigation.dart';
import '../../../domain/usecases/quran_note_navigation.dart';
import '../../../domain/usecases/quran_note_review.dart';
import '../../../domain/usecases/quran_priority_navigation.dart';
import '../../../domain/usecases/quran_recall_exercise.dart';
import '../../../domain/usecases/quran_session_focus_summary.dart';
import '../../../domain/usecases/quran_session_memorized_summary.dart';
import '../../../domain/usecases/quran_session_position.dart';
import '../../../domain/usecases/quran_session_review_summary.dart';
import '../../../domain/usecases/quran_surah_memory_summary.dart';
import '../../../domain/usecases/quran_verse_badge.dart';
import '../../theme/qflow_semantic_colors.dart';
import '../../widgets/quran_study_widgets.dart';
import '../../widgets/study_flow_header.dart';

class QuranStudyFlow extends StatefulWidget {
  final Database? db;
  final SettingsModel settings;
  final StudyRepositoryImpl? repository;
  final QuranCorpusRepository? corpus;
  final List<StudyDeckEntry> studyDecks;
  final VoidCallback onBack;
  final VoidCallback onProgressChanged;

  /// Deep-link item lemah/deck lain: langsung membuka ayat ini sebagai sesi.
  final String? initialVerseId;

  /// Membuka ayat aktif di Deck Tajwid setelah evaluasi selesai.
  final ValueChanged<String>? onOpenTajwid;

  /// Service yang dapat diinjeksi test. Bila null, flow memiliki service sendiri.
  final QariAudioService? audioService;

  /// Store penanda yang dapat diinjeksi test. Bila null, memakai [db].
  final QuranMemorizationStore? memorization;

  const QuranStudyFlow({
    super.key,
    required this.db,
    required this.settings,
    required this.repository,
    this.corpus,
    required this.studyDecks,
    required this.onBack,
    required this.onProgressChanged,
    this.initialVerseId,
    this.onOpenTajwid,
    this.audioService,
    this.memorization,
  });

  @override
  State<QuranStudyFlow> createState() => _QuranStudyFlowState();
}

class _QuranStudyFlowState extends State<QuranStudyFlow> {
  final TextEditingController _deckName = TextEditingController(
    text: 'Murojaah Al-Fatihah & Juz 1',
  );
  late final QuranCorpusRepository _corpus;
  late final QariAudioService _qariAudio;
  late final QuranMemorizationStore _memorization;
  late final bool _ownsAudio;
  bool _tickerActive = true;
  int _juz = 1;
  String? _surah;
  int _fromAyah = 1;
  int _toAyah = 1;
  bool _randomOrder = false;
  bool _started = false;
  bool _finished = false;
  bool _showTajwid = true;
  bool _hideArabic = false;
  bool _peekArabic = false;
  bool _translationVisible = true;
  bool _translationPeek = false;
  QuranRecallMode _recallMode = QuranRecallMode.off;
  bool _recallRevealedAll = false;
  final Set<int> _recallRevealedWords = <int>{};
  bool _reviewOnly = false;
  bool _focusOnly = false;
  bool _focusSaving = false;
  Set<String> _sessionFocusIds = <String>{};
  Set<String> _selectionFocusIds = <String>{};
  Map<String, QuranMemoryStatus> _marks = <String, QuranMemoryStatus>{};
  Map<String, QuranMemoryStatus> _selectionMarks =
      <String, QuranMemoryStatus>{};
  Map<String, String> _selectionNotes = <String, String>{};
  Map<String, String> _notes = <String, String>{};
  QuranMemorySummary _memorySummary = const QuranMemorySummary();
  QuranMemoryMark? _latestMark;
  QuranVerse? _latestVerse;
  QuranLastPosition? _lastPosition;
  QuranVerse? _lastPositionVerse;
  String? _rememberedVerseId;
  final TextEditingController _noteController = TextEditingController();
  final ScrollController _sessionScroll = ScrollController();
  bool _noteSaving = false;
  bool _initializing = true;
  bool _loadingSelection = false;
  bool _starting = false;
  bool _scoring = false;
  bool _fullCorpus = false;
  String? _corpusWarning;
  int _loadToken = 0;
  int _overviewToken = 0;
  List<int> _juzOptions = const <int>[1];
  List<String> _surahs = <String>[];
  List<QuranVerse> _surahVerses = <QuranVerse>[];
  List<QuranVerse> _verses = <QuranVerse>[];
  int _index = 0;
  final List<int> _scores = <int>[];

  @override
  void initState() {
    super.initState();
    _corpus = widget.corpus ?? QuranCorpusRepository(db: widget.db);
    _memorization = widget.memorization ?? QuranMemorizationStore(widget.db);
    _translationVisible = widget.settings.showTranslation;
    _ownsAudio = widget.audioService == null;
    _qariAudio = widget.audioService ?? QariAudioService();
    _initializeCorpus();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final bool active = TickerMode.valuesOf(context).enabled;
    if (_tickerActive && !active) {
      unawaited(_qariAudio.stop());
    }
    _tickerActive = active;
  }

  @override
  void didUpdateWidget(covariant QuranStudyFlow oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Flow yang dibiarkan terbuka saat pengguna pindah tab tetap menerima
    // deep-link baru dari Home/Study hub. Tanpa ini state ayat lama bertahan
    // karena AnimatedSwitcher memakai kunci yang sama.
    final String next = widget.initialVerseId?.trim() ?? '';
    final String previous = oldWidget.initialVerseId?.trim() ?? '';
    if (next.isNotEmpty && next != previous) {
      unawaited(_openInitialVerse());
    }
  }

  Future<void> _initializeCorpus() async {
    await _corpus.initialize();
    final List<int> juzs = await _corpus.juzOptions();
    if (!mounted) {
      return;
    }
    if (juzs.isEmpty) {
      setState(() {
        _initializing = false;
        _corpusWarning = 'Korpus Quran tidak dapat dimuat.';
      });
      await _refreshMemoryOverview();
      return;
    }
    setState(() {
      _juz = juzs.first;
      _juzOptions = juzs;
      _fullCorpus = _corpus.hasFullCorpus;
      _corpusWarning = _corpus.error;
      _initializing = false;
    });
    // Ringkasan dan pilihan awal dimuat paralel agar setup tidak menunggu
    // dua rangkaian query SQLite secara berurutan. Korpus sudah diinisialisasi,
    // jadi id ayat penuh (mis. "2:255") dapat dipetakan ke tombol Lanjutkan.
    final Future<void> overview = _refreshMemoryOverview();
    final Future<void> selection = _loadJuz(_juz);
    // Deep-link tidak perlu menunggu daftar juz/surah selesai dimuat; setup
    // tetap dilanjutkan di belakang agar pengguna langsung masuk ke ayatnya.
    await _openInitialVerse();
    await selection;
    await overview;
  }

  /// Membuka satu ayat dari kartu item lemah/antar-deck tanpa memaksa
  /// pengguna memilih juz, surah, dan rentang lagi.
  Future<void> _openInitialVerse() async {
    final String? verseId = widget.initialVerseId;
    if (verseId == null) {
      return;
    }
    final QuranVerse? verse = await _corpus.verseById(verseId);
    if (!mounted || verse == null) {
      return;
    }
    final Map<String, QuranMemoryStatus> marks = await _memorization
        .statusesFor(<String>[verse.id]);
    final Set<String> focused = await _memorization.focusVerseIds(<String>[
      verse.id,
    ]);
    Map<String, String> notes = <String, String>{};
    try {
      notes = await _memorization.notesFor(<String>[verse.id]);
    } catch (_) {
      // Deep-link tetap berjalan tanpa catatan lama.
    }
    await _qariAudio.stop();
    if (!mounted) {
      return;
    }
    _deckName.text = verse.reference;
    setState(() {
      _verses = <QuranVerse>[verse];
      _marks = marks;
      _notes = notes;
      _sessionFocusIds = focused;
      _index = 0;
      _peekArabic = false;
      _translationPeek = false;
      _resetRecallState();
      _scores.clear();
      _finished = false;
      _scoring = false;
      _started = true;
    });
    _syncNoteController(verse);
    _resetSessionScroll();
  }

  /// Memuat pilihan juz secara commit-on-success.
  ///
  /// Pilihan lama tidak dikosongkan lebih dulu: bila query gagal (korpus
  /// sedang sibuk, DB error, data juz kosong), dropdown, chip, dan daftar ayat
  /// tetap menunjuk pilihan yang benar-benar termuat, bukan gabungan juz baru
  /// dengan ayat lama/sementara.
  Future<void> _loadJuz(int juz) async {
    final int token = ++_loadToken;
    setState(() => _loadingSelection = true);
    try {
      final List<String> surahs = await _corpus.surahsForJuz(juz);
      if (!mounted || token != _loadToken) {
        return;
      }
      if (surahs.isEmpty) {
        setState(() {
          _loadingSelection = false;
          _corpusWarning = 'Juz $juz tidak memiliki surah pada korpus aktif.';
        });
        return;
      }
      final String surah = surahs.first;
      final List<QuranVerse> verses = await _corpus.versesFor(
        juz: juz,
        surah: surah,
      );
      if (!mounted || token != _loadToken) {
        return;
      }
      setState(() {
        _juz = juz;
        _surahs = surahs;
        _surah = surah;
        _surahVerses = verses;
        _fromAyah = verses.isEmpty ? 1 : verses.first.ayah;
        _toAyah = verses.isEmpty ? 1 : verses.last.ayah;
        _selectionNotes = <String, String>{};
        // Peringatan kegagalan pilihan sebelumnya tidak boleh tertinggal
        // setelah pemuatan berikutnya berhasil.
        _corpusWarning = _corpus.error;
        _loadingSelection = false;
      });
      await _refreshSelectionMarks(verses, token: token);
    } catch (e) {
      if (mounted && token == _loadToken) {
        setState(() {
          _loadingSelection = false;
          _corpusWarning = 'Gagal memuat surah: $e';
        });
      }
    }
  }

  /// Penanda/fokus/catatan hanya boleh masuk bila permintaan pemuatan yang
  /// memicunya masih yang terbaru. Tanpa token, respons lambat surah lama bisa
  /// menimpa penanda surah yang baru dipilih (ayat tampak tidak bertanda).
  Future<void> _refreshSelectionMarks(
    List<QuranVerse> verses, {
    required int token,
  }) async {
    if (!_memorization.isAvailable) {
      return;
    }
    final Iterable<String> ids = verses.map((QuranVerse verse) => verse.id);
    final Map<String, QuranMemoryStatus> marks = await _memorization
        .statusesFor(ids);
    if (!mounted || token != _loadToken) {
      return;
    }
    final Set<String> focused = await _memorization.focusVerseIds(ids);
    if (!mounted || token != _loadToken) {
      return;
    }
    Map<String, String> notes = <String, String>{};
    try {
      notes = await _memorization.notesFor(ids);
    } catch (_) {
      // Metrik catatan bersifat pelengkap; status dan fokus tetap tampil.
    }
    if (!mounted || token != _loadToken) {
      return;
    }
    setState(() {
      _selectionMarks = marks;
      _selectionFocusIds = focused;
      _selectionNotes = notes;
    });
  }

  /// Memuat ringkasan seluruh perangkat + penanda terbaru untuk tombol
  /// "Lanjutkan". Aman dipanggil sebelum korpus selesai dimuat.
  Future<void> _refreshMemoryOverview() async {
    if (!_memorization.isAvailable) {
      return;
    }
    // Beberapa simpan catatan/fokus dapat selesai tidak berurutan. Hanya
    // permintaan terbaru yang boleh menimpa ringkasan agar angka tidak mundur.
    final int token = ++_overviewToken;
    try {
      final QuranMemorySummary summary = await _memorization.summary();
      final QuranMemoryMark? latest = await _memorization.latestMark();
      final QuranLastPosition? lastPosition = await _memorization
          .lastPosition();
      QuranVerse? latestVerse;
      if (latest != null) {
        latestVerse = await _corpus.verseById(latest.verseId);
      }
      QuranVerse? lastPositionVerse;
      if (lastPosition != null) {
        lastPositionVerse = await _corpus.verseById(lastPosition.verseId);
      }
      if (!mounted || token != _overviewToken) {
        return;
      }
      setState(() {
        _memorySummary = summary;
        _latestMark = latest;
        _latestVerse = latestVerse;
        _lastPosition = lastPosition;
        _lastPositionVerse = lastPositionVerse;
      });
    } catch (_) {
      // Ringkasan bersifat pelengkap; kegagalan baca tidak boleh memblokir
      // setup atau sesi. Status tetap dicoba saat sesi dimulai.
    }
  }

  /// Sama seperti [_loadJuz]: surah baru baru dipasang setelah ayatnya benar-
  /// benar termuat, sehingga kegagalan tidak menyisakan pilihan setengah jadi
  /// yang tidak dapat diulang dari dropdown (nilai yang sama tidak memicu
  /// `onChanged` lagi).
  Future<void> _loadSurah(String surah) async {
    final int token = ++_loadToken;
    setState(() => _loadingSelection = true);
    try {
      final List<QuranVerse> verses = await _corpus.versesFor(
        juz: _juz,
        surah: surah,
      );
      if (!mounted || token != _loadToken) {
        return;
      }
      setState(() {
        _surah = surah;
        _surahVerses = verses;
        _fromAyah = verses.isEmpty ? 1 : verses.first.ayah;
        _toAyah = verses.isEmpty ? 1 : verses.last.ayah;
        _selectionNotes = <String, String>{};
        _corpusWarning = _corpus.error;
        _loadingSelection = false;
      });
      await _refreshSelectionMarks(verses, token: token);
    } catch (e) {
      if (mounted && token == _loadToken) {
        setState(() {
          _loadingSelection = false;
          _corpusWarning = 'Gagal memuat ayat: $e';
        });
      }
    }
  }

  @override
  void dispose() {
    _deckName.dispose();
    _noteController.dispose();
    _sessionScroll.dispose();
    if (_ownsAudio) {
      _qariAudio.dispose();
    } else {
      // Service milik pemanggil tidak boleh di-dispose, tetapi handoff/tutup
      // flow tetap harus menghentikan murottal yang sedang berjalan.
      unawaited(_qariAudio.stop());
    }
    super.dispose();
  }

  void _selectJuz(int juz) {
    if (_loadingSelection) {
      return;
    }
    _loadJuz(juz);
  }

  void _selectSurah(String surah) {
    if (_loadingSelection) {
      return;
    }
    _loadSurah(surah);
  }

  Future<void> _start() async {
    final String? surah = _surah;
    if (surah == null || _starting) {
      return;
    }
    setState(() => _starting = true);
    try {
      final List<QuranVerse> verses = await _corpus.versesFor(
        juz: _juz,
        surah: surah,
        fromAyah: _fromAyah,
        toAyah: _toAyah,
      );
      if (!mounted) {
        return;
      }
      if (verses.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Rentang ayat tidak memiliki isi.')),
        );
        return;
      }
      final Iterable<String> sessionIds = verses.map(
        (QuranVerse verse) => verse.id,
      );
      final Map<String, QuranMemoryStatus> marks = await _memorization
          .statusesFor(sessionIds);
      final Set<String> focused = await _memorization.focusVerseIds(sessionIds);
      Map<String, String> notes = <String, String>{};
      try {
        notes = await _memorization.notesFor(sessionIds);
      } catch (_) {
        // Catatan bersifat pelengkap; sesi tetap berjalan tanpa catatan lama.
      }
      if (!mounted) {
        return;
      }
      List<QuranVerse> sessionVerses = verses;
      if (_reviewOnly) {
        sessionVerses = sessionVerses
            .where(
              (QuranVerse verse) =>
                  marks[verse.id] == QuranMemoryStatus.needsReview,
            )
            .toList();
      }
      if (_focusOnly) {
        sessionVerses = sessionVerses
            .where((QuranVerse verse) => focused.contains(verse.id))
            .toList();
      }
      if (sessionVerses.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _focusOnly
                  ? 'Belum ada ayat penting pada rentang ini. Tandai ayat '
                        'lewat ikon penanda di sesi.'
                  : 'Belum ada ayat bertanda perlu diulang pada rentang ini.',
            ),
          ),
        );
        return;
      }
      if (_randomOrder) {
        sessionVerses.shuffle();
      }
      await _qariAudio.stop();
      if (!mounted) {
        return;
      }
      setState(() {
        _verses = sessionVerses;
        _marks = marks;
        _notes = notes;
        _sessionFocusIds = focused;
        _index = 0;
        _peekArabic = false;
        _translationPeek = false;
        _resetRecallState();
        _scores.clear();
        _finished = false;
        _scoring = false;
        _started = true;
      });
      _syncNoteController(sessionVerses.first);
      _resetSessionScroll();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Gagal memuat ayat: $e')));
      }
    } finally {
      if (mounted) {
        setState(() => _starting = false);
      }
    }
  }

  Future<void> _startDeck(StudyDeckEntry deck) async {
    try {
      final QuranVerse? verse = await _corpus.verseById(deck.verseId);
      if (!mounted) {
        return;
      }
      if (verse == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Ayat deck tidak ditemukan di korpus.')),
        );
        return;
      }
      _deckName.text = deck.name;
      final Map<String, QuranMemoryStatus> marks = await _memorization
          .statusesFor(<String>[verse.id]);
      final Set<String> focused = await _memorization.focusVerseIds(<String>[
        verse.id,
      ]);
      Map<String, String> notes = <String, String>{};
      try {
        notes = await _memorization.notesFor(<String>[verse.id]);
      } catch (_) {
        // Abaikan; deck tetap terbuka.
      }
      await _qariAudio.stop();
      if (!mounted) {
        return;
      }
      setState(() {
        _verses = <QuranVerse>[verse];
        _marks = marks;
        _notes = notes;
        _sessionFocusIds = focused;
        _index = 0;
        _peekArabic = false;
        _translationPeek = false;
        _resetRecallState();
        _scores.clear();
        _finished = false;
        _scoring = false;
        _started = true;
      });
      _syncNoteController(verse);
      _resetSessionScroll();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Gagal membuka deck: $e')));
      }
    }
  }

  Future<void> _score(int score) async {
    if (_scoring) {
      return;
    }
    setState(() => _scoring = true);
    try {
      final QuranVerse verse = _verses[_index];
      await _qariAudio.stop();
      _scores.add(score);
      try {
        await widget.repository?.recordSession(
          kind: 'quran',
          contentKey: verse.id,
          title: verse.reference,
          score: score,
          juz: verse.juz,
          surah: verse.surah,
          ayah: verse.ayah,
        );
        widget.onProgressChanged();
      } catch (e) {
        if (!mounted) {
          return;
        }
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Gagal menyimpan progres: $e')));
      }
      final QuranMemoryStatus memoryStatus = score == 3
          ? QuranMemoryStatus.memorized
          : QuranMemoryStatus.needsReview;
      try {
        await _memorization.setStatus(verse.id, memoryStatus);
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Status hafalan tidak tersimpan: $e')),
          );
        }
      }
      if (!mounted) {
        return;
      }
      _marks[verse.id] = memoryStatus;
      setState(() {
        _resetRecallState();
        _translationPeek = false;
        if (_index >= _verses.length - 1) {
          _finished = true;
        } else {
          _index++;
          _syncNoteController(_verses[_index]);
        }
      });
      unawaited(_refreshMemoryOverview());
    } finally {
      if (mounted) {
        setState(() => _scoring = false);
      }
    }
  }

  /// Melompat ke ayat berikutnya yang perlu diulang/bertanda fokus tanpa
  /// mengevaluasi ayat saat ini. Urutan sesi tidak berubah.
  void _jumpToNextPriority(QuranPriorityJump target) {
    if (target.index <= _index || target.index >= _verses.length) {
      return;
    }
    unawaited(_qariAudio.stop());
    setState(() {
      _index = target.index;
      _peekArabic = false;
      _translationPeek = false;
      _resetRecallState();
      _syncNoteController(_verses[_index]);
    });
    _resetSessionScroll();
  }

  /// Kembali ke ayat prioritas pertama yang sudah dilewati tanpa mengevaluasi
  /// ayat mana pun. Audio dan state intipan/recall ikut direset.
  void _jumpToFirstPriority(QuranPriorityJump target) {
    if (target.index >= _index || target.index >= _verses.length) {
      return;
    }
    unawaited(_qariAudio.stop());
    setState(() {
      _index = target.index;
      _peekArabic = false;
      _translationPeek = false;
      _resetRecallState();
      _syncNoteController(_verses[_index]);
    });
    _resetSessionScroll();
  }

  /// Melompat khusus ke ayat perlu diulang berikutnya, tanpa mengevaluasi
  /// ayat yang dilewati. Ayat fokus tanpa status review tidak menjadi target.
  void _jumpToNextReview(QuranPriorityJump target) {
    if (target.index <= _index || target.index >= _verses.length) {
      return;
    }
    unawaited(_qariAudio.stop());
    setState(() {
      _index = target.index;
      _peekArabic = false;
      _translationPeek = false;
      _resetRecallState();
      _syncNoteController(_verses[_index]);
    });
    _resetSessionScroll();
  }

  /// Melompat khusus ke ayat fokus berikutnya, tanpa mengevaluasi ayat yang
  /// dilewati. Berguna saat prioritas terdekat hanya perlu diulang.
  void _jumpToNextFocus(QuranPriorityJump target) {
    if (target.index <= _index || target.index >= _verses.length) {
      return;
    }
    unawaited(_qariAudio.stop());
    setState(() {
      _index = target.index;
      _peekArabic = false;
      _translationPeek = false;
      _resetRecallState();
      _syncNoteController(_verses[_index]);
    });
    _resetSessionScroll();
  }

  /// Kembali ke ayat Terhafal pertama yang sudah dilewati tanpa mengevaluasi
  /// ayat mana pun. Audio dan state intipan/recall ikut direset.
  void _jumpToFirstMemorized(QuranMemorizedJump target) {
    if (target.index >= _index || target.index >= _verses.length) {
      return;
    }
    unawaited(_qariAudio.stop());
    setState(() {
      _index = target.index;
      _peekArabic = false;
      _translationPeek = false;
      _resetRecallState();
      _syncNoteController(_verses[_index]);
    });
    _resetSessionScroll();
  }

  /// Melompat khusus ke ayat Terhafal berikutnya tanpa mengevaluasi ayat yang
  /// dilewati. Audio dihentikan dan seluruh state intipan/recall direset.
  void _jumpToNextMemorized(QuranMemorizedJump target) {
    if (target.index <= _index || target.index >= _verses.length) {
      return;
    }
    unawaited(_qariAudio.stop());
    setState(() {
      _index = target.index;
      _peekArabic = false;
      _translationPeek = false;
      _resetRecallState();
      _syncNoteController(_verses[_index]);
    });
    _resetSessionScroll();
  }

  /// Kembali ke ayat bercatatan pertama yang sudah dilewati tanpa mengevaluasi
  /// ayat mana pun. Audio dan state intipan/recall ikut direset.
  void _jumpToFirstNote(QuranNoteJump target) {
    if (target.index >= _index || target.index >= _verses.length) {
      return;
    }
    unawaited(_qariAudio.stop());
    setState(() {
      _index = target.index;
      _peekArabic = false;
      _translationPeek = false;
      _resetRecallState();
      _syncNoteController(_verses[_index]);
    });
    _resetSessionScroll();
  }

  /// Melompat ke ayat bercatatan berikutnya tanpa mengevaluasi ayat yang
  /// dilewati. Audio dihentikan dan seluruh state intipan/recall direset.
  void _jumpToNextNote(QuranNoteJump target) {
    if (target.index <= _index || target.index >= _verses.length) {
      return;
    }
    unawaited(_qariAudio.stop());
    setState(() {
      _index = target.index;
      _peekArabic = false;
      _translationPeek = false;
      _resetRecallState();
      _syncNoteController(_verses[_index]);
    });
    _resetSessionScroll();
  }

  /// Kembali ke ayat pertama tanpa menghapus skor sesi. Semua state yang
  /// bergantung pada ayat aktif direset agar tidak bocor ke ayat awal.
  void _returnToSessionStart() {
    if (_index <= 0) {
      return;
    }
    unawaited(_qariAudio.stop());
    setState(() {
      _index = 0;
      _peekArabic = false;
      _translationPeek = false;
      _resetRecallState();
      _syncNoteController(_verses.first);
    });
    _resetSessionScroll();
  }

  void _syncNoteController(QuranVerse verse) {
    _noteController.text = _notes[verse.id] ?? '';
  }

  /// State intipan selalu lokal untuk ayat aktif. Jangan dipanggil di luar
  /// setState saat sedang membangun sesi baru.
  void _resetRecallState() {
    _recallRevealedAll = false;
    _recallRevealedWords.clear();
  }

  /// Perpindahan mode latihan selalu kembali ke keadaan tersembunyi. Intipan
  /// Arab/terjemahan dan kata yang sudah dibuka berasal dari mode sebelumnya,
  /// sehingga tidak boleh terbawa dan membocorkan jawaban mode baru.
  void _setRecallMode(QuranRecallMode mode) {
    if (_recallMode == mode) {
      return;
    }
    setState(() {
      _recallMode = mode;
      _peekArabic = false;
      _translationPeek = false;
      _resetRecallState();
    });
  }

  void _cycleRecallMode() {
    final QuranRecallMode next = switch (_recallMode) {
      QuranRecallMode.off => QuranRecallMode.partial,
      QuranRecallMode.partial => QuranRecallMode.continuation,
      QuranRecallMode.continuation => QuranRecallMode.off,
    };
    _setRecallMode(next);
  }

  void _revealRecallWord(int index) {
    setState(() => _recallRevealedWords.add(index));
  }

  void _revealAllRecall() {
    setState(() => _recallRevealedAll = true);
  }

  void _resetRecallReveal() {
    setState(_resetRecallState);
  }

  /// Sesi selalu dimulai dari ayat pertama. Setup bisa jadi panjang (mis.
  /// surah 286 ayat), sehingga tanpa ini posisi scroll ikut terbawa dan ayat
  /// pertama (beserta kontrol Mode Hafalan) tidak terlihat.
  void _resetSessionScroll() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _sessionScroll.hasClients) {
        _sessionScroll.jumpTo(0);
      }
    });
  }

  /// Membuka ayat dari penanda terakhir tanpa harus memilih juz/surah lagi.
  ///
  /// Prioritas diberikan ke posisi terakhir yang benar-benar dibuka (bisa
  /// jadi ayat yang belum dievaluasi); penanda evaluasi terakhir menjadi
  /// cadangan agar data lama tetap dapat dilanjutkan.
  Future<void> _continueLast() async {
    final QuranVerse? verse = _lastPositionVerse ?? _latestVerse;
    if (verse == null) {
      return;
    }
    Map<String, String> notes = <String, String>{};
    Map<String, QuranMemoryStatus> marks = <String, QuranMemoryStatus>{};
    try {
      notes = await _memorization.notesFor(<String>[verse.id]);
      marks = await _memorization.statusesFor(<String>[verse.id]);
    } catch (_) {
      // Lanjut tetap berjalan tanpa catatan/status lama.
    }
    final QuranMemoryStatus? fallbackStatus = _latestMark?.verseId == verse.id
        ? _latestMark!.status
        : null;
    await _qariAudio.stop();
    if (!mounted) {
      return;
    }
    _deckName.text =
        (_lastPosition != null &&
            _lastPosition!.verseId == verse.id &&
            _lastPosition!.label.isNotEmpty)
        ? _lastPosition!.label
        : verse.reference;
    setState(() {
      _verses = <QuranVerse>[verse];
      _marks = <String, QuranMemoryStatus>{
        verse.id: ?(marks[verse.id] ?? fallbackStatus),
      };
      _notes = notes;
      _index = 0;
      _peekArabic = false;
      _translationPeek = false;
      _resetRecallState();
      _scores.clear();
      _finished = false;
      _scoring = false;
      _started = true;
    });
    _syncNoteController(verse);
    _resetSessionScroll();
    _rememberActiveVerse();
  }

  /// Menyimpan posisi ayat yang sedang terbuka. Dipanggil dari build sesi;
  /// penulisan hanya terjadi saat id berubah sehingga lompatan beruntun tidak
  /// menulis DB berulang untuk ayat yang sama. Tidak ada `setState` di sini.
  void _rememberActiveVerse() {
    if (!_started || _finished || _verses.isEmpty) {
      return;
    }
    final QuranVerse verse = _verses[_index];
    if (_rememberedVerseId == verse.id) {
      return;
    }
    _rememberedVerseId = verse.id;
    // Fire-and-forget: kegagalan/penutupan DB tidak boleh menjatuhkan sesi.
    unawaited(_saveLastPositionSafely(verse.id));
  }

  Future<void> _saveLastPositionSafely(String verseId) async {
    try {
      await _memorization.saveLastPosition(verseId, label: _deckName.text);
    } catch (_) {
      // Posisi terakhir bersifat kenyamanan; evaluasi utama tetap tersimpan.
    }
  }

  /// Langsung memulai sesi berisi ayat yang bertanda perlu diulang pada surah
  /// yang sedang dipilih, tanpa perlu menyalakan switch terlebih dahulu.
  Future<void> _startReviewQuick() async {
    setState(() {
      _reviewOnly = true;
      _focusOnly = false;
    });
    await _start();
  }

  /// Memulai sesi hanya dari ayat bertanda penting pada surah aktif.
  Future<void> _startFocusQuick() async {
    setState(() {
      _focusOnly = true;
      _reviewOnly = false;
    });
    await _start();
  }

  /// Memulai murojaah hanya ayat Terhafal pada surah aktif.
  ///
  /// Memakai penanda dan ayat yang sudah dimuat di setup, sehingga tidak ada
  /// query baru. Ayat unik diurutkan kanonik naik dan sesi selalu dimulai dari
  /// awal dengan audio, intipan, recall, skor, serta status selesai direset.
  Future<void> _startMemorizedQuick() async {
    if (_starting || _loadingSelection) {
      return;
    }
    final String? surah = _surah;
    if (surah == null) {
      return;
    }
    final List<QuranVerse> memorized = selectMemorizedSurahVerses(
      verses: _surahVerses,
      marks: _selectionMarks,
    );
    if (memorized.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Belum ada ayat terhafal pada surah ini.'),
        ),
      );
      return;
    }
    await _qariAudio.stop();
    if (!mounted) {
      return;
    }
    _deckName.text = 'Murojaah ${memorized.length} ayat terhafal · $surah';
    setState(() {
      _verses = memorized;
      _marks = Map<String, QuranMemoryStatus>.of(_selectionMarks);
      _notes = Map<String, String>.of(_selectionNotes);
      _sessionFocusIds = Set<String>.of(_selectionFocusIds);
      _reviewOnly = false;
      _focusOnly = false;
      _index = 0;
      _peekArabic = false;
      _translationPeek = false;
      _resetRecallState();
      _scores.clear();
      _finished = false;
      _scoring = false;
      _started = true;
    });
    _syncNoteController(memorized.first);
    _resetSessionScroll();
  }

  /// Lompat langsung ke seluruh ayat bercatatan pada surah aktif.
  ///
  /// Catatan dimuat ulang agar ayat yang baru disimpan tidak tertinggal. Sesi
  /// selalu memakai urutan ayat kanonik, menghentikan audio Qari, dan mereset
  /// intipan/recall sebelum ayat pertama ditampilkan.
  Future<void> _startNotesQuick() async {
    final String? surah = _surah;
    if (surah == null || _starting) {
      return;
    }
    setState(() => _starting = true);
    try {
      final List<QuranVerse> verses = await _corpus.versesFor(
        juz: _juz,
        surah: surah,
      );
      if (!mounted) {
        return;
      }
      Map<String, String> notes = <String, String>{};
      try {
        notes = await _memorization.notesFor(
          verses.map((QuranVerse verse) => verse.id),
        );
      } catch (_) {
        // Pesan di bawah menjelaskan bahwa catatan tidak dapat dimuat.
      }
      final QuranNoteReviewFocus? focus = QuranNoteReviewFocus.from(
        verses: verses,
        notes: notes,
      );
      if (focus == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Belum ada ayat bercatatan pada surah ini.'),
            ),
          );
        }
        return;
      }
      final Iterable<String> sessionIds = focus.verses.map(
        (QuranVerse verse) => verse.id,
      );
      final Map<String, QuranMemoryStatus> marks = await _memorization
          .statusesFor(sessionIds);
      final Set<String> focused = await _memorization.focusVerseIds(sessionIds);
      await _qariAudio.stop();
      if (!mounted) {
        return;
      }
      _deckName.text = 'Murojaah ${focus.verses.length} ayat bercatatan';
      setState(() {
        _verses = focus.verses;
        _marks = marks;
        _notes = focus.notes;
        _sessionFocusIds = focused;
        _reviewOnly = false;
        _focusOnly = false;
        _index = 0;
        _peekArabic = false;
        _translationPeek = false;
        _resetRecallState();
        _scores.clear();
        _finished = false;
        _scoring = false;
        _started = true;
      });
      _syncNoteController(focus.verses.first);
      _resetSessionScroll();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memuat ayat bercatatan: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _starting = false);
      }
    }
  }

  /// Memuat seluruh catatan lintas korpus, lalu memurojaah ayat-ayatnya dalam
  /// urutan kanonik surah/ayat. Id yang tidak ditemukan di korpus dilewati dan
  /// dilaporkan tanpa menggagalkan sesi.
  Future<void> _startGlobalNotes() async {
    if (_starting) {
      return;
    }
    setState(() => _starting = true);
    try {
      final List<String> ids = await _memorization.allNoteVerseIds();
      if (ids.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Belum ada catatan ayat pada perangkat ini.'),
            ),
          );
        }
        return;
      }
      final List<QuranVerse> loaded = await _corpus.versesByIds(ids);
      if (loaded.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Ayat bercatatan tidak ditemukan di korpus.'),
            ),
          );
        }
        return;
      }
      Map<String, String> notes = <String, String>{};
      try {
        notes = await _memorization.notesFor(ids);
      } catch (_) {
        // Pesan di bawah menjelaskan bahwa catatan tidak dapat dimuat.
      }
      final QuranGlobalNoteReview? focus = QuranGlobalNoteReview.from(
        verseIds: ids,
        loadedVerses: loaded,
        notes: notes,
      );
      if (focus == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Catatan ayat tidak dapat dimuat untuk sesi ini.'),
            ),
          );
        }
        return;
      }
      final Iterable<String> sessionIds = focus.verses.map(
        (QuranVerse verse) => verse.id,
      );
      final Map<String, QuranMemoryStatus> marks = await _memorization
          .statusesFor(sessionIds);
      final Set<String> focused = await _memorization.focusVerseIds(sessionIds);
      await _qariAudio.stop();
      if (!mounted) {
        return;
      }
      _deckName.text =
          'Murojaah ${focus.verses.length} ayat bercatatan lintas surah';
      setState(() {
        _verses = focus.verses;
        _marks = marks;
        _notes = focus.notes;
        _sessionFocusIds = focused;
        _reviewOnly = false;
        _focusOnly = false;
        _index = 0;
        _peekArabic = false;
        _translationPeek = false;
        _resetRecallState();
        _scores.clear();
        _finished = false;
        _scoring = false;
        _started = true;
      });
      _syncNoteController(focus.verses.first);
      _resetSessionScroll();
      if (focus.missing > 0 && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${focus.missing} catatan tidak ditemukan di korpus dan '
              'dilewati.',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memuat catatan lintas surah: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _starting = false);
      }
    }
  }

  /// Memutar seluruh ayat bertanda penting lintas surah/korpus, terurut
  /// kanonik. Penanda yang tidak lagi ada di korpus dilewati dengan aman.
  Future<void> _startGlobalFocus() async {
    if (_starting) {
      return;
    }
    setState(() => _starting = true);
    try {
      final List<String> ids = await _memorization.allFocusVerseIds();
      if (ids.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Belum ada ayat bertanda penting pada perangkat ini.',
              ),
            ),
          );
        }
        return;
      }
      final List<QuranVerse> loaded = await _corpus.versesByIds(ids);
      if (!mounted) {
        return;
      }
      final List<QuranVerse> verses = loaded.toList(growable: false)
        ..sort(_compareVerses);
      if (verses.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Ayat penting tidak ditemukan di korpus.'),
          ),
        );
        return;
      }
      final int missing = ids.length - verses.length;
      final Iterable<String> sessionIds = verses.map(
        (QuranVerse verse) => verse.id,
      );
      final Map<String, QuranMemoryStatus> marks = await _memorization
          .statusesFor(sessionIds);
      final Set<String> focused = await _memorization.focusVerseIds(sessionIds);
      Map<String, String> notes = <String, String>{};
      try {
        notes = await _memorization.notesFor(sessionIds);
      } catch (_) {
        // Catatan bersifat pelengkap; murojaah fokus tetap berjalan.
      }
      await _qariAudio.stop();
      if (!mounted) {
        return;
      }
      _deckName.text = 'Murojaah ${verses.length} ayat penting lintas surah';
      setState(() {
        _verses = verses;
        _marks = marks;
        _notes = notes;
        _sessionFocusIds = focused;
        _focusOnly = false;
        _reviewOnly = false;
        _index = 0;
        _peekArabic = false;
        _translationPeek = false;
        _resetRecallState();
        _scores.clear();
        _finished = false;
        _scoring = false;
        _started = true;
      });
      _syncNoteController(verses.first);
      _resetSessionScroll();
      if (missing > 0 && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '$missing ayat penting tidak ditemukan di korpus dan dilewati.',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memuat murojaah fokus: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _starting = false);
      }
    }
  }

  /// Murojaah seluruh ayat berstatus perlu diulang lintas surah/korpus.
  Future<void> _startGlobalReview() async {
    if (_starting) {
      return;
    }
    setState(() => _starting = true);
    try {
      final List<String> ids = await _memorization.needsReviewVerseIds();
      if (ids.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Belum ada ayat bertanda perlu diulang.'),
            ),
          );
        }
        return;
      }
      final List<QuranVerse> loaded = await _corpus.versesByIds(ids);
      if (!mounted) {
        return;
      }
      final List<QuranVerse> verses = loaded.toList(growable: false)
        ..sort(_compareVerses);
      if (verses.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Ayat perlu diulang tidak ditemukan di korpus.'),
          ),
        );
        return;
      }
      final Iterable<String> sessionIds = verses.map(
        (QuranVerse verse) => verse.id,
      );
      final Map<String, QuranMemoryStatus> marks = await _memorization
          .statusesFor(sessionIds);
      final Set<String> focused = await _memorization.focusVerseIds(sessionIds);
      Map<String, String> notes = <String, String>{};
      try {
        notes = await _memorization.notesFor(sessionIds);
      } catch (_) {
        // Catatan bersifat pelengkap; murojaah tetap berjalan.
      }
      await _qariAudio.stop();
      if (!mounted) {
        return;
      }
      _deckName.text = 'Murojaah ${verses.length} ayat perlu diulang';
      setState(() {
        _verses = verses;
        _marks = marks;
        _notes = notes;
        _sessionFocusIds = focused;
        _index = 0;
        _peekArabic = false;
        _translationPeek = false;
        _resetRecallState();
        _scores.clear();
        _finished = false;
        _scoring = false;
        _started = true;
      });
      _syncNoteController(verses.first);
      _resetSessionScroll();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memuat murojaah lintas surah: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _starting = false);
      }
    }
  }

  /// Murojaah seluruh ayat berstatus terhafal lintas surah/korpus.
  ///
  /// Id dimuat dari penyimpanan lokal, lalu dipetakan ke korpus. Id lama yang
  /// tidak ditemukan dilewati dengan aman dan dilaporkan tanpa menggagalkan
  /// sesi. Audio, intipan, recall, skor, dan status selesai selalu direset.
  Future<void> _startGlobalMemorized() async {
    if (_starting) {
      return;
    }
    setState(() => _starting = true);
    try {
      final List<String> ids = await _memorization.memorizedVerseIds();
      if (ids.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Belum ada ayat terhafal pada perangkat ini.'),
            ),
          );
        }
        return;
      }
      final List<QuranVerse> loaded = await _corpus.versesByIds(ids);
      if (!mounted) {
        return;
      }
      final QuranGlobalMemorizedReview? focus = QuranGlobalMemorizedReview.from(
        verseIds: ids,
        loadedVerses: loaded,
      );
      if (focus == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Ayat terhafal tidak ditemukan di korpus.'),
          ),
        );
        return;
      }
      final Iterable<String> sessionIds = focus.verses.map(
        (QuranVerse verse) => verse.id,
      );
      final Map<String, QuranMemoryStatus> marks = await _memorization
          .statusesFor(sessionIds);
      final Set<String> focused = await _memorization.focusVerseIds(sessionIds);
      Map<String, String> notes = <String, String>{};
      try {
        notes = await _memorization.notesFor(sessionIds);
      } catch (_) {
        // Catatan bersifat pelengkap; murojaah tetap berjalan.
      }
      await _qariAudio.stop();
      if (!mounted) {
        return;
      }
      _deckName.text =
          'Murojaah ${focus.verses.length} ayat terhafal lintas surah';
      setState(() {
        _verses = focus.verses;
        _marks = marks;
        _notes = notes;
        _sessionFocusIds = focused;
        _reviewOnly = false;
        _focusOnly = false;
        _index = 0;
        _peekArabic = false;
        _translationPeek = false;
        _resetRecallState();
        _scores.clear();
        _finished = false;
        _scoring = false;
        _started = true;
      });
      _syncNoteController(focus.verses.first);
      _resetSessionScroll();
      if (focus.missing > 0 && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${focus.missing} ayat terhafal tidak ditemukan di korpus dan '
              'dilewati.',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memuat murojaah terhafal: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _starting = false);
      }
    }
  }

  static int _compareVerses(QuranVerse a, QuranVerse b) {
    final int bySurah = (a.surahNumber ?? 9999).compareTo(
      b.surahNumber ?? 9999,
    );
    if (bySurah != 0) {
      return bySurah;
    }
    final int byName = a.surah.compareTo(b.surah);
    if (byName != 0) {
      return byName;
    }
    return a.ayah.compareTo(b.ayah);
  }

  /// Mengulang kumpulan ayat tertentu (mis. hanya yang perlu diulang) tanpa
  /// memuat ulang korpus atau menanyakan rentang lagi.
  void _restartWith(List<QuranVerse> verses) {
    if (verses.isEmpty) {
      return;
    }
    unawaited(_qariAudio.stop());
    final Set<String> ids = verses.map((QuranVerse verse) => verse.id).toSet();
    setState(() {
      _verses = verses;
      _sessionFocusIds = _sessionFocusIds.intersection(ids);
      _index = 0;
      _peekArabic = false;
      _translationPeek = false;
      _resetRecallState();
      _scores.clear();
      _finished = false;
      _scoring = false;
      _started = true;
    });
    _syncNoteController(verses.first);
    _resetSessionScroll();
  }

  Future<void> _toggleFocus(QuranVerse verse) async {
    if (_focusSaving || !_memorization.isAvailable) {
      return;
    }
    final bool focused = !_sessionFocusIds.contains(verse.id);
    setState(() => _focusSaving = true);
    try {
      await _memorization.setFocused(verse.id, focused);
      if (!mounted) {
        return;
      }
      setState(() {
        if (focused) {
          // Sesi bisa diganti saat penyimpanan berjalan; penanda ayat lama
          // tidak boleh bocor ke daftar fokus sesi yang baru.
          if (_verses.any((QuranVerse item) => item.id == verse.id)) {
            _sessionFocusIds.add(verse.id);
          }
          if (_surahVerses.any((QuranVerse item) => item.id == verse.id)) {
            _selectionFocusIds.add(verse.id);
          }
        } else {
          _sessionFocusIds.remove(verse.id);
          _selectionFocusIds.remove(verse.id);
        }
      });
      unawaited(_refreshMemoryOverview());
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            focused
                ? 'Ayat ditandai penting untuk murojaah cepat.'
                : 'Penanda ayat penting dihapus.',
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Penanda ayat tidak tersimpan: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _focusSaving = false);
      }
    }
  }

  Future<void> _saveNote(QuranVerse verse) async {
    if (_noteSaving || !_memorization.isAvailable) {
      return;
    }
    setState(() => _noteSaving = true);
    try {
      final String text = _noteController.text.trim();
      await _memorization.setNote(verse.id, text);
      if (!mounted) {
        return;
      }
      setState(() {
        if (text.isEmpty) {
          _notes.remove(verse.id);
        } else if (_verses.any((QuranVerse item) => item.id == verse.id)) {
          // Catatan tersimpan tetap di DB; peta lokal sesi baru tidak diisi
          // entri ayat dari sesi lama.
          _notes[verse.id] = text;
        }
      });
      unawaited(_refreshMemoryOverview());
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            text.isEmpty
                ? 'Catatan ayat dihapus dari perangkat.'
                : 'Catatan tersimpan di perangkat.',
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Catatan tidak tersimpan: $e')));
      }
    } finally {
      if (mounted) {
        setState(() => _noteSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return _started ? _buildSession() : _buildSetup();
  }

  Widget _buildSetup() {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final int reviewCount = _selectionMarks.values
        .where(
          (QuranMemoryStatus status) => status == QuranMemoryStatus.needsReview,
        )
        .length;
    final int focusCount = _selectionFocusIds.length;
    final QuranSurahMemorySummary? surahSummary = _surah == null
        ? null
        : QuranSurahMemorySummary.from(
            surah: _surah!,
            verses: _surahVerses,
            marks: _selectionMarks,
            focusedIds: _selectionFocusIds,
            notes: _selectionNotes,
          );
    if (_initializing) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: <Widget>[
          StudyFlowHeader(
            eyebrow: 'DECK QURAN',
            title: 'Setup & Sesi Hafalan',
            onBack: widget.onBack,
          ),
          const SizedBox(height: 60),
          const Center(child: CircularProgressIndicator()),
          const SizedBox(height: 14),
          Text(
            'Menyiapkan korpus 114 surah…',
            textAlign: TextAlign.center,
            style: TextStyle(color: scheme.onSurfaceVariant),
          ),
        ],
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: <Widget>[
        StudyFlowHeader(
          eyebrow: 'DECK QURAN',
          title: 'Setup & Sesi Hafalan',
          onBack: widget.onBack,
        ),
        if (_corpusWarning != null) ...<Widget>[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: scheme.errorContainer,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              _fullCorpus
                  ? _corpusWarning!
                  : 'Korpus penuh belum termuat; memakai sampel. '
                        '${_corpusWarning!}',
              style: TextStyle(
                fontSize: 11.5,
                height: 1.4,
                color: scheme.onErrorContainer,
              ),
            ),
          ),
        ],
        if (_memorization.isAvailable) ...<Widget>[
          const SizedBox(height: 14),
          _buildMemoryOverview(scheme, reviewCount, focusCount),
          if (surahSummary != null && _surahVerses.isNotEmpty) ...<Widget>[
            const SizedBox(height: 10),
            _buildSurahSummary(scheme, surahSummary),
          ],
        ],
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  'Nama Deck Hafalan',
                  style: Theme.of(context).textTheme.labelMedium,
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _deckName,
                  decoration: const InputDecoration(
                    hintText: 'Murojaah Al-Fatihah & Juz 1',
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Pilih Juz',
                  style: Theme.of(context).textTheme.labelMedium,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: <Widget>[
                    for (final int juz in _juzOptions)
                      ChoiceChip(
                        label: Text('Juz $juz'),
                        selected: _juz == juz,
                        onSelected: _loadingSelection || _starting
                            ? null
                            : (_) => _selectJuz(juz),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  'Pilih Surah',
                  style: Theme.of(context).textTheme.labelMedium,
                ),
                const SizedBox(height: 6),
                DropdownButtonFormField<String>(
                  key: ValueKey<String>(
                    'surah-$_juz-${_surah ?? 'loading'}-${_surahs.length}',
                  ),
                  initialValue: _surah,
                  isExpanded: true,
                  items: <DropdownMenuItem<String>>[
                    for (final String surah in _surahs)
                      DropdownMenuItem<String>(
                        value: surah,
                        child: Text(
                          surah,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: _loadingSelection || _starting
                      ? null
                      : (String? value) {
                          if (value != null) {
                            _selectSurah(value);
                          }
                        },
                ),
                if (_loadingSelection) ...<Widget>[
                  const SizedBox(height: 8),
                  const LinearProgressIndicator(minHeight: 2),
                ],
                if (!_loadingSelection && _surahVerses.isEmpty) ...<Widget>[
                  const SizedBox(height: 10),
                  Text(
                    'Tidak ada ayat untuk pilihan ini.',
                    style: TextStyle(fontSize: 12, color: scheme.error),
                  ),
                ],
                const SizedBox(height: 16),
                Text(
                  'Rentang Ayat',
                  style: Theme.of(context).textTheme.labelMedium,
                ),
                const SizedBox(height: 6),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: InputDecorator(
                        decoration: const InputDecoration(labelText: 'Dari'),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<int>(
                            isExpanded: true,
                            value: _fromAyah,
                            items: <DropdownMenuItem<int>>[
                              for (final QuranVerse verse in _surahVerses)
                                DropdownMenuItem<int>(
                                  value: verse.ayah,
                                  child: Text('Ayat ${verse.ayah}'),
                                ),
                            ],
                            onChanged: (int? value) {
                              if (value == null) {
                                return;
                              }
                              setState(() {
                                _fromAyah = value;
                                if (_toAyah < value) {
                                  _toAyah = value;
                                }
                              });
                            },
                          ),
                        ),
                      ),
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 8),
                      child: Text('s.d.'),
                    ),
                    Expanded(
                      child: InputDecorator(
                        decoration: const InputDecoration(labelText: 'Sampai'),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<int>(
                            isExpanded: true,
                            value: _toAyah,
                            items: <DropdownMenuItem<int>>[
                              for (final QuranVerse verse in _surahVerses)
                                DropdownMenuItem<int>(
                                  value: verse.ayah,
                                  child: Text('Ayat ${verse.ayah}'),
                                ),
                            ],
                            onChanged: (int? value) {
                              if (value == null) {
                                return;
                              }
                              setState(() {
                                _toAyah = value;
                                if (_fromAyah > value) {
                                  _fromAyah = value;
                                }
                              });
                            },
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  'Urutan Tampil',
                  style: Theme.of(context).textTheme.labelMedium,
                ),
                const SizedBox(height: 8),
                SegmentedButton<bool>(
                  segments: const <ButtonSegment<bool>>[
                    ButtonSegment<bool>(
                      value: false,
                      label: Text('Urut Ayat'),
                      icon: Icon(Icons.format_list_numbered, size: 18),
                    ),
                    ButtonSegment<bool>(
                      value: true,
                      label: Text('Acak'),
                      icon: Icon(Icons.shuffle, size: 18),
                    ),
                  ],
                  selected: <bool>{_randomOrder},
                  onSelectionChanged: (Set<bool> value) {
                    setState(() => _randomOrder = value.first);
                  },
                ),
                const SizedBox(height: 12),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _hideArabic,
                  onChanged: (bool value) =>
                      setState(() => _hideArabic = value),
                  title: const Text('Mode Hafalan'),
                  subtitle: const Text(
                    'Sembunyikan teks Arab saat sesi dimulai. Ketuk panel ayat '
                    'untuk mengintip jawabannya.',
                  ),
                  secondary: Icon(
                    Icons.visibility_off_outlined,
                    color: scheme.primary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Latihan Hafalan Aktif',
                  style: Theme.of(context).textTheme.labelMedium,
                ),
                const SizedBox(height: 2),
                Text(
                  'Uji ingatan tanpa membuka seluruh teks. Pilih Sebagian untuk '
                  'kata bergantian, atau Sambung untuk kelanjutan ayat.',
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.4,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: <Widget>[
                    for (final QuranRecallMode mode in QuranRecallMode.values)
                      ChoiceChip(
                        key: ValueKey<String>('quran-recall-mode-${mode.name}'),
                        label: Text(mode.label),
                        selected: _recallMode == mode,
                        onSelected: _starting
                            ? null
                            : (_) => _setRecallMode(mode),
                      ),
                  ],
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _reviewOnly,
                  onChanged: (bool value) =>
                      setState(() => _reviewOnly = value),
                  title: const Text('Hanya ayat perlu diulang'),
                  subtitle: Text(
                    reviewCount == 0
                        ? 'Belum ada ayat bertanda perlu diulang pada surah '
                              'ini. Tandai lewat evaluasi sesi.'
                        : '$reviewCount ayat pada surah ini bertanda perlu '
                              'diulang.',
                  ),
                  secondary: Icon(
                    Icons.replay_circle_filled_outlined,
                    color: scheme.primary,
                  ),
                ),
                SwitchListTile(
                  key: const ValueKey<String>('quran-focus-only'),
                  contentPadding: EdgeInsets.zero,
                  value: _focusOnly,
                  onChanged: (bool value) => setState(() => _focusOnly = value),
                  title: const Text('Hanya ayat penting'),
                  subtitle: Text(
                    focusCount == 0
                        ? 'Belum ada ayat penting pada surah ini. Tandai lewat '
                              'ikon penanda di sesi.'
                        : '$focusCount ayat pada surah ini ditandai penting.',
                  ),
                  secondary: Icon(
                    Icons.bookmark_added_outlined,
                    color: scheme.primary,
                  ),
                ),
                SwitchListTile(
                  key: const ValueKey<String>('quran-translation-setup'),
                  contentPadding: EdgeInsets.zero,
                  value: _translationVisible,
                  onChanged: (bool value) => setState(() {
                    _translationVisible = value;
                    _translationPeek = false;
                  }),
                  title: const Text('Tampilkan terjemahan saat sesi'),
                  subtitle: const Text(
                    'Bisa diubah lagi dari sesi; ayat tetap dapat diuji tanpa '
                    'terjemahan.',
                  ),
                  secondary: Icon(
                    Icons.translate_outlined,
                    color: scheme.primary,
                  ),
                ),
                const SizedBox(height: 8),
                FilledButton.icon(
                  onPressed:
                      _starting || _loadingSelection || _surahVerses.isEmpty
                      ? null
                      : _start,
                  icon: _starting
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.play_arrow),
                  label: Text(
                    _starting
                        ? 'Menyiapkan sesi…'
                        : _loadingSelection
                        ? 'Memuat pilihan…'
                        : 'Mulai Sesi Hafalan',
                  ),
                ),
              ],
            ),
          ),
        ),
        if (widget.studyDecks.isNotEmpty) ...<Widget>[
          const SizedBox(height: 18),
          Text(
            'DECK MUROJAAH DARI PENCARIAN',
            style: Theme.of(context).textTheme.labelSmall
                ?.copyWith(color: scheme.onSurfaceVariant, letterSpacing: 0.7),
          ),
          const SizedBox(height: 8),
          for (final StudyDeckEntry deck in widget.studyDecks)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: scheme.primaryContainer,
                  child: Icon(Icons.bookmark_outline, color: scheme.primary),
                ),
                title: Text(deck.name),
                subtitle: const Text('Ketuk untuk membuka ayat'),
                trailing: const Icon(Icons.arrow_forward),
                onTap: () => _startDeck(deck),
              ),
            ),
        ],
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: scheme.surfaceContainer,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Text(
            _fullCorpus
                ? 'Korpus lengkap: 114 surah · 6.236 ayat · 30 juz. '
                      'Filter Juz, Surah, dan rentang ayat berjalan langsung '
                      'di database lokal.'
                : 'Korpus sampel Juz 1 dan Juz 30 sedang dipakai. Aset korpus '
                      'penuh tidak dapat dimuat pada perangkat ini.',
            style: TextStyle(
              fontSize: 12,
              height: 1.45,
              color: scheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMemoryOverview(
    ColorScheme scheme,
    int reviewCount,
    int focusCount,
  ) {
    final QuranMemorySummary summary = _memorySummary;
    final QuranMemoryMark? latest = _latestMark;
    final QuranVerse? lastRead = _lastPositionVerse;
    final bool hasResume = lastRead != null || _latestVerse != null;
    return Card(
      key: const ValueKey<String>('quran-memory-overview'),
      color: scheme.primaryContainer.withValues(alpha: 0.35),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(Icons.auto_stories_outlined, color: scheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Progres hafalan',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              summary.isEmpty
                  ? 'Belum ada penanda. Evaluasi sesi akan menyimpan status '
                        'dan catatan di perangkat ini.'
                  : '${summary.memorized} hafal · '
                        '${summary.needsReview} perlu diulang · '
                        '${summary.notes} catatan'
                        '${summary.focused > 0 ? ' · ${summary.focused} ayat penting' : ''}.',
              key: const ValueKey<String>('quran-memory-overview-text'),
              style: TextStyle(
                fontSize: 12,
                height: 1.45,
                color: scheme.onSurfaceVariant,
              ),
            ),
            if (summary.focused > 0) ...<Widget>[
              const SizedBox(height: 8),
              Container(
                key: const ValueKey<String>('quran-global-focus-count'),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: scheme.surface,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: <Widget>[
                    Icon(
                      Icons.bookmarks_outlined,
                      size: 16,
                      color: scheme.tertiary,
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        'Fokus global',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        '${summary.focused} ayat penting',
                        textAlign: TextAlign.end,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: scheme.tertiary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (latest != null || lastRead != null) ...<Widget>[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  if (latest != null)
                    _MemoryChip(
                      key: const ValueKey<String>('quran-latest-mark'),
                      icon: latest.status == QuranMemoryStatus.memorized
                          ? Icons.verified_outlined
                          : Icons.replay_circle_filled_outlined,
                      iconColor: scheme.primary,
                      label:
                          'Terakhir: '
                          '${_latestVerse?.reference ?? latest.verseId} · '
                          '${latest.status.label}',
                    ),
                  if (lastRead != null &&
                      (latest == null ||
                          _lastPosition?.verseId != latest.verseId))
                    _MemoryChip(
                      key: const ValueKey<String>('quran-last-active'),
                      icon: Icons.history_rounded,
                      iconColor: scheme.tertiary,
                      label: 'Terakhir dibaca: ${lastRead.reference}',
                    ),
                  OutlinedButton.icon(
                    key: const ValueKey<String>('quran-continue'),
                    onPressed: hasResume ? _continueLast : null,
                    icon: const Icon(Icons.play_circle_outline, size: 18),
                    label: const Text('Lanjutkan'),
                  ),
                ],
              ),
            ],
            if (summary.needsReview > 0) ...<Widget>[
              const SizedBox(height: 8),
              FilledButton.tonalIcon(
                key: const ValueKey<String>('quran-start-global-review'),
                onPressed: _starting ? null : _startGlobalReview,
                icon: const Icon(Icons.public, size: 18),
                label: Text(
                  'Murojaah ${summary.needsReview} ayat lintas surah',
                ),
              ),
            ],
            if (summary.memorized > 0) ...<Widget>[
              const SizedBox(height: 8),
              FilledButton.tonalIcon(
                key: const ValueKey<String>('quran-start-global-memorized'),
                onPressed: _starting ? null : _startGlobalMemorized,
                icon: const Icon(Icons.verified_outlined, size: 18),
                label: Text(
                  'Murojaah ${summary.memorized} ayat terhafal lintas surah',
                ),
              ),
            ],
            if (summary.notes > 0) ...<Widget>[
              const SizedBox(height: 8),
              FilledButton.tonalIcon(
                key: const ValueKey<String>('quran-start-global-notes'),
                onPressed: _starting ? null : _startGlobalNotes,
                icon: const Icon(Icons.sticky_note_2_outlined, size: 18),
                label: Text(
                  'Murojaah ${summary.notes} ayat bercatatan lintas surah',
                ),
              ),
            ],
            if (summary.focused > 0) ...<Widget>[
              const SizedBox(height: 8),
              FilledButton.tonalIcon(
                key: const ValueKey<String>('quran-start-global-focus'),
                onPressed: _starting ? null : _startGlobalFocus,
                icon: const Icon(Icons.bookmarks_outlined, size: 18),
                label: Text(
                  'Murojaah ${summary.focused} ayat penting lintas surah',
                ),
              ),
            ],
            if (reviewCount > 0) ...<Widget>[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                key: const ValueKey<String>('quran-start-review'),
                onPressed: _starting || _loadingSelection
                    ? null
                    : _startReviewQuick,
                icon: const Icon(Icons.replay, size: 18),
                label: Text('Ulangi $reviewCount ayat pada surah ini'),
              ),
            ],
            if (focusCount > 0) ...<Widget>[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                key: const ValueKey<String>('quran-start-focus'),
                onPressed: _starting || _loadingSelection
                    ? null
                    : _startFocusQuick,
                icon: const Icon(Icons.bookmark_added_outlined, size: 18),
                label: Text('Murojaah $focusCount ayat penting pada surah ini'),
              ),
            ],
            const SizedBox(height: 6),
            Text(
              'Penanda & catatan tersimpan lokal dan ikut serta dalam Backup.',
              style: TextStyle(fontSize: 10.5, color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }

  /// Ringkasan surah aktif memakai penanda yang sudah dimuat untuk pilihan
  /// ini, jadi tidak ada query tambahan saat juz/surah berganti.
  Widget _buildSurahSummary(
    ColorScheme scheme,
    QuranSurahMemorySummary summary,
  ) {
    return Card(
      key: const ValueKey<String>('quran-surah-summary'),
      color: scheme.surfaceContainerHigh.withValues(alpha: 0.55),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(Icons.insights_outlined, size: 19, color: scheme.primary),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    'Ringkasan surah aktif',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                Flexible(
                  child: Text(
                    summary.headline,
                    textAlign: TextAlign.end,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 9),
            Row(
              key: const ValueKey<String>('quran-surah-summary-text'),
              children: <Widget>[
                _SurahSummaryStat(
                  key: const ValueKey<String>('quran-surah-summary-memorized'),
                  value: summary.memorized,
                  label: 'Terhafal',
                  color: scheme.primary,
                ),
                const SizedBox(width: 8),
                _SurahSummaryStat(
                  key: const ValueKey<String>('quran-surah-summary-review'),
                  value: summary.needsReview,
                  label: 'Perlu diulang',
                  color: scheme.error,
                ),
                const SizedBox(width: 8),
                _SurahSummaryStat(
                  key: const ValueKey<String>('quran-surah-summary-focus'),
                  value: summary.focused,
                  label: 'Fokus',
                  color: scheme.tertiary,
                ),
              ],
            ),
            const SizedBox(height: 7),
            Text(
              summary.notesLabel,
              key: const ValueKey<String>('quran-surah-summary-notes'),
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: scheme.primary,
              ),
            ),
            if (summary.memorized > 0) ...<Widget>[
              const SizedBox(height: 8),
              FilledButton.tonalIcon(
                key: const ValueKey<String>('quran-start-memorized'),
                onPressed: _starting || _loadingSelection
                    ? null
                    : _startMemorizedQuick,
                icon: const Icon(Icons.verified_outlined, size: 18),
                label: Text('Murojaah ${summary.memorized} ayat terhafal'),
              ),
            ],
            if (summary.notes > 0) ...<Widget>[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                key: const ValueKey<String>('quran-start-notes'),
                onPressed: _starting || _loadingSelection
                    ? null
                    : _startNotesQuick,
                icon: const Icon(Icons.sticky_note_2_outlined, size: 18),
                label: Text('Murojaah ${summary.notes} ayat bercatatan'),
              ),
            ],
            const SizedBox(height: 7),
            Text(
              summary.planningHint,
              key: const ValueKey<String>('quran-surah-summary-hint'),
              style: TextStyle(
                fontSize: 11.5,
                height: 1.4,
                color: scheme.onSurfaceVariant,
              ),
            ),
            Text(
              summary.summaryLabel,
              key: const ValueKey<String>('quran-surah-summary-label'),
              style: TextStyle(
                fontSize: 10.5,
                height: 1.35,
                color: scheme.onSurfaceVariant.withValues(alpha: 0.9),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNoteCard(QuranVerse verse, ColorScheme scheme) {
    final bool hasSavedNote = _notes[verse.id] != null;
    return Card(
      key: ValueKey<String>('quran-note-card-${verse.id}'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(Icons.edit_note, size: 20, color: scheme.primary),
                const SizedBox(width: 6),
                Text(
                  'Catatan ayat',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const Spacer(),
                if (hasSavedNote)
                  Text(
                    'Tersimpan',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: scheme.primary,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            TextField(
              key: ValueKey<String>('quran-note-field-${verse.id}'),
              controller: _noteController,
              maxLength: QuranMemorizationStore.maxNoteLength,
              maxLines: 2,
              style: const TextStyle(fontSize: 12.5, height: 1.45),
              decoration: const InputDecoration(
                hintText: 'Mis. perlu latihan mad saat wasal…',
                isDense: true,
                counterStyle: TextStyle(fontSize: 10),
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: <Widget>[
                if (hasSavedNote)
                  TextButton(
                    key: ValueKey<String>('quran-note-delete-${verse.id}'),
                    onPressed: _noteSaving
                        ? null
                        : () {
                            _noteController.clear();
                            _saveNote(verse);
                          },
                    child: const Text('Hapus'),
                  ),
                const SizedBox(width: 4),
                FilledButton.tonalIcon(
                  key: ValueKey<String>('quran-note-save-${verse.id}'),
                  onPressed: _noteSaving ? null : () => _saveNote(verse),
                  icon: _noteSaving
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.save_outlined, size: 16),
                  label: const Text('Simpan'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSession() {
    if (_finished) {
      return _buildCompletion();
    }
    _rememberActiveVerse();
    final QuranVerse verse = _verses[_index];
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final int recallHidden = QuranRecallExercise.hiddenCount(
      verse.arabic,
      _recallMode,
      revealedAll: _recallRevealedAll,
      revealedWords: _recallRevealedWords,
    );
    // Ringkasan hanya tampil saat teks ayat benar-benar terbuka. Saat Mode
    // Hafalan menyembunyikan seluruh ayat, panel ini juga disembunyikan agar
    // tidak membocorkan petunjuk sebelum pengguna mengintip.
    final bool arabicVisible = !_hideArabic || _peekArabic;
    final List<String> tajwidLaws = arabicVisible
        ? TajwidCatalog.verifiedLawsForVerse(verse.audioKey, verse.arabic)
        : const <String>[];
    final QuranPriorityJump? nextPriority = nextQuranPriorityJump(
      currentIndex: _index,
      verses: _verses,
      marks: _marks,
      focusedIds: _sessionFocusIds,
    );
    final QuranPriorityJump? firstPriority = firstQuranPriorityJump(
      verses: _verses,
      marks: _marks,
      focusedIds: _sessionFocusIds,
    );
    final bool showFirstPriorityJump =
        firstPriority != null && firstPriority.index < _index;
    final QuranPriorityJump? nextReview = nextQuranReviewJump(
      currentIndex: _index,
      verses: _verses,
      marks: _marks,
    );
    final QuranPriorityJump? nextFocus = nextQuranFocusJump(
      currentIndex: _index,
      verses: _verses,
      focusedIds: _sessionFocusIds,
    );
    final bool showReviewJump =
        nextReview != null &&
        (nextPriority == null || nextPriority.index != nextReview.index) &&
        (nextFocus == null || nextFocus.index != nextReview.index);
    final bool showFocusJump =
        nextFocus != null &&
        (nextPriority == null || nextPriority.index != nextFocus.index);
    final QuranMemorizedJump? nextMemorized = nextQuranMemorizedJump(
      currentIndex: _index,
      verses: _verses,
      marks: _marks,
    );
    final bool showMemorizedJump =
        nextMemorized != null &&
        (nextPriority == null || nextPriority.index != nextMemorized.index) &&
        (nextReview == null || nextReview.index != nextMemorized.index) &&
        (nextFocus == null || nextFocus.index != nextMemorized.index);
    final QuranNoteJump? nextNote = nextQuranNoteJump(
      currentIndex: _index,
      verses: _verses,
      notes: _notes,
    );
    final bool showNoteJump =
        nextNote != null &&
        (nextMemorized == null || nextMemorized.index != nextNote.index);
    final QuranNoteJump? firstNote = firstQuranNoteJump(
      verses: _verses,
      notes: _notes,
    );
    final bool showFirstNoteJump =
        firstNote != null &&
        firstNote.index < _index &&
        (firstPriority == null || firstPriority.index != firstNote.index) &&
        (nextPriority == null || nextPriority.index != firstNote.index) &&
        (nextReview == null || nextReview.index != firstNote.index) &&
        (nextFocus == null || nextFocus.index != firstNote.index) &&
        (nextMemorized == null || nextMemorized.index != firstNote.index) &&
        (nextNote == null || nextNote.index != firstNote.index);
    final QuranMemorizedJump? firstMemorized = firstQuranMemorizedJump(
      verses: _verses,
      marks: _marks,
    );
    final bool showFirstMemorizedJump =
        firstMemorized != null &&
        firstMemorized.index < _index &&
        (firstPriority == null ||
            firstPriority.index != firstMemorized.index) &&
        (nextPriority == null || nextPriority.index != firstMemorized.index) &&
        (nextReview == null || nextReview.index != firstMemorized.index) &&
        (nextFocus == null || nextFocus.index != firstMemorized.index) &&
        (nextMemorized == null ||
            nextMemorized.index != firstMemorized.index) &&
        (firstNote == null || firstNote.index != firstMemorized.index) &&
        (nextNote == null || nextNote.index != firstMemorized.index);
    final QuranSessionPosition position = QuranSessionPosition(
      index: _index,
      total: _verses.length,
    );
    final QuranSessionFocusSummary sessionFocus =
        QuranSessionFocusSummary.fromVerses(
          verses: _verses,
          focusedIds: _sessionFocusIds,
        );
    final QuranSessionReviewSummary sessionReview =
        QuranSessionReviewSummary.fromVerses(verses: _verses, marks: _marks);
    final QuranSessionMemorizedSummary sessionMemorized =
        QuranSessionMemorizedSummary.fromVerses(verses: _verses, marks: _marks);
    final QuranVerseBadge verseBadge = QuranVerseBadge.from(
      status: _marks[verse.id],
      note: _notes[verse.id],
    );
    return ListView(
      controller: _sessionScroll,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: <Widget>[
        StudyFlowHeader(
          eyebrow: 'DECK QURAN',
          title: _deckName.text.trim().isEmpty
              ? 'Sesi Hafalan'
              : _deckName.text.trim(),
          onBack: widget.onBack,
        ),
        const SizedBox(height: 12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: scheme.primaryContainer,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      position.label,
                      key: const ValueKey<String>('quran-session-position'),
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                        color: scheme.onPrimaryContainer,
                      ),
                    ),
                    const SizedBox(width: 7),
                    Container(
                      key: const ValueKey<String>('quran-session-focus-count'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.surface.withValues(alpha: 0.55),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(
                            Icons.bookmark_added_outlined,
                            size: 12,
                            color: scheme.onPrimaryContainer,
                          ),
                          const SizedBox(width: 3),
                          Text(
                            sessionFocus.label,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: scheme.onPrimaryContainer,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 7),
                    Tooltip(
                      message: sessionMemorized.detailLabel,
                      child: Container(
                        key: const ValueKey<String>(
                          'quran-session-memorized-count',
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: scheme.surface.withValues(alpha: 0.55),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Icon(
                              Icons.verified_rounded,
                              size: 12,
                              color: sessionMemorized.isEmpty
                                  ? scheme.onPrimaryContainer
                                  : scheme.primary,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              '${sessionMemorized.memorized}',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: scheme.onPrimaryContainer,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 7),
                    Tooltip(
                      message: sessionReview.detailLabel,
                      child: Container(
                        key: const ValueKey<String>(
                          'quran-session-review-count',
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: scheme.surface.withValues(alpha: 0.55),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Icon(
                              Icons.replay_circle_filled_outlined,
                              size: 12,
                              color: sessionReview.isEmpty
                                  ? scheme.onPrimaryContainer
                                  : scheme.error,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              '${sessionReview.needsReview}',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: scheme.onPrimaryContainer,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  if (position.canReturnToStart) ...<Widget>[
                    const SizedBox(width: 4),
                    IconButton(
                      key: const ValueKey<String>('quran-session-start'),
                      onPressed: _returnToSessionStart,
                      tooltip: 'Kembali ke ayat pertama sesi',
                      constraints: const BoxConstraints.tightFor(
                        width: 48,
                        height: 48,
                      ),
                      padding: EdgeInsets.zero,
                      iconSize: 20,
                      icon: const Icon(Icons.first_page_rounded),
                    ),
                  ],
                  if (showFirstPriorityJump) ...<Widget>[
                    const SizedBox(width: 4),
                    IconButton(
                      key: const ValueKey<String>('quran-jump-first-priority'),
                      onPressed: () => _jumpToFirstPriority(firstPriority),
                      tooltip:
                          'Lompat ke ayat ${firstPriority.index + 1}: '
                          '${firstPriority.reason} (prioritas pertama)',
                      constraints: const BoxConstraints.tightFor(
                        width: 48,
                        height: 48,
                      ),
                      padding: EdgeInsets.zero,
                      iconSize: 20,
                      icon: const Icon(Icons.vertical_align_top_rounded),
                    ),
                  ],
                  if (showFirstNoteJump) ...<Widget>[
                    const SizedBox(width: 4),
                    IconButton(
                      key: const ValueKey<String>('quran-jump-first-note'),
                      onPressed: () => _jumpToFirstNote(firstNote),
                      tooltip:
                          'Lompat ke ayat ${firstNote.index + 1}: '
                          'catatan pertama',
                      constraints: const BoxConstraints.tightFor(
                        width: 48,
                        height: 48,
                      ),
                      padding: EdgeInsets.zero,
                      iconSize: 20,
                      icon: const Icon(Icons.sticky_note_2),
                    ),
                  ],
                  if (showFirstMemorizedJump) ...<Widget>[
                    const SizedBox(width: 4),
                    IconButton(
                      key: const ValueKey<String>('quran-jump-first-memorized'),
                      onPressed: () => _jumpToFirstMemorized(firstMemorized),
                      tooltip:
                          'Lompat ke ayat ${firstMemorized.index + 1}: '
                          'Terhafal pertama',
                      constraints: const BoxConstraints.tightFor(
                        width: 48,
                        height: 48,
                      ),
                      padding: EdgeInsets.zero,
                      iconSize: 20,
                      icon: const Icon(Icons.verified_rounded),
                    ),
                  ],
                  if (nextPriority != null) ...<Widget>[
                    const SizedBox(width: 4),
                    IconButton(
                      key: const ValueKey<String>('quran-jump-priority'),
                      onPressed: () => _jumpToNextPriority(nextPriority),
                      tooltip:
                          'Lompat ke ayat ${nextPriority.index + 1}: '
                          '${nextPriority.reason}',
                      constraints: const BoxConstraints.tightFor(
                        width: 48,
                        height: 48,
                      ),
                      padding: EdgeInsets.zero,
                      iconSize: 20,
                      icon: const Icon(Icons.skip_next_rounded),
                    ),
                  ],
                  if (showReviewJump) ...<Widget>[
                    const SizedBox(width: 4),
                    IconButton(
                      key: const ValueKey<String>('quran-jump-next-review'),
                      onPressed: () => _jumpToNextReview(nextReview),
                      tooltip:
                          'Lompat ke ayat ${nextReview.index + 1}: perlu diulang',
                      constraints: const BoxConstraints.tightFor(
                        width: 48,
                        height: 48,
                      ),
                      padding: EdgeInsets.zero,
                      iconSize: 20,
                      icon: const Icon(Icons.replay_circle_filled_outlined),
                    ),
                  ],
                  if (showFocusJump) ...<Widget>[
                    const SizedBox(width: 4),
                    IconButton(
                      key: const ValueKey<String>('quran-jump-next-focus'),
                      onPressed: () => _jumpToNextFocus(nextFocus),
                      tooltip:
                          'Lompat ke ayat ${nextFocus.index + 1}: ayat fokus',
                      constraints: const BoxConstraints.tightFor(
                        width: 48,
                        height: 48,
                      ),
                      padding: EdgeInsets.zero,
                      iconSize: 20,
                      icon: const Icon(Icons.bookmark_added_outlined),
                    ),
                  ],
                  if (showMemorizedJump) ...<Widget>[
                    const SizedBox(width: 4),
                    IconButton(
                      key: const ValueKey<String>('quran-jump-next-memorized'),
                      onPressed: () => _jumpToNextMemorized(nextMemorized),
                      tooltip:
                          'Lompat ke ayat ${nextMemorized.index + 1}: sudah terhafal',
                      constraints: const BoxConstraints.tightFor(
                        width: 48,
                        height: 48,
                      ),
                      padding: EdgeInsets.zero,
                      iconSize: 20,
                      icon: const Icon(Icons.verified_outlined),
                    ),
                  ],
                  if (showNoteJump) ...<Widget>[
                    const SizedBox(width: 4),
                    IconButton(
                      key: const ValueKey<String>('quran-jump-next-note'),
                      onPressed: () => _jumpToNextNote(nextNote),
                      tooltip:
                          'Lompat ke ayat ${nextNote.index + 1}: catatan tersimpan',
                      constraints: const BoxConstraints.tightFor(
                        width: 48,
                        height: 48,
                      ),
                      padding: EdgeInsets.zero,
                      iconSize: 20,
                      icon: const Icon(Icons.sticky_note_2_outlined),
                    ),
                  ],
                  TextButton.icon(
                    onPressed: () => setState(() => _showTajwid = !_showTajwid),
                    icon: Icon(
                      _showTajwid ? Icons.palette : Icons.palette_outlined,
                      size: 18,
                    ),
                    label: Text('Warna Tajwid: ${_showTajwid ? 'ON' : 'OFF'}'),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Semantics(
          label:
              'Progres sesi: ayat ${position.current} dari ${position.total}. '
              '${sessionFocus.detailLabel} ${sessionMemorized.detailLabel} '
              '${sessionReview.detailLabel}',
          child: ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              key: const ValueKey<String>('quran-session-progress'),
              value: position.progress,
              minHeight: 5,
              backgroundColor: scheme.surfaceContainerHighest,
            ),
          ),
        ),
        const SizedBox(height: 2),
        Wrap(
          spacing: 10,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            TextButton.icon(
              onPressed: () => setState(() {
                _hideArabic = !_hideArabic;
                _peekArabic = false;
                _resetRecallState();
              }),
              icon: Icon(
                _hideArabic ? Icons.visibility_off : Icons.visibility,
                size: 18,
              ),
              label: Text('Mode Hafalan: ${_hideArabic ? 'ON' : 'OFF'}'),
            ),
            TextButton.icon(
              key: const ValueKey<String>('quran-translation-toggle'),
              onPressed: () => setState(() {
                _translationVisible = !_translationVisible;
                _translationPeek = false;
              }),
              icon: Icon(
                _translationVisible
                    ? Icons.translate
                    : Icons.translate_outlined,
                size: 18,
              ),
              label: Text('Terjemahan: ${_translationVisible ? 'ON' : 'OFF'}'),
            ),
            TextButton.icon(
              key: const ValueKey<String>('quran-recall-toggle'),
              onPressed: _cycleRecallMode,
              icon: Icon(
                _recallMode == QuranRecallMode.off
                    ? Icons.psychology_alt_outlined
                    : Icons.psychology_alt,
                size: 18,
              ),
              label: Text(_recallMode.sessionLabel),
            ),
            if (_recallMode != QuranRecallMode.off)
              OutlinedButton.icon(
                key: const ValueKey<String>('quran-recall-reveal-reset'),
                onPressed: _recallRevealedAll || recallHidden == 0
                    ? _resetRecallReveal
                    : _revealAllRecall,
                icon: Icon(
                  _recallRevealedAll || recallHidden == 0
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  size: 18,
                ),
                label: Text(
                  _recallRevealedAll || recallHidden == 0
                      ? 'Sembunyikan lagi'
                      : 'Intip $recallHidden kata',
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        Card(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 6,
                  runSpacing: 4,
                  children: <Widget>[
                    Text(
                      verse.reference,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: scheme.primary,
                      ),
                    ),
                    IconButton(
                      key: ValueKey<String>('quran-focus-toggle-${verse.id}'),
                      onPressed: _focusSaving
                          ? null
                          : () => _toggleFocus(verse),
                      tooltip: _sessionFocusIds.contains(verse.id)
                          ? 'Hapus penanda ayat penting'
                          : 'Tandai ayat penting',
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints.tightFor(
                        width: 48,
                        height: 48,
                      ),
                      iconSize: 19,
                      icon: Icon(
                        _sessionFocusIds.contains(verse.id)
                            ? Icons.bookmark_added
                            : Icons.bookmark_border,
                        color: _sessionFocusIds.contains(verse.id)
                            ? scheme.primary
                            : scheme.onSurfaceVariant,
                      ),
                    ),
                    QuranAudioButton(
                      key: ValueKey<String>('quran-audio-${verse.id}'),
                      db: widget.db,
                      verse: verse,
                      audioService: _qariAudio,
                    ),
                  ],
                ),
                const SizedBox(height: 7),
                _QuranVerseBadges(badge: verseBadge),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                  decoration: BoxDecoration(
                    color: scheme.primary.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: _hideArabic && !_peekArabic
                      ? InkWell(
                          key: ValueKey<String>('quran-hidden-${verse.id}'),
                          onTap: () => setState(() {
                            _peekArabic = true;
                            _resetRecallState();
                          }),
                          borderRadius: BorderRadius.circular(14),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 28),
                            child: Column(
                              children: <Widget>[
                                Icon(
                                  Icons.visibility_off_outlined,
                                  color: scheme.primary,
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Ayat disembunyikan · ketuk untuk mengintip',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      : QuranActiveRecallText(
                          verse: verse,
                          mode: _recallMode,
                          showTajwid: _showTajwid,
                          fontSize: widget.settings.arabicFontSize,
                          maxHeight: 240,
                          revealedAll: _recallRevealedAll,
                          revealedWords: _recallRevealedWords,
                          onRevealWord: _revealRecallWord,
                          onRevealAll: _revealAllRecall,
                          mutedRules: TajwidLawRules.mutedFor(
                            widget.settings.tajwidLawToggles,
                          ),
                        ),
                ),
                if (tajwidLaws.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 10),
                  _buildTajwidSummary(verse, tajwidLaws, scheme),
                ],
                if (_recallMode != QuranRecallMode.off) ...<Widget>[
                  const SizedBox(height: 8),
                  Text(
                    _recallRevealedAll || recallHidden == 0
                        ? 'Intipan aktif untuk ayat ini. Ketuk '
                              '“Sembunyikan lagi” untuk mengulang latihan.'
                        : 'Ketuk kata bertitik untuk mengintip satu kata, atau '
                              'tombol Intip untuk membuka semuanya.',
                    style: TextStyle(
                      fontSize: 11,
                      height: 1.4,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
                if (_translationVisible || _translationPeek) ...<Widget>[
                  const SizedBox(height: 12),
                  Text(
                    verse.translation,
                    key: ValueKey<String>('quran-translation-${verse.id}'),
                    style: TextStyle(
                      fontSize: widget.settings.translationFontSize,
                      height: 1.55,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
                if (!_translationVisible) ...<Widget>[
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      key: ValueKey<String>(
                        'quran-translation-peek-${verse.id}',
                      ),
                      onPressed: () =>
                          setState(() => _translationPeek = !_translationPeek),
                      icon: Icon(
                        _translationPeek
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                        size: 18,
                      ),
                      label: Text(
                        _translationPeek
                            ? 'Sembunyikan terjemahan'
                            : 'Intip terjemahan',
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        if (_memorization.isAvailable) ...<Widget>[
          const SizedBox(height: 12),
          _buildNoteCard(verse, scheme),
        ],
        const SizedBox(height: 18),
        Text(
          'Evaluasi Hafalan · 3 Tingkat',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleSmall,
        ),
        const SizedBox(height: 10),
        Row(
          children: <Widget>[
            Expanded(
              child: _ScoreButton(
                score: 1,
                label: 'Masih Tidak Ingat',
                color: QFlowSemanticColors.of(context).danger,
                onTap: _scoring ? null : () => _score(1),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _ScoreButton(
                score: 2,
                label: 'Cukup Ingat',
                color: QFlowSemanticColors.of(context).warning,
                onTap: _scoring ? null : () => _score(2),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _ScoreButton(
                score: 3,
                label: 'Sangat Ingat',
                color: QFlowSemanticColors.of(context).success,
                onTap: _scoring ? null : () => _score(3),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          'Warna tajwid hanya mengubah warna huruf/harakat. Ketuk huruf '
          'berwarna untuk penjelasan singkat.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
        ),
      ],
    );
  }

  Widget _buildTajwidSummary(
    QuranVerse verse,
    List<String> laws,
    ColorScheme scheme,
  ) {
    const int maxChips = 4;
    final List<String> visible = laws.take(maxChips).toList(growable: false);
    final int remaining = laws.length - visible.length;
    return Container(
      key: ValueKey<String>('quran-tajwid-summary-${verse.id}'),
      padding: const EdgeInsets.fromLTRB(10, 3, 4, 3),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.7)),
      ),
      child: Row(
        children: <Widget>[
          Icon(Icons.auto_awesome_outlined, size: 15, color: scheme.primary),
          const SizedBox(width: 5),
          Text(
            'Tajwid',
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              color: scheme.primary,
            ),
          ),
          const SizedBox(width: 7),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: <Widget>[
                  for (final String law in visible)
                    Padding(
                      padding: const EdgeInsets.only(right: 5),
                      child: Tooltip(
                        message: TajwidCatalog.summaryFor(law) ?? law,
                        child: Container(
                          key: ValueKey<String>('quran-tajwid-law-$law'),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: scheme.surface,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: scheme.outlineVariant),
                          ),
                          child: Text(
                            law,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ),
                    ),
                  if (remaining > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.primaryContainer,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '+$remaining',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: scheme.onPrimaryContainer,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (widget.onOpenTajwid != null)
            TextButton.icon(
              key: ValueKey<String>('quran-tajwid-jump-${verse.id}'),
              onPressed: () => widget.onOpenTajwid!(verse.id),
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 6),
                minimumSize: const Size(0, 34),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              icon: const Icon(Icons.play_lesson_outlined, size: 15),
              label: const Text('Latih', style: TextStyle(fontSize: 11.5)),
            ),
        ],
      ),
    );
  }

  Widget _buildCompletion() {
    final int weak = _scores.where((int score) => score == 1).length;
    final int strong = _scores.where((int score) => score == 3).length;
    final int memorizedMarks = _verses
        .where(
          (QuranVerse verse) => _marks[verse.id] == QuranMemoryStatus.memorized,
        )
        .length;
    final int reviewMarks = _verses
        .where(
          (QuranVerse verse) =>
              _marks[verse.id] == QuranMemoryStatus.needsReview,
        )
        .length;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                CircleAvatar(
                  radius: 32,
                  backgroundColor: scheme.primaryContainer,
                  child: Icon(Icons.check, color: scheme.primary, size: 32),
                ),
                const SizedBox(height: 14),
                Text(
                  'Sesi selesai',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 6),
                Text(
                  '${_scores.length} ayat dievaluasi · $strong sangat ingat · '
                  '$weak perlu diulang.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: scheme.onSurfaceVariant, height: 1.5),
                ),
                if (_memorization.isAvailable) ...<Widget>[
                  const SizedBox(height: 6),
                  Text(
                    'Tersimpan di perangkat: $memorizedMarks bertanda hafal · '
                    '$reviewMarks perlu diulang.',
                    key: const ValueKey<String>('quran-memory-summary'),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      color: scheme.onSurfaceVariant,
                      height: 1.5,
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                FilledButton.icon(
                  onPressed: _start,
                  icon: const Icon(Icons.replay),
                  label: const Text('Ulangi Sesi'),
                ),
                if (reviewMarks > 0) ...<Widget>[
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    key: const ValueKey<String>('quran-repeat-review'),
                    onPressed: () => _restartWith(
                      _verses
                          .where(
                            (QuranVerse verse) =>
                                _marks[verse.id] ==
                                QuranMemoryStatus.needsReview,
                          )
                          .toList(growable: false),
                    ),
                    icon: const Icon(Icons.replay_circle_filled_outlined),
                    label: Text('Ulangi $reviewMarks ayat perlu diulang'),
                  ),
                ],
                if (widget.onOpenTajwid != null) ...<Widget>[
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    key: const ValueKey<String>('quran-open-tajwid'),
                    onPressed: () => widget.onOpenTajwid!(_verses[_index].id),
                    icon: const Icon(Icons.palette_outlined),
                    label: const Text('Latih Tajwid ayat ini'),
                  ),
                ],
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () {
                    setState(() {
                      _started = false;
                      _finished = false;
                    });
                  },
                  child: const Text('Kembali ke Setup'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Lencana konteks pada kartu ayat aktif. Hanya metadata yang terlihat:
/// label status dan keberadaan catatan, bukan isi catatan atau teks ayat.
class _SurahSummaryStat extends StatelessWidget {
  final int value;
  final String label;
  final Color color;

  const _SurahSummaryStat({
    super.key,
    required this.value,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              '$value',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
            Text(
              label,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Chip ringkas untuk penanda/posisi terakhir. Dibatasi selebar layar agar
/// label panjang tetap satu baris dan tidak overflow pada lebar 320 px atau
/// skala teks besar.
class _MemoryChip extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String label;

  const _MemoryChip({
    super.key,
    required this.icon,
    required this.iconColor,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: (MediaQuery.sizeOf(context).width - 64).clamp(120, 420),
      ),
      child: Chip(
        visualDensity: VisualDensity.compact,
        avatar: Icon(icon, size: 16, color: iconColor),
        label: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 11.5),
        ),
      ),
    );
  }
}

class _QuranVerseBadges extends StatelessWidget {
  final QuranVerseBadge badge;

  const _QuranVerseBadges({required this.badge});

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final Color statusBackground;
    final Color statusForeground;
    final IconData statusIcon;
    switch (badge.status) {
      case QuranMemoryStatus.memorized:
        statusBackground = scheme.primaryContainer;
        statusForeground = scheme.onPrimaryContainer;
        statusIcon = Icons.check_circle_rounded;
        break;
      case QuranMemoryStatus.needsReview:
        statusBackground = scheme.errorContainer;
        statusForeground = scheme.onErrorContainer;
        statusIcon = Icons.replay_rounded;
        break;
      case QuranMemoryStatus.none:
        statusBackground = scheme.surfaceContainerHighest;
        statusForeground = scheme.onSurfaceVariant;
        statusIcon = Icons.radio_button_unchecked;
        break;
    }
    return Wrap(
      spacing: 6,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        Container(
          key: const ValueKey<String>('quran-memory-badge'),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: statusBackground,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(statusIcon, size: 13, color: statusForeground),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  badge.fullStatusLabel,
                  key: const ValueKey<String>('quran-memory-badge-text'),
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: statusForeground,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (badge.hasNote)
          Tooltip(
            message: 'Catatan tersimpan untuk ayat ini',
            child: Container(
              key: const ValueKey<String>('quran-note-badge'),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: scheme.tertiaryContainer,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(
                    Icons.sticky_note_2_outlined,
                    size: 13,
                    color: scheme.onTertiaryContainer,
                  ),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      badge.noteLabel,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: scheme.onTertiaryContainer,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _ScoreButton extends StatelessWidget {
  final int score;
  final String label;
  final Color color;
  final VoidCallback? onTap;

  const _ScoreButton({
    required this.score,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
        foregroundColor: color,
        side: BorderSide(color: color.withValues(alpha: 0.45)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      child: Column(
        children: <Widget>[
          Text(
            '$score',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 10, height: 1.2),
          ),
        ],
      ),
    );
  }
}
