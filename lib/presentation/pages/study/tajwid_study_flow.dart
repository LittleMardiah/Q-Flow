import 'dart:async';

import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';

import '../../../data/audio/qari_audio_service.dart';
import '../../../data/corpus/tajwid_browse_index.dart';
import '../../../data/corpus/tajwid_catalog.dart';
import '../../../data/corpus/tajwid_study_data.dart';
import '../../../data/repositories/quran_corpus_repository.dart';
import '../../../data/repositories/study_repository_impl.dart';
import '../../../domain/entities/qflow_content.dart';
import '../../../domain/entities/settings_model.dart';
import '../../../domain/usecases/tajwid_law_filter.dart';
import '../../../domain/usecases/tajwid_law_navigation.dart';
import '../../../domain/usecases/tajwid_quiz_builder.dart';
import '../../../domain/usecases/tajwid_quiz_outcome.dart';
import '../../../domain/usecases/tajwid_quiz_review.dart';
import '../../l10n/qflow_l10n.dart';
import '../../theme/qflow_semantic_colors.dart';
import '../../widgets/quran_study_widgets.dart';
import '../../widgets/study_flow_header.dart';

class TajwidStudyFlow extends StatefulWidget {
  final Database? db;
  final SettingsModel settings;
  final QuranCorpusRepository? corpus;
  final VoidCallback onBack;

  /// Deep-link dari General Search: pilih hukum atau ayat tertentu.
  final String? initialLaw;
  final String? initialVerseId;

  /// Service yang dapat diinjeksi test. Bila null, flow memiliki service sendiri.
  final QariAudioService? audioService;

  /// Penyimpanan progres; bila null, flow membuat repository dari [db].
  final StudyRepositoryImpl? repository;

  /// Dipanggil setelah jawaban kuis tersimpan agar statistik ikut segar.
  final VoidCallback? onProgressChanged;

  /// Membuka ayat aktif di Deck Quran tanpa kehilangan konteks belajar.
  final ValueChanged<String>? onOpenQuran;

  const TajwidStudyFlow({
    super.key,
    required this.db,
    required this.settings,
    this.corpus,
    required this.onBack,
    this.initialLaw,
    this.initialVerseId,
    this.audioService,
    this.repository,
    this.onProgressChanged,
    this.onOpenQuran,
  });

  @override
  State<TajwidStudyFlow> createState() => _TajwidStudyFlowState();
}

class _TajwidStudyFlowState extends State<TajwidStudyFlow> {
  QFlowL10n get _l10n => QFlowL10n.of(context);
  late final QuranCorpusRepository _corpus;
  late final QariAudioService _qariAudio;
  late final StudyRepositoryImpl? _repository;
  late final bool _ownsAudio;
  bool _tickerActive = true;
  Map<String, QuranVerse> _versesById = const <String, QuranVerse>{};
  late TajwidBrowseIndex _browseIndex;
  List<TajwidItem> _allItems = <TajwidItem>[];
  List<int> _juzOptions = <int>[1];
  List<String> _surahs = <String>[];
  bool _initializing = true;
  bool _fullCorpus = false;
  String? _corpusWarning;
  int _juz = 1;
  String? _surah;
  bool _byLaw = false;
  bool _testMode = false;
  String? _selectedLaw;
  String? _filterLaw;
  String? _selectionNotice;
  int _selectedIndex = 0;
  List<TajwidQuizQuestion> _quizQuestions = const <TajwidQuizQuestion>[];
  int _quizIndex = 0;
  String? _quizChoice;
  int _quizCorrect = 0;
  List<TajwidQuizWrongAnswer> _quizWrong = <TajwidQuizWrongAnswer>[];
  final ScrollController _quizScroll = ScrollController();
  bool _quizStarted = false;
  bool _quizFinished = false;
  bool _quizSaving = false;

  @override
  void initState() {
    super.initState();
    _corpus = widget.corpus ?? QuranCorpusRepository(db: widget.db);
    _repository =
        widget.repository ??
        (widget.db == null ? null : StudyRepositoryImpl(widget.db!));
    _ownsAudio = widget.audioService == null;
    _qariAudio = widget.audioService ?? QariAudioService();
    _initializeCorpus();
  }

  @override
  void didUpdateWidget(covariant TajwidStudyFlow oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Deck Tajwid dapat tetap terbuka saat pengguna berpindah tab lalu memilih
    // sesi lain dari Home. Kunci flow tidak berubah, jadi target baru harus
    // diterapkan di sini; kuis yang sedang berjalan ditutup agar ayat tujuan
    // benar-benar tampil.
    final String nextVerse = widget.initialVerseId?.trim() ?? '';
    final String previousVerse = oldWidget.initialVerseId?.trim() ?? '';
    final String nextLaw = widget.initialLaw?.trim() ?? '';
    final String previousLaw = oldWidget.initialLaw?.trim() ?? '';
    if ((nextVerse.isEmpty || nextVerse == previousVerse) &&
        (nextLaw.isEmpty || nextLaw == previousLaw)) {
      return;
    }
    if (_initializing) {
      return;
    }
    _stopAudio();
    setState(() {
      _quizStarted = false;
      _quizFinished = false;
      _quizChoice = null;
      _quizIndex = 0;
      _quizCorrect = 0;
      _quizSaving = false;
      _quizWrong = <TajwidQuizWrongAnswer>[];
      _quizQuestions = const <TajwidQuizQuestion>[];
      _filterLaw = null;
      _selectedLaw = null;
      _selectedIndex = 0;
      _applyJuzValues(_browseIndex.juzOptions.first);
      _applyInitialSelection();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final bool active = TickerMode.valuesOf(context).enabled;
    if (_tickerActive && !active) {
      _stopAudio();
    }
    _tickerActive = active;
  }

  Future<void> _initializeCorpus() async {
    // Repository pada satu layar Study menyimpan hasil ini, sehingga membuka
    // kembali deck atau handoff antar-deck tidak memuat ulang 6.219 ayat.
    final TajwidStudyData data = await _corpus.loadTajwidStudyData();
    if (!mounted) {
      return;
    }
    _versesById = data.versesById;
    final List<TajwidItem> items = data.items;
    _browseIndex = data.browseIndex;
    final List<int> juzs = data.browseIndex.juzOptions;
    if (juzs.isEmpty) {
      setState(() {
        _initializing = false;
        _corpusWarning = _l10n.tajwidNoAnnotations;
      });
      return;
    }
    setState(() {
      _allItems = items;
      _juzOptions = juzs;
      _fullCorpus = _corpus.hasFullCorpus;
      _corpusWarning = _fullCorpus
          ? null
          : (_corpus.error ?? _l10n.tajwidSampleFallback);
      _initializing = false;
      _applyJuzValues(juzs.first);
      _applyInitialSelection();
    });
  }

  void _applyInitialSelection() {
    final String? verseId = widget.initialVerseId;
    _selectionNotice = null;
    if (verseId != null) {
      final QuranVerse? target = _versesById[verseId];
      if (target != null) {
        _applyJuzValues(target.juz);
        _surah = target.surah;
        _byLaw = false;
        final int index = _scope.indexWhere(
          (TajwidItem item) => item.verseId == verseId,
        );
        _selectedIndex = index < 0 ? 0 : index;
        // Handoff ke ayat tanpa anotasi tidak boleh tampak seolah-olah ayat
        // tujuan sedang ditampilkan. Pilih ayat beranotasi pertama secara
        // deterministik dan beri tahu pengguna tanpa menambah kontrol baru.
        _selectionNotice = index < 0
            ? _l10n.tajwidNoticeVerseNoAnnotation(
                target.reference,
                target.surah,
              )
            : null;
        return;
      }
      // Verse id yang tidak ada di peta anotasi juga tidak boleh tampak
      // seolah-olah berhasil dibuka; jelaskan fallback-nya.
      _selectionNotice = _l10n.tajwidNoticeIdNoAnnotation(verseId);
      return;
    }
    final String? law = widget.initialLaw;
    if (law == null || law.trim().isEmpty) {
      return;
    }
    TajwidItem? match;
    for (final TajwidItem item in _allItems) {
      if (_lawsFor(item).contains(law)) {
        match = item;
        break;
      }
    }
    if (match == null) {
      return;
    }
    final QuranVerse? verse = _versesById[match.verseId];
    if (verse == null) {
      return;
    }
    _applyJuzValues(verse.juz);
    _surah = verse.surah;
    _byLaw = true;
    _selectedLaw = law;
    _selectedIndex = 0;
  }

  void _applyJuzValues(int juz) {
    final List<String> surahs = _browseIndex.surahsForJuz(juz);
    _juz = juz;
    _surahs = surahs;
    _surah = surahs.isEmpty ? null : surahs.first;
    _selectedLaw = null;
    _selectedIndex = 0;
    _selectionNotice = null;
  }

  List<TajwidItem> get _scope => _browseIndex.itemsFor(_juz, _surah);

  /// Filter berlaku untuk kedua jalur, bukan hanya pilihan hukum di Jalur B.
  List<TajwidItem> get _filteredScope =>
      filterTajwidItemsByLaw(items: _scope, law: _filterLaw, lawsFor: _lawsFor);

  List<String> _lawsFor(TajwidItem item) {
    if (!_fullCorpus) {
      return <String>[item.law];
    }
    final List<String> derived = TajwidCatalog.lawsForVerse(item.verseId);
    return derived.isEmpty ? <String>[item.law] : derived;
  }

  List<String> get _laws {
    final List<String> laws = <String>[];
    for (final TajwidItem item in _filteredScope) {
      for (final String law in _lawsFor(item)) {
        if (!laws.contains(law)) {
          laws.add(law);
        }
      }
    }
    return laws;
  }

  String? get _effectiveLaw {
    final List<String> laws = _laws;
    if (laws.isEmpty) {
      return null;
    }
    return laws.contains(_selectedLaw) ? _selectedLaw : laws.first;
  }

  List<TajwidItem> get _lawItems {
    final String? law = _effectiveLaw;
    if (law == null) {
      return const <TajwidItem>[];
    }
    return _filteredScope
        .where((TajwidItem item) => _lawsFor(item).contains(law))
        .toList();
  }

  TajwidItem? get _item {
    final List<TajwidItem> items = _byLaw ? _lawItems : _filteredScope;
    if (items.isEmpty) {
      return null;
    }
    return items[_selectedIndex.clamp(0, items.length - 1)];
  }

  QuranVerse? get _verse {
    final TajwidItem? item = _item;
    return item == null ? null : _versesById[item.verseId];
  }

  String? get _activeLaw {
    final TajwidItem? item = _item;
    if (item == null) {
      return null;
    }
    return _byLaw ? _effectiveLaw : item.law;
  }

  List<TajwidLawCount> _lawCountsFor(TajwidItem item, QuranVerse verse) {
    final List<TajwidLawCount> canonical = TajwidCatalog.lawCountsForVerse(
      verse.audioKey,
      verse.arabic,
      primaryLaw: item.law,
    );
    if (canonical.isNotEmpty) {
      return canonical;
    }
    // Korpus sampel memakai id non-kanonik dan teks Arab versi ringkas;
    // markup pada ayat itu tetap dapat diringkas setelah divalidasi.
    return TajwidCatalog.lawCountsForMarkup(
      markup: verse.tajwidMarkup,
      arabic: verse.arabic,
      primaryLaw: item.law,
    );
  }

  String _noteFor(TajwidItem item) {
    final String? law = _activeLaw;
    if (!_byLaw || law == null || law == item.law) {
      return item.note;
    }
    return _l10n.tajwidLawMarkerNote(_l10n.tajwidSummary(law));
  }

  @override
  void dispose() {
    _quizScroll.dispose();
    if (_ownsAudio) {
      _qariAudio.dispose();
    } else {
      // Handoff/tutup flow dengan service bersama harus menghentikan audio
      // tanpa mengambil alih kepemilikan service tersebut.
      unawaited(_qariAudio.stop());
    }
    super.dispose();
  }

  void _scrollQuizToTop() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_quizScroll.hasClients) {
        _quizScroll.jumpTo(0);
      }
    });
  }

  void _stopAudio() {
    unawaited(_qariAudio.stop());
  }

  void _selectJuz(int juz) {
    _stopAudio();
    setState(() => _applyJuzValues(juz));
  }

  void _selectSurah(String surah) {
    _stopAudio();
    setState(() {
      _surah = surah;
      _selectedLaw = null;
      _selectedIndex = 0;
      _selectionNotice = null;
    });
  }

  void _setMode(bool byLaw) {
    _stopAudio();
    setState(() {
      _byLaw = byLaw;
      _selectedIndex = 0;
      _selectionNotice = null;
    });
  }

  void _selectLaw(String law) {
    _stopAudio();
    setState(() {
      _selectedLaw = law;
      _selectedIndex = 0;
      _selectionNotice = null;
    });
  }

  /// Mengganti filter selalu mereset pilihan ayat dan hukum Jalur B agar tidak
  /// ada indeks lama yang menunjuk ayat di luar hasil filter.
  void _selectLawFilter(String? law) {
    final String? normalized = law?.trim();
    _stopAudio();
    setState(() {
      _filterLaw = (normalized == null || normalized.isEmpty)
          ? null
          : normalized;
      _selectedLaw = null;
      _selectedIndex = 0;
      _selectionNotice = null;
    });
  }

  void _selectIndex(int index) {
    _stopAudio();
    setState(() {
      _selectedIndex = index;
      _selectionNotice = null;
    });
  }

  /// Berpindah ke ayat berikutnya/sebelumnya yang masih cocok dengan filter
  /// hukum aktif. Audio selalu berhenti lebih dulu agar tidak ada murottal
  /// ayat lama yang berlanjut di ayat baru.
  void _navigateLawVerse(int delta) {
    if (_filterLaw == null) {
      return;
    }
    final List<TajwidItem> items = _byLaw ? _lawItems : _filteredScope;
    final int? target = TajwidLawNavigation(
      index: _selectedIndex,
      total: items.length,
    ).target(delta);
    if (target == null) {
      return;
    }
    _stopAudio();
    setState(() => _selectedIndex = target);
  }

  void _setTestMode(bool value) {
    _stopAudio();
    setState(() => _testMode = value);
  }

  /// Berpindah ke ayat contoh lain untuk hukum yang sedang dipelajari.
  void _openExample(String verseId, String law) {
    final QuranVerse? target = _versesById[verseId];
    if (target == null) {
      return;
    }
    _stopAudio();
    setState(() {
      _applyJuzValues(target.juz);
      _surah = target.surah;
      _byLaw = true;
      // Tautan contoh menunjuk ayat konkret; filter lama tidak boleh
      // menyembunyikan ayat tujuan.
      _filterLaw = null;
      _selectedLaw = law;
      _selectionNotice = null;
      final int index = _lawItems.indexWhere(
        (TajwidItem candidate) => candidate.verseId == verseId,
      );
      _selectedIndex = index < 0 ? 0 : index;
    });
  }

  Widget? _buildExampleLinks(TajwidItem item, QuranVerse verse) {
    final String? law = _activeLaw;
    if (law == null) {
      return null;
    }
    final List<String> examples = TajwidCatalog.examplesFor(law)
        .where((String id) => id != verse.id && _versesById.containsKey(id))
        .take(3)
        .toList();
    if (examples.isEmpty) {
      return null;
    }
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            _l10n.tajwidOtherExamples(law),
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 2),
          Text(
            _l10n.tajwidOtherExamplesDesc,
            style: TextStyle(
              fontSize: 11,
              height: 1.4,
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: <Widget>[
              for (final String id in examples)
                ActionChip(
                  key: ValueKey<String>('tajwid-example-$id'),
                  avatar: const Icon(Icons.menu_book, size: 16),
                  label: Text(_versesById[id]?.reference ?? id),
                  onPressed: () => _openExample(id, law),
                ),
            ],
          ),
        ],
      ),
    );
  }

  void _startQuiz() {
    final List<TajwidQuizQuestion> questions = TajwidQuizBuilder.build(
      items: _allItems,
      availableVerseIds: _versesById.keys.toSet(),
    );
    if (questions.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(_l10n.tajwidNotEnoughVerses)));
      return;
    }
    _stopAudio();
    setState(() {
      _quizQuestions = questions;
      _quizIndex = 0;
      _quizChoice = null;
      _quizCorrect = 0;
      _quizWrong = <TajwidQuizWrongAnswer>[];
      _quizFinished = false;
      _quizStarted = true;
      _quizSaving = false;
    });
    _scrollQuizToTop();
  }

  void _exitQuiz() {
    _stopAudio();
    setState(() {
      _quizStarted = false;
      _quizFinished = false;
      _quizChoice = null;
      _quizIndex = 0;
      _quizCorrect = 0;
      _quizSaving = false;
      _quizWrong = <TajwidQuizWrongAnswer>[];
      _quizQuestions = const <TajwidQuizQuestion>[];
    });
  }

  Future<void> _answerQuiz(String choice) async {
    if (_quizSaving ||
        _quizChoice != null ||
        _quizIndex >= _quizQuestions.length) {
      return;
    }
    final TajwidQuizQuestion question = _quizQuestions[_quizIndex];
    final QuranVerse? verse = _versesById[question.verseId];
    final bool correct = choice == question.law;
    setState(() {
      _quizChoice = choice;
      _quizSaving = true;
      if (correct) {
        _quizCorrect++;
      } else {
        _quizWrong = <TajwidQuizWrongAnswer>[
          ..._quizWrong,
          TajwidQuizWrongAnswer(
            questionNumber: _quizIndex + 1,
            question: question,
            selectedLaw: choice,
          ),
        ];
      }
    });
    try {
      if (verse != null) {
        await _repository?.recordSession(
          kind: 'tajwid',
          contentKey: 'tajwid:${question.verseId}',
          title: '${verse.reference} · ${question.law}',
          score: correct ? 3 : 1,
          juz: verse.juz,
          surah: verse.surah,
          ayah: verse.ayah,
        );
        widget.onProgressChanged?.call();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(_l10n.quranSaveProgressFailed('$e'))),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _quizSaving = false);
      }
    }
  }

  void _retryWrongQuiz() {
    final TajwidQuizReview review = TajwidQuizReview(wrongAnswers: _quizWrong);
    if (review.isEmpty) {
      return;
    }
    _stopAudio();
    setState(() {
      _quizQuestions = review.retryQuestions;
      _quizIndex = 0;
      _quizChoice = null;
      _quizCorrect = 0;
      _quizWrong = <TajwidQuizWrongAnswer>[];
      _quizFinished = false;
      _quizStarted = true;
      _quizSaving = false;
    });
    _scrollQuizToTop();
  }

  void _nextQuizQuestion() {
    if (_quizChoice == null || _quizSaving) {
      return;
    }
    // Soal berikutnya memakai ayat lain; murottal soal lama tidak boleh
    // berlanjut tanpa indikator yang menyertainya.
    _stopAudio();
    if (_quizIndex >= _quizQuestions.length - 1) {
      setState(() => _quizFinished = true);
      return;
    }
    setState(() {
      _quizIndex++;
      _quizChoice = null;
    });
  }

  Widget _buildQuiz(ColorScheme scheme) {
    if (_quizFinished) {
      final TajwidQuizReview review = TajwidQuizReview(
        wrongAnswers: _quizWrong,
      );
      final TajwidQuizOutcome outcome = TajwidQuizOutcome(
        correct: _quizCorrect,
        total: _quizQuestions.length,
        wrong: review.wrongCount,
      );
      final int wrong = outcome.wrong;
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
                    child: Icon(
                      Icons.quiz_outlined,
                      color: scheme.primary,
                      size: 32,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    _l10n.tajwidQuizDone,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _l10n.tajwidQuizSummary(
                      outcome.correct,
                      outcome.total,
                      outcome.wrong,
                    ),
                    key: const ValueKey<String>('tajwid-quiz-result'),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    key: const ValueKey<String>('tajwid-quiz-summary-metrics'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.primaryContainer.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            children: <Widget>[
                              Text(
                                '${outcome.accuracyPercent}%',
                                key: const ValueKey<String>(
                                  'tajwid-quiz-accuracy',
                                ),
                                style: TextStyle(
                                  fontSize: 23,
                                  fontWeight: FontWeight.w900,
                                  color: scheme.primary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _l10n.tajwidQuizAccuracy,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                _l10n.tajwidQuizCorrectCount(
                                  outcome.correct,
                                  outcome.total,
                                ),
                                key: const ValueKey<String>(
                                  'tajwid-quiz-correct-count',
                                ),
                                style: TextStyle(
                                  fontSize: 11,
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          width: 1,
                          height: 48,
                          color: scheme.outlineVariant,
                        ),
                        Expanded(
                          child: Column(
                            children: <Widget>[
                              Text(
                                '$wrong',
                                key: const ValueKey<String>(
                                  'tajwid-quiz-wrong-summary',
                                ),
                                style: TextStyle(
                                  fontSize: 23,
                                  fontWeight: FontWeight.w900,
                                  color: wrong == 0
                                      ? scheme.primary
                                      : scheme.error,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _l10n.tajwidQuizWrongStat,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                _l10n.tajwidQuizWrongCount(outcome.wrong),
                                key: const ValueKey<String>(
                                  'tajwid-quiz-wrong-count',
                                ),
                                style: TextStyle(
                                  fontSize: 11,
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (!review.isEmpty) ...<Widget>[
                    const SizedBox(height: 16),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        _l10n.tajwidQuizWrongTitle(review.wrongCount),
                        key: const ValueKey<String>('tajwid-quiz-wrong-title'),
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    for (final TajwidQuizWrongAnswer answer
                        in review.wrongAnswers)
                      Container(
                        key: ValueKey<String>(
                          'tajwid-quiz-wrong-${answer.questionNumber}',
                        ),
                        width: double.infinity,
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: scheme.errorContainer.withValues(alpha: 0.35),
                          borderRadius: BorderRadius.circular(13),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              _l10n.tajwidQuizQuestionRef(
                                answer.questionNumber,
                                _versesById[answer.question.verseId]
                                        ?.reference ??
                                    answer.question.verseId,
                              ),
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              _l10n.tajwidQuizTargetAnswer(
                                answer.targetLaw,
                                answer.selectedLaw,
                              ),
                              style: TextStyle(
                                fontSize: 12,
                                height: 1.4,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              answer.question.readingTip == null
                                  ? _l10n.tajwidReadingTipUnavailable
                                  : _l10n.tajwidReadingTip(
                                      answer.question.readingTip!,
                                    ),
                              style: TextStyle(
                                fontSize: 11.5,
                                height: 1.45,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                  const SizedBox(height: 18),
                  if (!review.isEmpty) ...<Widget>[
                    FilledButton.tonalIcon(
                      key: const ValueKey<String>('tajwid-quiz-retry-wrong'),
                      onPressed: _retryWrongQuiz,
                      icon: const Icon(Icons.replay),
                      label: Text(_l10n.tajwidQuizRetryWrong(wrong)),
                    ),
                    const SizedBox(height: 8),
                  ],
                  FilledButton.icon(
                    key: const ValueKey<String>('tajwid-quiz-restart'),
                    onPressed: _startQuiz,
                    icon: const Icon(Icons.replay),
                    label: Text(_l10n.tajwidQuizRestart),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton(
                    key: const ValueKey<String>('tajwid-quiz-exit'),
                    onPressed: _exitQuiz,
                    child: Text(_l10n.tajwidQuizBack),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }
    if (_quizQuestions.isEmpty || _quizIndex >= _quizQuestions.length) {
      return Center(child: Text(_l10n.tajwidQuizUnavailable));
    }
    final TajwidQuizQuestion question = _quizQuestions[_quizIndex];
    final QuranVerse? verse = _versesById[question.verseId];
    if (verse == null) {
      return Center(child: Text(_l10n.tajwidQuizVerseMissing));
    }
    final bool answered = _quizChoice != null;
    final bool correct = _quizChoice == question.law;
    return ListView(
      key: const PageStorageKey<String>('tajwid-quiz-list'),
      controller: _quizScroll,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: <Widget>[
        StudyFlowHeader(
          eyebrow: _l10n.tajwidQuizEyebrow,
          title: _l10n.tajwidQuizHeading,
          onBack: _exitQuiz,
        ),
        const SizedBox(height: 12),
        Row(
          children: <Widget>[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: scheme.primaryContainer,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                _l10n.tajwidQuizProgress(_quizIndex + 1, _quizQuestions.length),
                key: const ValueKey<String>('tajwid-quiz-progress'),
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                  color: scheme.onPrimaryContainer,
                ),
              ),
            ),
            const Spacer(),
            Text(
              _l10n.tajwidQuizCorrectTally(_quizCorrect),
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: scheme.primary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Card(
          key: const ValueKey<String>('tajwid-quiz-prompt'),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
            child: Column(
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
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: scheme.primary.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: QuranArabicText(
                    verse: verse,
                    showTajwid: answered,
                    tajwidDetailEnabled: answered,
                    fontSize: widget.settings.arabicFontSize,
                    maxHeight: 240,
                    mutedRules: TajwidLawRules.mutedFor(
                      widget.settings.tajwidLawToggles,
                    ),
                  ),
                ),
                if (!answered) ...<Widget>[
                  const SizedBox(height: 10),
                  Text(
                    _l10n.tajwidQuizHiddenNote,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.5,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        for (final String law in question.options) ...<Widget>[
          OutlinedButton(
            key: ValueKey<String>('tajwid-quiz-option-$law'),
            onPressed: answered || _quizSaving ? null : () => _answerQuiz(law),
            style: OutlinedButton.styleFrom(
              alignment: Alignment.centerLeft,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
              backgroundColor: !answered
                  ? null
                  : law == question.law
                  ? QFlowSemanticColors.of(context).success
                        .withValues(alpha: 0.12)
                  : law == _quizChoice
                  ? scheme.errorContainer
                  : null,
              side: BorderSide(
                color: answered && law == question.law
                    ? QFlowSemanticColors.of(context).success
                    : answered && law == _quizChoice
                    ? scheme.error
                    : scheme.outlineVariant,
              ),
            ),
            child: Row(
              children: <Widget>[
                Expanded(child: Text(law)),
                if (answered && law == question.law)
                  const Icon(Icons.check_circle, size: 18),
                if (answered && law == _quizChoice && law != question.law)
                  Icon(Icons.cancel, size: 18, color: scheme.error),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
        if (answered) ...<Widget>[
          Container(
            key: const ValueKey<String>('tajwid-quiz-feedback'),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: correct
                  ? QFlowSemanticColors.of(context).success
                        .withValues(alpha: 0.08)
                  : scheme.errorContainer.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  correct
                      ? _l10n.tajwidAnswerCorrect(question.law)
                      : _l10n.tajwidAnswerWrong(question.law),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _l10n.tajwidSummary(question.law),
                  style: const TextStyle(fontSize: 12.5, height: 1.45),
                ),
                const SizedBox(height: 3),
                Text(
                  question.note,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.45,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                if (question.readingTip != null) ...<Widget>[
                  const SizedBox(height: 8),
                  Text(
                    _l10n.tajwidReadingTip(question.readingTip!),
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.45,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 10),
          FilledButton.icon(
            key: const ValueKey<String>('tajwid-quiz-next'),
            onPressed: _quizSaving ? null : _nextQuizQuestion,
            icon: _quizSaving
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.arrow_forward),
            label: Text(
              _quizIndex >= _quizQuestions.length - 1
                  ? _l10n.tajwidSeeResult
                  : _l10n.tajwidNextQuestion,
            ),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    if (_initializing) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: <Widget>[
          StudyFlowHeader(
            eyebrow: _l10n.tajwidEyebrow,
            title: _l10n.tajwidSetupTitle,
            onBack: widget.onBack,
          ),
          const SizedBox(height: 60),
          const Center(child: CircularProgressIndicator()),
          const SizedBox(height: 14),
          Text(
            _l10n.tajwidPreparing,
            textAlign: TextAlign.center,
            style: TextStyle(color: scheme.onSurfaceVariant),
          ),
        ],
      );
    }

    final List<String> surahs = _surahs;
    final List<TajwidItem> scope = _filteredScope;
    final TajwidItem? item = _item;
    final QuranVerse? verse = _verse;
    final Widget? exampleLinks = !_testMode && item != null && verse != null
        ? _buildExampleLinks(item, verse)
        : null;
    final List<TajwidItem> navigationItems = _byLaw ? _lawItems : scope;
    final TajwidLawNavigation lawNavigation = TajwidLawNavigation(
      index: _selectedIndex,
      total: _filterLaw == null ? 0 : navigationItems.length,
    );
    final List<TajwidLawCount> lawCounts =
        !_testMode && item != null && verse != null
        ? _lawCountsFor(item, verse)
        : const <TajwidLawCount>[];
    final String? activeLawLabel = item == null ? null : _activeLaw ?? item.law;
    final Color? activeLawColor = activeLawLabel == null
        ? null
        : TajwidPalette.colorForLaw(scheme, activeLawLabel);

    if (_quizStarted) {
      return _buildQuiz(scheme);
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: <Widget>[
        StudyFlowHeader(
          eyebrow: _l10n.tajwidEyebrow,
          title: _l10n.tajwidSetupTitle,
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
              _corpusWarning!,
              style: TextStyle(
                fontSize: 11.5,
                height: 1.4,
                color: scheme.onErrorContainer,
              ),
            ),
          ),
        ],
        if (_selectionNotice != null) ...<Widget>[
          const SizedBox(height: 10),
          Container(
            key: const ValueKey<String>('tajwid-selection-notice'),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: scheme.secondaryContainer.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              _selectionNotice!,
              style: TextStyle(
                fontSize: 11.5,
                height: 1.4,
                color: scheme.onSecondaryContainer,
              ),
            ),
          ),
        ],
        const SizedBox(height: 14),
        Text(
          _l10n.quranSelectJuz,
          style: Theme.of(context).textTheme.labelMedium,
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: <Widget>[
            for (final int juz in _juzOptions)
              ChoiceChip(
                label: Text(_l10n.quranJuzChip(juz)),
                selected: _juz == juz,
                onSelected: (_) => _selectJuz(juz),
              ),
          ],
        ),
        const SizedBox(height: 12),
        InputDecorator(
          decoration: InputDecoration(labelText: _l10n.quranSelectSurah),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              isExpanded: true,
              value: _surah,
              items: <DropdownMenuItem<String>>[
                for (final String surah in surahs)
                  DropdownMenuItem<String>(value: surah, child: Text(surah)),
              ],
              onChanged: (String? value) {
                if (value != null) {
                  _selectSurah(value);
                }
              },
            ),
          ),
        ),
        const SizedBox(height: 12),
        _TajwidDropdown<String>(
          dropdownKey: const ValueKey<String>('tajwid-law-filter'),
          label: _l10n.tajwidFilterLaw,
          value: _filterLaw ?? '',
          items: <String>['', ...TajwidCatalog.laws],
          labelFor: (String law) => law.isEmpty ? _l10n.tajwidAllLaws : law,
          onChanged: (String law) => _selectLawFilter(law),
        ),
        const SizedBox(height: 6),
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                _filterLaw == null
                    ? _l10n.tajwidMatchCount(scope.length)
                    : _l10n.tajwidMatchCountFiltered(scope.length, _filterLaw!),
                key: const ValueKey<String>('tajwid-law-filter-count'),
                style: TextStyle(
                  fontSize: 11.5,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
            if (_filterLaw != null)
              TextButton(
                key: const ValueKey<String>('tajwid-law-filter-clear'),
                onPressed: () => _selectLawFilter(null),
                child: Text(_l10n.tajwidClearFilter),
              ),
          ],
        ),
        if (_filterLaw != null && lawNavigation.isActive) ...<Widget>[
          const SizedBox(height: 4),
          Row(
            children: <Widget>[
              Expanded(
                child: OutlinedButton.icon(
                  key: const ValueKey<String>('tajwid-law-previous'),
                  onPressed: lawNavigation.canPrevious
                      ? () => _navigateLawVerse(-1)
                      : null,
                  icon: const Icon(Icons.arrow_back, size: 17),
                  label: Text(_l10n.tajwidPrevVerse),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  key: const ValueKey<String>('tajwid-law-next'),
                  onPressed: lawNavigation.canNext
                      ? () => _navigateLawVerse(1)
                      : null,
                  icon: const Icon(Icons.arrow_forward, size: 17),
                  label: Text(_l10n.tajwidNextVerse),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${lawNavigation.total <= 0 ? _l10n.tajwidNoVerses : _l10n.tajwidLawPosition(lawNavigation.safeIndex + 1, lawNavigation.total)} · '
            '$_filterLaw',
            key: const ValueKey<String>('tajwid-law-position'),
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
        const SizedBox(height: 6),
        SegmentedButton<bool>(
          segments: <ButtonSegment<bool>>[
            ButtonSegment<bool>(
              value: false,
              label: Text(_l10n.tajwidPathVerse),
            ),
            ButtonSegment<bool>(value: true, label: Text(_l10n.tajwidPathLaw)),
          ],
          selected: <bool>{_byLaw},
          onSelectionChanged: (Set<bool> value) => _setMode(value.first),
        ),
        const SizedBox(height: 12),
        if (scope.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: Text(
                _filterLaw == null
                    ? _l10n.tajwidEmptyScope
                    : _l10n.tajwidEmptyScopeFiltered(
                        _filterLaw!,
                        _surah ?? _l10n.tajwidThisSelection,
                      ),
                key: const ValueKey<String>('tajwid-empty-scope'),
                textAlign: TextAlign.center,
                style: TextStyle(color: scheme.onSurfaceVariant, height: 1.5),
              ),
            ),
          )
        else if (!_byLaw) ...<Widget>[
          _TajwidDropdown<int>(
            label: _l10n.tajwidSelectVerse,
            value: _selectedIndex.clamp(0, scope.length - 1),
            items: <int>[for (int i = 0; i < scope.length; i++) i],
            labelFor: (int index) {
              final TajwidItem current = scope[index];
              final QuranVerse? currentVerse = _versesById[current.verseId];
              return currentVerse == null
                  ? current.verseId
                  : '${currentVerse.reference} · ${current.law}';
            },
            onChanged: _selectIndex,
          ),
        ] else ...<Widget>[
          _TajwidDropdown<String>(
            label: _l10n.tajwidSelectLaw,
            value: _effectiveLaw ?? '',
            items: _laws,
            labelFor: (String law) => law,
            onChanged: _selectLaw,
          ),
          const SizedBox(height: 10),
          _TajwidDropdown<int>(
            label: _l10n.tajwidSelectRelatedVerse,
            value: _selectedIndex.clamp(0, _lawItems.length - 1),
            items: <int>[for (int i = 0; i < _lawItems.length; i++) i],
            labelFor: (int index) {
              final QuranVerse? currentVerse =
                  _versesById[_lawItems[index].verseId];
              return currentVerse?.reference ?? _lawItems[index].verseId;
            },
            onChanged: _selectIndex,
          ),
        ],
        if (item != null && verse != null) ...<Widget>[
          const SizedBox(height: 12),
          Card(
            child: SwitchListTile(
              value: _testMode,
              onChanged: _setTestMode,
              title: Text(_l10n.tajwidTestModeTitle),
              subtitle: Text(_l10n.tajwidTestModeDesc),
              secondary: Icon(
                _testMode ? Icons.visibility_off : Icons.visibility,
                color: scheme.primary,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          verse.reference,
                          key: const ValueKey<String>(
                            'tajwid-active-reference',
                          ),
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: scheme.primary,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: _testMode
                              ? scheme.errorContainer
                              : (activeLawColor ?? scheme.primary).withValues(
                                  alpha: 0.10,
                                ),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          _testMode
                              ? _l10n.tajwidTestModeBadge
                              : activeLawLabel!,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: _testMode
                                ? scheme.onErrorContainer
                                : activeLawColor ?? scheme.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: scheme.primary.withValues(alpha: 0.05),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: QuranArabicText(
                      verse: verse,
                      showTajwid: !_testMode,
                      // Lapisan pengaman kedua: meskipun warna sudah
                      // disembunyikan, ketukan tidak boleh membuka hukum.
                      tajwidDetailEnabled: !_testMode,
                      fontSize: widget.settings.arabicFontSize,
                      maxHeight: 250,
                      mutedRules: TajwidLawRules.mutedFor(
                        widget.settings.tajwidLawToggles,
                      ),
                    ),
                  ),
                  if (widget.settings.showTranslation) ...<Widget>[
                    const SizedBox(height: 10),
                    Text(
                      verse.translation,
                      style: TextStyle(
                        fontSize: widget.settings.translationFontSize,
                        height: 1.5,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                  if (!_testMode) ...<Widget>[
                    const SizedBox(height: 12),
                    Text(
                      _l10n.tajwidSummary(_activeLaw ?? item.law),
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _noteFor(item),
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.5,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    if (TajwidCatalog.readingTipFor(_activeLaw ?? item.law) !=
                        null) ...<Widget>[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(11),
                        decoration: BoxDecoration(
                          color: scheme.primary.withValues(alpha: 0.06),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          _l10n.tajwidReadingTip(
                            _l10n.tajwidReadingTipFor(_activeLaw ?? item.law),
                          ),
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.5,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                    if (lawCounts.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 12),
                      Text(
                        _l10n.tajwidDetectedLaws,
                        key: const ValueKey<String>('tajwid-law-counts-title'),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        key: const ValueKey<String>('tajwid-law-counts'),
                        spacing: 6,
                        runSpacing: 6,
                        children: <Widget>[
                          for (final TajwidLawCount count in lawCounts)
                            _TajwidLawCountChip(
                              count: count,
                              active: count.law == (_activeLaw ?? item.law),
                            ),
                        ],
                      ),
                    ],
                  ] else ...<Widget>[
                    const SizedBox(height: 12),
                    Text(
                      _l10n.tajwidTestHiddenNote,
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.5,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: <Widget>[
              Expanded(
                child: QuranAudioButton(
                  key: ValueKey<String>('tajwid-audio-${verse.id}'),
                  db: widget.db,
                  verse: verse,
                  audioService: _qariAudio,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: StudyRecorder(
                  key: ValueKey<String>('tajwid-recorder-${verse.id}'),
                ),
              ),
            ],
          ),
          if (widget.onOpenQuran != null) ...<Widget>[
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                key: ValueKey<String>('tajwid-open-quran-${verse.id}'),
                onPressed: () => widget.onOpenQuran!(verse.id),
                icon: const Icon(Icons.auto_stories_outlined, size: 17),
                label: Text(_l10n.tajwidOpenInQuran),
              ),
            ),
          ],
          ?exampleLinks,
        ],
        const SizedBox(height: 14),
        Card(
          color: scheme.secondaryContainer.withValues(alpha: 0.45),
          child: ListTile(
            key: const ValueKey<String>('tajwid-quiz-start'),
            enabled: !_initializing,
            onTap: _startQuiz,
            leading: Icon(Icons.quiz_outlined, color: scheme.primary),
            title: Text(_l10n.tajwidQuizTitle),
            subtitle: Text(_l10n.tajwidQuizSubtitle),
            trailing: const Icon(Icons.chevron_right),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          _fullCorpus
              ? _l10n.tajwidCorpusNoteFull(_allItems.length, _juzOptions.length)
              : _l10n.tajwidCorpusNoteSample(_allItems.length),
          style: TextStyle(
            fontSize: 11,
            height: 1.45,
            color: scheme.onSurfaceVariant,
          ),
        ),
        if (!_testMode) ...<Widget>[
          const SizedBox(height: 12),
          const _TajwidLegend(),
        ],
      ],
    );
  }
}

class _TajwidDropdown<T> extends StatelessWidget {
  final Key? dropdownKey;
  final String label;
  final T value;
  final List<T> items;
  final String Function(T value) labelFor;
  final ValueChanged<T> onChanged;

  const _TajwidDropdown({
    this.dropdownKey,
    required this.label,
    required this.value,
    required this.items,
    required this.labelFor,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return InputDecorator(
      decoration: InputDecoration(labelText: label),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          key: dropdownKey,
          isExpanded: true,
          value: items.contains(value) ? value : null,
          items: <DropdownMenuItem<T>>[
            for (final T item in items)
              DropdownMenuItem<T>(
                value: item,
                child: Text(labelFor(item), overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: (T? next) {
            if (next != null) {
              onChanged(next);
            }
          },
        ),
      ),
    );
  }
}

/// Chip jumlah segmen yang memakai warna hukum yang sama dengan ayat.
class _TajwidLawCountChip extends StatelessWidget {
  final TajwidLawCount count;
  final bool active;

  const _TajwidLawCountChip({required this.count, required this.active});

  @override
  Widget build(BuildContext context) {
    final Color color = TajwidPalette.colorForLaw(
      Theme.of(context).colorScheme,
      count.law,
    );
    return Chip(
      key: ValueKey<String>('tajwid-law-count-${count.law}'),
      visualDensity: VisualDensity.compact,
      backgroundColor: color.withValues(alpha: active ? 0.10 : 0.06),
      side: BorderSide(color: color.withValues(alpha: active ? 0.75 : 0.28)),
      label: Text(
        QFlowL10n.of(context).tajwidLawCount(count.law, count.segments),
        style: TextStyle(
          fontSize: 11,
          fontWeight: active ? FontWeight.w800 : FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}

class _TajwidLegend extends StatelessWidget {
  const _TajwidLegend();

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final List<MapEntry<String, Color>> entries = <MapEntry<String, Color>>[
      MapEntry<String, Color>(
        'Mad',
        TajwidPalette.colorFor(scheme, TajwidRule.mad),
      ),
      MapEntry<String, Color>(
        'Mad Badal',
        TajwidPalette.colorFor(scheme, TajwidRule.madBadal),
      ),
      MapEntry<String, Color>(
        'Mad Munfasil',
        TajwidPalette.colorFor(scheme, TajwidRule.madMunfasil),
      ),
      MapEntry<String, Color>(
        'Ghunnah',
        TajwidPalette.colorFor(scheme, TajwidRule.ghunnah),
      ),
      MapEntry<String, Color>(
        'Ikhfa',
        TajwidPalette.colorFor(scheme, TajwidRule.ikhfa),
      ),
      MapEntry<String, Color>(
        'Izhar Halqi',
        TajwidPalette.colorFor(scheme, TajwidRule.izharHalqi),
      ),
      MapEntry<String, Color>(
        'Ikhfa Syafawi',
        TajwidPalette.colorFor(scheme, TajwidRule.ikhfaSyafawi),
      ),
      MapEntry<String, Color>(
        'Qalqalah',
        TajwidPalette.colorFor(scheme, TajwidRule.qalqalah),
      ),
      MapEntry<String, Color>(
        'Idgham',
        TajwidPalette.colorFor(scheme, TajwidRule.idgham),
      ),
      MapEntry<String, Color>(
        'Idgham Bighunnah',
        TajwidPalette.colorFor(scheme, TajwidRule.idghamBighunnah),
      ),
      MapEntry<String, Color>(
        'Iqlab',
        TajwidPalette.colorFor(scheme, TajwidRule.iqlab),
      ),
    ];
    return Wrap(
      spacing: 8,
      runSpacing: 6,
      children: <Widget>[
        for (final MapEntry<String, Color> entry in entries)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  color: entry.value,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 4),
              Text(
                entry.key,
                style: TextStyle(
                  fontSize: 10.5,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
      ],
    );
  }
}
