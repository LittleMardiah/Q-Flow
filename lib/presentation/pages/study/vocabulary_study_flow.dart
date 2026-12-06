import 'dart:async';

import 'package:flutter/material.dart';

import '../../../data/corpus/qflow_corpus.dart';
import '../../../data/repositories/quran_corpus_repository.dart';
import '../../../data/repositories/study_repository_impl.dart';
import '../../../domain/entities/qflow_content.dart';
import '../../../domain/entities/settings_model.dart';
import '../../../domain/services/vocabulary_quiz.dart';
import '../../../domain/usecases/vocabulary_category_quiz.dart';
import '../../../domain/usecases/vocabulary_deck_filter.dart';
import '../../../domain/usecases/vocabulary_quiz_category_summary.dart';
import '../../../domain/usecases/vocabulary_quiz_hint.dart';
import '../../../domain/usecases/vocabulary_quiz_mode_summary.dart';
import '../../../domain/usecases/vocabulary_quiz_root_summary.dart';
import '../../../domain/usecases/vocabulary_root_quiz.dart';
import '../../../domain/usecases/vocabulary_weak_category_quiz.dart';
import '../../../domain/usecases/vocabulary_weak_mode_quiz.dart';
import '../../../domain/usecases/vocabulary_weak_review.dart';
import '../../l10n/qflow_l10n.dart';
import '../../widgets/quran_study_widgets.dart' show QFlowArabicTypography;
import '../../widgets/study_flow_header.dart';

class VocabularyStudyFlow extends StatefulWidget {
  final SettingsModel settings;
  final StudyRepositoryImpl? repository;
  final VoidCallback onBack;
  final VoidCallback onProgressChanged;

  /// Query awal dari General Search agar deck langsung terfilter.
  final String initialQuery;

  /// Item lemah dari statistik induk agar kartu murojaah langsung tersedia
  /// tanpa query ganda saat layar dibuka.
  final List<StudyWeakItem> weakItems;

  /// Korpus Quran opsional untuk menampilkan contoh ayat nyata pada kosakata.
  /// Bila null/tidak tersedia, deck dan kuis tetap berjalan tanpa blok ayat.
  final QuranCorpusRepository? corpus;

  const VocabularyStudyFlow({
    super.key,
    required this.settings,
    required this.repository,
    required this.onBack,
    required this.onProgressChanged,
    this.initialQuery = '',
    this.weakItems = const <StudyWeakItem>[],
    this.corpus,
  });

  @override
  State<VocabularyStudyFlow> createState() => _VocabularyStudyFlowState();
}

class _VocabularyStudyFlowState extends State<VocabularyStudyFlow> {
  static const int _pageSize = 4;

  QFlowL10n get _l10n => QFlowL10n.of(context);

  late final TextEditingController _query;
  final ScrollController _quizScroll = ScrollController();
  String _category = 'Semua';
  String _rootFilter = '';
  int _page = 1;
  VocabularyQuizSession? _quiz;
  VocabularyQuizAnswer? _feedback;
  bool _saving = false;
  bool _hintVisible = false;
  VocabularyQuizMode _mode = VocabularyQuizMode.wordToMeaning;
  List<VocabularyItem> _weakWords = const <VocabularyItem>[];
  int _weakLoadToken = 0;
  final Map<String, QuranVerse> _quranContexts = <String, QuranVerse>{};
  Future<void>? _quranContextsLoad;

  @override
  void initState() {
    super.initState();
    _query = TextEditingController(text: widget.initialQuery);
    _weakWords = _mapWeakWords(widget.weakItems);
    unawaited(_loadWeakWords());
  }

  /// Memuat rujukan ayat hanya saat detail/kuis benar-benar dibuka.
  /// Pemuatan di latar saat layar dibuka menyisakan query korpus yang belum
  /// selesai ketika pengguna langsung berpindah layar.
  Future<void> _ensureQuranContexts() {
    final Future<void>? existing = _quranContextsLoad;
    if (existing != null) {
      return existing;
    }
    final Future<void> load = _loadQuranContexts();
    _quranContextsLoad = load;
    return load;
  }

  /// Memuat ayat rujukan yang benar-benar ada di korpus aktif. Id yang tidak
  /// ditemukan (mis. korpus sampel) tidak menghasilkan blok ayat palsu.
  Future<void> _loadQuranContexts() async {
    final QuranCorpusRepository? corpus = widget.corpus;
    if (corpus == null) {
      return;
    }
    try {
      await corpus.initialize();
      final Set<String> ids = <String>{
        for (final VocabularyItem item in QFlowCorpus.vocabulary)
          if (item.hasQuranContext) item.quranVerseId,
      };
      final List<QuranVerse> verses = await corpus.versesByIds(ids);
      if (!mounted) {
        return;
      }
      setState(() {
        _quranContexts
          ..clear()
          ..addEntries(
            verses.map(
              (QuranVerse verse) =>
                  MapEntry<String, QuranVerse>(verse.id, verse),
            ),
          );
      });
    } catch (_) {
      // Rujukan ayat bersifat pelengkap; kegagalan korpus tidak memblokir
      // deck, filter, kuis, maupun rekap yang sudah ada.
    }
  }

  QuranVerse? _quranContextFor(VocabularyItem item) {
    if (!item.hasQuranContext) {
      return null;
    }
    return _quranContexts[item.quranVerseId];
  }

  /// Blok rujukan ayat yang ringkas: satu label lokasi, teks ayat asli, dan
  /// terjemahan bila preferensi aktif. Tanpa tombol baru agar detail/kuis
  /// tidak menjadi lebih ramai.
  Widget _buildQuranContext(
    VocabularyItem item,
    ColorScheme scheme, {
    required String keyPrefix,
  }) {
    final QuranVerse? verse = _quranContextFor(item);
    if (verse == null) {
      return const SizedBox.shrink();
    }
    return Container(
      key: ValueKey<String>('$keyPrefix-${item.id}'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.tertiaryContainer.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: scheme.tertiary.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(Icons.menu_book_outlined, size: 16, color: scheme.tertiary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  QFlowL10n.of(context).vocabInQuran(verse.reference),
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            verse.arabic,
            textAlign: TextAlign.right,
            textDirection: TextDirection.rtl,
            style: TextStyle(
              fontFamily: QFlowArabicTypography.fontFamily,
              fontFamilyFallback: QFlowArabicTypography.fontFamilyFallback,
              fontSize: (widget.settings.arabicFontSize - 5).clamp(14, 40),
              height: 1.65,
              color: scheme.onSurface,
            ),
          ),
          if (widget.settings.showTranslation) ...<Widget>[
            const SizedBox(height: 4),
            Text(
              verse.translation,
              style: TextStyle(
                fontSize: 11.5,
                height: 1.4,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }

  @override
  void didUpdateWidget(covariant VocabularyStudyFlow oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Deck Vocabulary bisa tetap terbuka saat pengguna pindah tab lalu memilih
    // sesi lain dari Home. Terapkan pencarian baru dan buang filter/kuis lama
    // agar hasil yang tampil benar-benar milik target terbaru.
    final String next = widget.initialQuery.trim();
    if (next.isEmpty || next == oldWidget.initialQuery.trim()) {
      return;
    }
    _query.text = widget.initialQuery;
    _query.selection = TextSelection.collapsed(offset: _query.text.length);
    setState(() {
      _quiz = null;
      _feedback = null;
      _saving = false;
      _hintVisible = false;
      _category = VocabularyDeckFilter.allCategories;
      _rootFilter = '';
      _page = 1;
    });
    FocusScope.of(context).unfocus();
  }

  List<VocabularyItem> _mapWeakWords(List<StudyWeakItem> items) {
    final Set<String> weakIds = items
        .where((StudyWeakItem item) => item.kind == 'vocabulary')
        .map((StudyWeakItem item) => item.contentKey)
        .toSet();
    return QFlowCorpus.vocabulary
        .where((VocabularyItem item) => weakIds.contains(item.id))
        .toList(growable: false);
  }

  /// Ambil kata yang evaluasi terakhirnya perlu diulang dari seluruh riwayat,
  /// lalu petakan ke korpus aktif. Kartu ini menghubungkan statistik Study
  /// dengan latihan langsung tanpa query per kata.
  Future<void> _loadWeakWords() async {
    final StudyRepositoryImpl? repository = widget.repository;
    if (repository == null) {
      return;
    }
    // Jawaban/keluar beruntun memicu beberapa pembacaan statistik. Hanya hasil
    // terbaru yang boleh menimpa daftar kata lemah agar angka tidak mundur.
    final int token = ++_weakLoadToken;
    try {
      final StudyProgressStats stats = await repository.getStats();
      final List<VocabularyItem> words = _mapWeakWords(stats.weakItems);
      if (mounted && token == _weakLoadToken) {
        setState(() => _weakWords = words);
      }
    } catch (_) {
      // Statistik tambahan tidak boleh memblokir deck utama.
    }
  }

  @override
  void dispose() {
    _query.dispose();
    _quizScroll.dispose();
    super.dispose();
  }

  void _scrollQuizToTop() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_quizScroll.hasClients) {
        _quizScroll.jumpTo(0);
      }
    });
  }

  VocabularyDeckFilter get _deckFilter => VocabularyDeckFilter(
    category: _category,
    query: _query.text,
    root: _rootFilter,
  );

  List<VocabularyItem> get _filtered =>
      _deckFilter.apply(QFlowCorpus.vocabulary);

  /// Reset gabungan agar kategori dan query tidak tertinggal setengah jalan.
  void _resetDeckFilters() {
    _query.clear();
    setState(() {
      _category = VocabularyDeckFilter.allCategories;
      _rootFilter = '';
      _page = 1;
    });
  }

  /// Isi filter dengan akar kata persis, lepas kategori yang mungkin
  /// menyembunyikan anggota rumpun dari kategori lain, lalu tampilkan hasilnya.
  void _searchRoot(VocabularyItem item) {
    if (!item.hasRoot) {
      return;
    }
    _openRootInDeck(item.root);
  }

  /// Tutup hasil kuis bila sedang terbuka, lalu buka deck dengan filter akar
  /// eksak. Jumlah kata yang cocok ikut ditampilkan pada label dan snackbar.
  void _openRootInDeck(String root) {
    if (root.trim().isEmpty) {
      return;
    }
    final VocabularyDeckFilter filter = VocabularyDeckFilter.forRoot(root);
    final int count = filter.apply(QFlowCorpus.vocabulary).length;
    final bool closingQuiz = _quiz != null;
    _query.text = filter.query;
    _query.selection = TextSelection.collapsed(offset: filter.query.length);
    setState(() {
      _quiz = null;
      _feedback = null;
      _saving = false;
      _hintVisible = false;
      _category = filter.category;
      _rootFilter = filter.root;
      _page = 1;
    });
    if (closingQuiz) {
      widget.onProgressChanged();
      unawaited(_loadWeakWords());
    }
    FocusScope.of(context).unfocus();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(_l10n.vocabSameRootSnackbar(count, filter.root)),
        ),
      );
  }

  void _showQuizGuidance(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  /// Sesi dibangun lebih dulu, baru state diubah. Dengan begitu kegagalan
  /// pembentukan soal (kandidat/pengecoh kurang, akar tidak valid) tidak
  /// meninggalkan mode atau sesi lama dalam keadaan setengah berubah.
  void _startQuiz(
    List<VocabularyItem> targets, {
    int? seed,
    VocabularyQuizMode? mode,
  }) {
    final VocabularyQuizMode quizMode = mode ?? _mode;
    if (targets.isEmpty) {
      _showQuizGuidance(_l10n.vocabNoWordsForQuiz);
      return;
    }
    final bool hasRootTarget = targets.any(
      (VocabularyItem item) => item.hasRoot,
    );
    if (quizMode == VocabularyQuizMode.root && !hasRootTarget) {
      _showQuizGuidance(_l10n.vocabNoRootsForQuiz);
      return;
    }
    final VocabularyQuizSession session;
    try {
      session = VocabularyQuizSession.build(
        targets: targets,
        pool: QFlowCorpus.vocabulary,
        mode: quizMode,
        seed: seed,
      );
    } on ArgumentError {
      _showQuizGuidance(
        quizMode == VocabularyQuizMode.root
            ? _l10n.vocabRootQuizNeedsFourRoots
            : _l10n.vocabQuizNeedsFourWords,
      );
      return;
    }
    setState(() {
      _mode = quizMode;
      _quiz = session;
      _feedback = null;
      _saving = false;
      _hintVisible = false;
    });
    _scrollQuizToTop();
  }

  void _exitQuiz() {
    if (_quiz == null) {
      widget.onBack();
      return;
    }
    setState(() {
      _quiz = null;
      _feedback = null;
      _saving = false;
      _hintVisible = false;
    });
    widget.onProgressChanged();
    unawaited(_loadWeakWords());
  }

  Future<void> _answerQuestion(int optionIndex) async {
    final VocabularyQuizSession? session = _quiz;
    if (session == null || _saving) {
      return;
    }
    final VocabularyQuizAnswer? answer = session.answer(optionIndex);
    if (answer == null) {
      return;
    }
    setState(() {
      _feedback = answer;
      _saving = true;
    });
    // Mulai muat rujukan setelah umpan balik tampil; jawaban tidak boleh
    // tertahan oleh query korpus. Blok ayat muncul lewat setState saat siap.
    unawaited(_ensureQuranContexts());
    try {
      await widget.repository?.recordSession(
        kind: 'vocabulary',
        contentKey: answer.question.target.id,
        title: answer.question.target.word,
        score: answer.isCorrect ? 3 : 1,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(_l10n.vocabAnswerSaveFailed('$e'))),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  void _nextQuestion() {
    final VocabularyQuizSession? session = _quiz;
    if (session == null || _saving) {
      return;
    }
    if (!session.hasAnsweredCurrent) {
      return;
    }
    bool finished = false;
    setState(() {
      session.next();
      _feedback = null;
      // Petunjuk hanya berlaku untuk soal yang sedang tampil; soal berikutnya
      // kembali menyembunyikan akar/kategori agar tidak membocorkan jawaban.
      _hintVisible = false;
      finished = session.isFinished;
    });
    _scrollQuizToTop();
    if (finished) {
      widget.onProgressChanged();
    }
  }

  void _restartMissed() {
    final VocabularyQuizSession? session = _quiz;
    if (session == null || session.missed.isEmpty || _saving) {
      return;
    }
    final VocabularyQuizSession? retry = session.tryRestartMissed();
    if (retry == null) {
      // Penjaga terakhir: retry tidak boleh menyisakan petunjuk atau feedback
      // soal lama ketika pilihan soal tidak lagi dapat dibentuk.
      setState(() {
        _feedback = null;
        _hintVisible = false;
      });
      _showQuizGuidance(_l10n.vocabMissedRetryImpossible);
      return;
    }
    setState(() {
      _quiz = retry;
      _feedback = null;
      _saving = false;
      _hintVisible = false;
    });
    _scrollQuizToTop();
  }

  Future<void> _practise(VocabularyItem item) async {
    await _ensureQuranContexts();
    if (!mounted) {
      return;
    }
    final int? score = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (BuildContext context) {
        final ColorScheme scheme = Theme.of(context).colorScheme;
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        item.word,
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                    ),
                    Chip(
                      label: Text(
                        QFlowL10n.of(context).vocabCategoryLabel(item.category),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  item.arabic,
                  textAlign: TextAlign.right,
                  textDirection: TextDirection.rtl,
                  style: TextStyle(
                    fontFamily: QFlowArabicTypography.fontFamily,
                    fontFamilyFallback:
                        QFlowArabicTypography.fontFamilyFallback,
                    fontSize: widget.settings.arabicFontSize,
                    height: 1.7,
                    color: scheme.primary,
                  ),
                ),
                if (item.hasRoot) ...<Widget>[
                  const SizedBox(height: 8),
                  Text(
                    QFlowL10n.of(context).vocabHintRoot(item.root),
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      key: ValueKey<String>(
                        'vocab-root-search-detail-${item.id}',
                      ),
                      onPressed: () => Navigator.of(context).pop(-1),
                      icon: const Icon(Icons.account_tree_outlined, size: 16),
                      label: Text(QFlowL10n.of(context).vocabSearchSameRoot),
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
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Text(
                        item.exampleArabic,
                        textAlign: TextAlign.right,
                        textDirection: TextDirection.rtl,
                        style: TextStyle(
                          fontFamily: QFlowArabicTypography.fontFamily,
                          fontFamilyFallback:
                              QFlowArabicTypography.fontFamilyFallback,
                          fontSize: widget.settings.arabicFontSize - 4,
                          height: 1.7,
                        ),
                      ),
                      if (widget.settings.showTranslation) ...<Widget>[
                        const SizedBox(height: 8),
                        Text(
                          item.exampleTranslation,
                          style: TextStyle(
                            fontSize: widget.settings.translationFontSize,
                            height: 1.5,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (_quranContextFor(item) != null) ...<Widget>[
                  const SizedBox(height: 10),
                  _buildQuranContext(
                    item,
                    scheme,
                    keyPrefix: 'vocab-quran-context',
                  ),
                ],
                const SizedBox(height: 18),
                Text(
                  QFlowL10n.of(context).vocabHowIsRecall,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 8),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(context).pop(1),
                        child: Text(
                          QFlowL10n.of(context).vocabScoreNeedsReview,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton(
                        onPressed: () => Navigator.of(context).pop(3),
                        child: Text(QFlowL10n.of(context).vocabScoreFluent),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
    if (!mounted || score == null) {
      return;
    }
    if (score == -1) {
      _searchRoot(item);
      return;
    }
    try {
      await widget.repository?.recordSession(
        kind: 'vocabulary',
        contentKey: item.id,
        title: item.word,
        score: score,
      );
      widget.onProgressChanged();
      await _loadWeakWords();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              score == 1
                  ? _l10n.vocabMarkedNeedsReview(item.word)
                  : _l10n.vocabMarkedFluent(item.word),
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(_l10n.quranSaveProgressFailed('$e'))),
        );
      }
    }
  }

  Widget _buildQuiz(BuildContext context, VocabularyQuizSession session) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    if (session.isFinished) {
      return _buildQuizSummary(context, session);
    }
    final VocabularyQuizQuestion question = session.current;
    final VocabularyQuizAnswer? feedback = _feedback;
    final bool answered = feedback != null;
    final double progress =
        (session.index + (session.hasAnsweredCurrent ? 1 : 0)) / session.total;

    // Daftar soal hanya berisi belasan widget, jadi seluruh opsi sengaja
    // dibangun langsung. Ini menjaga opsi yang benar tetap ada di pohon widget
    // saat pengguna/tes menggulir, tanpa risiko jendela lazy-build ListView.
    return SingleChildScrollView(
      controller: _quizScroll,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          StudyFlowHeader(
            eyebrow: _l10n.vocabQuizHeader,
            title: _l10n.vocabModeTitle(question.mode.name),
            onBack: _exitQuiz,
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  _l10n.vocabQuizProgress(session.index + 1, session.total),
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  _l10n.vocabQuizCorrect(session.correctCount),
                  textAlign: TextAlign.end,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: scheme.primary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(value: progress, minHeight: 6),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(
                    _l10n.vocabModePrompt(question.mode.name),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  if (question.mode ==
                      VocabularyQuizMode.sentenceMeaning) ...<Widget>[
                    const SizedBox(height: 10),
                    Center(
                      child: Container(
                        key: const ValueKey<String>('quiz-sentence-target'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: scheme.primaryContainer,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          question.target.arabic,
                          textDirection: TextDirection.rtl,
                          style: TextStyle(
                            fontFamily: QFlowArabicTypography.fontFamily,
                            fontFamilyFallback:
                                QFlowArabicTypography.fontFamilyFallback,
                            fontSize: widget.settings.arabicFontSize - 1,
                            fontWeight: FontWeight.w700,
                            color: scheme.onPrimaryContainer,
                          ),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  Text(
                    question.promptText,
                    key: const ValueKey<String>('quiz-prompt'),
                    textAlign: TextAlign.center,
                    textDirection: question.promptIsArabic
                        ? TextDirection.rtl
                        : null,
                    style: question.promptIsArabic
                        ? TextStyle(
                            fontFamily: QFlowArabicTypography.fontFamily,
                            fontFamilyFallback:
                                QFlowArabicTypography.fontFamilyFallback,
                            fontSize:
                                question.mode ==
                                    VocabularyQuizMode.sentenceMeaning
                                ? widget.settings.arabicFontSize
                                : widget.settings.arabicFontSize + 6,
                            height: 1.7,
                            color: scheme.primary,
                          )
                        : TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.w800,
                            height: 1.35,
                            color: scheme.primary,
                          ),
                  ),
                  // Kategori dipindah ke petunjuk opsional pada dua mode arah
                  // kata agar tidak membocorkan jawaban secara default.
                  if (!VocabularyQuizHint.supportsMode(
                    question.mode,
                  )) ...<Widget>[
                    const SizedBox(height: 4),
                    Text(
                      _l10n.vocabCategoryLabel(question.target.category),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (VocabularyQuizHint.supportsMode(question.mode)) ...<Widget>[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                key: const ValueKey<String>('quiz-root-hint-toggle'),
                onPressed: () => setState(() => _hintVisible = !_hintVisible),
                icon: Icon(
                  _hintVisible ? Icons.lightbulb : Icons.lightbulb_outline,
                  size: 17,
                ),
                label: Text(
                  _hintVisible ? _l10n.vocabHideHint : _l10n.vocabShowHint,
                ),
              ),
            ),
            if (_hintVisible)
              Container(
                key: const ValueKey<String>('quiz-root-hint'),
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                decoration: BoxDecoration(
                  color: scheme.secondaryContainer.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    for (final String line in <String>[
                      question.target.hasRoot
                          ? _l10n.vocabHintRoot(question.target.root)
                          : _l10n.vocabHintRootMissing,
                      _l10n.vocabHintCategory(
                        _l10n.vocabCategoryLabel(question.target.category),
                      ),
                    ])
                      Text(
                        line,
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.45,
                          fontWeight: FontWeight.w600,
                          color: scheme.onSecondaryContainer,
                        ),
                      ),
                  ],
                ),
              ),
          ],
          const SizedBox(height: 10),
          for (int i = 0; i < question.options.length; i++) ...<Widget>[
            _QuizOptionButton(
              item: question.options[i],
              label: question.optionLabel(question.options[i]),
              answered: answered,
              isTarget: question.isCorrectSelection(question.options[i]),
              isSelected: feedback?.selected.id == question.options[i].id,
              showArabic: question.optionsShowArabic,
              onPressed: answered ? null : () => _answerQuestion(i),
            ),
            const SizedBox(height: 8),
          ],
          if (feedback != null) ...<Widget>[
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: feedback.isCorrect
                    ? scheme.primaryContainer.withValues(alpha: 0.55)
                    : scheme.errorContainer.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(
                    feedback.isCorrect
                        ? question.mode == VocabularyQuizMode.root
                              ? _l10n.vocabAnswerCorrectRoot(
                                  question.target.root,
                                )
                              : _l10n.vocabAnswerCorrectWord(
                                  question.target.word,
                                )
                        : switch (question.mode) {
                            VocabularyQuizMode.wordToMeaning =>
                              _l10n.vocabAnswerWrongMeaning(
                                question.target.word,
                              ),
                            VocabularyQuizMode.sentenceMeaning =>
                              _l10n.vocabAnswerWrongSentence(
                                question.target.word,
                              ),
                            VocabularyQuizMode.meaningToWord =>
                              _l10n.vocabAnswerWrongWord(
                                question.target.word,
                                question.target.arabic,
                              ),
                            VocabularyQuizMode.root =>
                              _l10n.vocabAnswerWrongRoot(question.target.root),
                          },
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    question.target.arabic,
                    key: const ValueKey<String>('quiz-feedback-arabic'),
                    textAlign: TextAlign.right,
                    textDirection: TextDirection.rtl,
                    style: TextStyle(
                      fontFamily: QFlowArabicTypography.fontFamily,
                      fontFamilyFallback:
                          QFlowArabicTypography.fontFamilyFallback,
                      fontSize: widget.settings.arabicFontSize - 1,
                      height: 1.6,
                      color: scheme.primary,
                    ),
                  ),
                  Text(
                    _l10n.vocabMeaningLine(question.target.word),
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (question.target.hasRoot) ...<Widget>[
                    const SizedBox(height: 4),
                    Text(
                      _l10n.vocabRootLine(question.target.root),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  Text(
                    _l10n.vocabExampleSentence,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    question.target.exampleArabic,
                    textAlign: TextAlign.right,
                    textDirection: TextDirection.rtl,
                    style: TextStyle(
                      fontFamily: QFlowArabicTypography.fontFamily,
                      fontFamilyFallback:
                          QFlowArabicTypography.fontFamilyFallback,
                      fontSize: widget.settings.arabicFontSize - 3,
                      height: 1.6,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    question.target.exampleTranslation,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: scheme.onSurfaceVariant,
                      height: 1.4,
                    ),
                  ),
                  if (_quranContextFor(question.target) != null) ...<Widget>[
                    const SizedBox(height: 8),
                    _buildQuranContext(
                      question.target,
                      scheme,
                      keyPrefix: 'quiz-quran-context',
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
            FilledButton(
              key: const ValueKey<String>('quiz-next'),
              onPressed: _saving ? null : _nextQuestion,
              child: Text(
                session.index + 1 >= session.total
                    ? _l10n.vocabSeeResult
                    : _l10n.vocabNextQuestion,
              ),
            ),
          ] else ...<Widget>[
            const SizedBox(height: 4),
            TextButton(
              onPressed: _exitQuiz,
              child: Text(_l10n.vocabEndPractice),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildQuizSummary(
    BuildContext context,
    VocabularyQuizSession session,
  ) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final int percent = session.total == 0
        ? 0
        : ((session.correctCount / session.total) * 100).round();
    final VocabularyQuizCategorySummary recap =
        VocabularyQuizCategorySummary.fromSession(session);
    final VocabularyQuizModeSummary modeRecap =
        VocabularyQuizModeSummary.fromSession(session);
    final VocabularyWeakModeFocus? weakModeFocus = VocabularyWeakModeFocus.from(
      summary: modeRecap,
      pool: QFlowCorpus.vocabulary,
    );
    final VocabularyQuizRootSummary rootRecap =
        VocabularyQuizRootSummary.fromSession(session);
    final VocabularyWeakCategoryFocus? weakFocus =
        VocabularyWeakCategoryFocus.from(
          summary: recap,
          pool: QFlowCorpus.vocabulary,
          mode: session.mode,
        );
    final VocabularyRootResult? weakestRoot = rootRecap.weakest.isEmpty
        ? null
        : rootRecap.weakest.first;
    final VocabularyRootQuizFocus? weakRootFocus = weakestRoot == null
        ? null
        : VocabularyRootQuizFocus.fromRoot(
            root: weakestRoot.root,
            pool: QFlowCorpus.vocabulary,
            mode: session.mode,
          );
    final Map<String, VocabularyCategoryQuizFocus> categoryRetryFocus =
        <String, VocabularyCategoryQuizFocus>{};
    for (final VocabularyCategoryResult row in recap.categories) {
      final VocabularyCategoryQuizFocus? focus =
          VocabularyCategoryQuizFocus.from(
            category: row.category,
            pool: QFlowCorpus.vocabulary,
            mode: session.mode,
          );
      if (focus != null) {
        categoryRetryFocus[row.category] = focus;
      }
    }
    final Map<String, VocabularyRootQuizFocus> rootRetryFocus =
        <String, VocabularyRootQuizFocus>{};
    for (final VocabularyRootResult row in rootRecap.roots) {
      final VocabularyRootQuizFocus? focus = VocabularyRootQuizFocus.fromRoot(
        root: row.root,
        pool: QFlowCorpus.vocabulary,
        mode: session.mode,
      );
      if (focus != null) {
        rootRetryFocus[row.root] = focus;
      }
    }
    final Map<String, int> rootDeckCounts = <String, int>{
      for (final VocabularyRootResult row in rootRecap.roots)
        row.root: VocabularyDeckFilter.forRoot(row.root)
            .apply(QFlowCorpus.vocabulary)
            .length,
    };
    return ListView(
      controller: _quizScroll,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: <Widget>[
        StudyFlowHeader(
          eyebrow: _l10n.vocabQuizHeader,
          title: _l10n.vocabQuizSummaryTitle,
          onBack: _exitQuiz,
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              children: <Widget>[
                Icon(
                  session.missed.isEmpty
                      ? Icons.verified_rounded
                      : Icons.refresh_rounded,
                  size: 42,
                  color: scheme.primary,
                ),
                const SizedBox(height: 10),
                Text(
                  _l10n.vocabQuizScore(session.correctCount, session.total),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 4),
                Text(
                  _l10n.vocabQuizScoreLine(percent, session.missed.length),
                  style: TextStyle(
                    fontSize: 12.5,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
        if (!modeRecap.isEmpty) ...<Widget>[
          const SizedBox(height: 10),
          Card(
            key: const ValueKey<String>('vocab-mode-recap-card'),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(15, 13, 15, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Icon(Icons.tune_rounded, size: 18, color: scheme.primary),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          _l10n.vocabModeRecapTitle,
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                      ),
                      Text(
                        _l10n.vocabModeRecapTotal(
                          modeRecap.modes.length,
                          modeRecap.totalAnswers,
                          modeRecap.totalWrong,
                        ),
                        key: const ValueKey<String>('vocab-mode-recap-total'),
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 7,
                    runSpacing: 6,
                    children: <Widget>[
                      for (final VocabularyModeResult row in modeRecap.modes)
                        Column(
                          key: ValueKey<String>(
                            'vocab-mode-recap-${row.mode.name}',
                          ),
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Chip(
                              visualDensity: VisualDensity.compact,
                              backgroundColor: row.isWeak
                                  ? scheme.errorContainer.withValues(
                                      alpha: 0.45,
                                    )
                                  : scheme.primaryContainer.withValues(
                                      alpha: 0.4,
                                    ),
                              label: Text(
                                '${_l10n.vocabModeLabel(row.mode.name)} · '
                                '${_l10n.vocabCorrectOfTotal(row.correct, row.total)}',
                                style: const TextStyle(fontSize: 11.5),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.only(left: 4, top: 2),
                              child: Text(
                                _l10n.vocabAnswerDetail(
                                  row.total,
                                  row.wrong,
                                  (row.ratio * 100).round(),
                                ),
                                key: ValueKey<String>(
                                  'vocab-mode-recap-detail-${row.mode.name}',
                                ),
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  color: row.isWeak
                                      ? scheme.error
                                      : scheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                  if (weakModeFocus != null) ...<Widget>[
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: FilledButton.tonalIcon(
                        key: const ValueKey<String>('vocab-retry-weak-mode'),
                        onPressed: () => _startQuiz(
                          weakModeFocus.targets,
                          seed: weakModeFocus.seed,
                          mode: weakModeFocus.mode,
                        ),
                        icon: const Icon(Icons.repeat_rounded, size: 17),
                        label: Text(
                          _l10n.vocabRetryWeakMode(
                            _l10n.vocabModeLabel(weakModeFocus.mode.name),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
        if (!recap.isEmpty) ...<Widget>[
          const SizedBox(height: 10),
          Card(
            key: const ValueKey<String>('vocab-recap-card'),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(15, 13, 15, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Icon(
                        Icons.category_outlined,
                        size: 18,
                        color: scheme.primary,
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          _l10n.vocabCategoryRecapTitle,
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                      ),
                      Text(
                        _l10n.vocabRecapModeLine(
                          _l10n.vocabModeLabel(session.mode.name),
                        ),
                        key: const ValueKey<String>('vocab-recap-mode'),
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _l10n.vocabCategoryRecapTotal(
                      recap.categories.length,
                      recap.totalAnswers,
                      recap.totalWrong,
                    ),
                    key: const ValueKey<String>('vocab-recap-total'),
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 7,
                    runSpacing: 6,
                    children: <Widget>[
                      for (final VocabularyCategoryResult row
                          in recap.categories)
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Chip(
                              key: ValueKey<String>(
                                'vocab-recap-${row.category}',
                              ),
                              visualDensity: VisualDensity.compact,
                              backgroundColor: row.isWeak
                                  ? scheme.errorContainer.withValues(
                                      alpha: 0.45,
                                    )
                                  : scheme.primaryContainer.withValues(
                                      alpha: 0.4,
                                    ),
                              label: Text(
                                '${_l10n.vocabCategoryLabel(row.category)} · '
                                '${_l10n.vocabCorrectOfTotal(row.correct, row.total)}',
                                style: const TextStyle(fontSize: 11.5),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.only(left: 4, top: 2),
                              child: Text(
                                _l10n.vocabAnswerDetail(
                                  row.total,
                                  row.wrong,
                                  (row.ratio * 100).round(),
                                ),
                                key: ValueKey<String>(
                                  'vocab-recap-detail-${row.category}',
                                ),
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  color: row.isWeak
                                      ? scheme.error
                                      : scheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                            if (categoryRetryFocus.containsKey(row.category))
                              TextButton.icon(
                                key: ValueKey<String>(
                                  'vocab-category-retry-${row.category}',
                                ),
                                onPressed: () {
                                  final VocabularyCategoryQuizFocus focus =
                                      categoryRetryFocus[row.category]!;
                                  _startQuiz(
                                    focus.targets,
                                    seed: focus.seed,
                                    mode: session.mode,
                                  );
                                },
                                style: TextButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                  ),
                                  minimumSize: const Size(0, 30),
                                ),
                                icon: const Icon(
                                  Icons.replay_rounded,
                                  size: 15,
                                ),
                                label: Text(
                                  _l10n.vocabRetryCategory(
                                    _l10n.vocabCategoryLabel(row.category),
                                  ),
                                  style: const TextStyle(fontSize: 10.5),
                                ),
                              ),
                          ],
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    recap.weakest.isEmpty
                        ? _l10n.vocabCategoryRecapAllCorrect
                        : _l10n.vocabCategoryRecapHint(
                            recap.weakest
                                .map(
                                  (VocabularyCategoryResult row) =>
                                      _l10n.vocabCategoryLabel(row.category),
                                )
                                .join(', '),
                          ),
                    key: const ValueKey<String>('vocab-recap-hint'),
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.4,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  if (weakFocus != null) ...<Widget>[
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: FilledButton.tonalIcon(
                        key: const ValueKey<String>(
                          'vocab-retry-weak-category',
                        ),
                        onPressed: () =>
                            _startQuiz(weakFocus.targets, seed: weakFocus.seed),
                        icon: const Icon(Icons.tune, size: 17),
                        label: Text(
                          _l10n.vocabRetryWeakCategory(
                            _l10n.vocabCategoryLabel(weakFocus.category),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
        if (session.missed.isNotEmpty) ...<Widget>[
          const SizedBox(height: 10),
          Text(
            _l10n.vocabMissedWordsTitle(session.missed.length),
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: 6),
          for (final VocabularyItem item in session.missed) ...<Widget>[
            Card(
              key: ValueKey<String>('vocab-missed-${item.id}'),
              margin: const EdgeInsets.only(bottom: 7),
              child: ListTile(
                dense: true,
                title: Text(
                  item.arabic,
                  textDirection: TextDirection.rtl,
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    fontFamily: QFlowArabicTypography.fontFamily,
                    fontFamilyFallback:
                        QFlowArabicTypography.fontFamilyFallback,
                    fontWeight: FontWeight.w700,
                    color: scheme.primary,
                  ),
                ),
                subtitle: Text(
                  _l10n.vocabMissedMeta(
                    item.word,
                    _l10n.vocabCategoryLabel(item.category),
                    item.hasRoot ? _l10n.vocabRootSuffix(item.root) : '',
                  ),
                  key: ValueKey<String>('vocab-missed-meta-${item.id}'),
                ),
              ),
            ),
          ],
          const SizedBox(height: 6),
          FilledButton.icon(
            key: const ValueKey<String>('quiz-retry-missed'),
            onPressed: _restartMissed,
            icon: const Icon(Icons.replay),
            label: Text(_l10n.vocabRetryMissed(session.missed.length)),
          ),
        ] else ...<Widget>[
          const SizedBox(height: 10),
          FilledButton.icon(
            key: const ValueKey<String>('quiz-restart'),
            onPressed: () => _startQuiz(_filtered),
            icon: const Icon(Icons.replay),
            label: Text(_l10n.vocabRepeatPractice),
          ),
        ],
        if (!rootRecap.isEmpty) ...<Widget>[
          const SizedBox(height: 10),
          Card(
            key: const ValueKey<String>('vocab-root-recap-card'),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(15, 13, 15, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Icon(
                        Icons.account_tree_outlined,
                        size: 18,
                        color: scheme.primary,
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          _l10n.vocabRootRecapTitle,
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                      ),
                      Text(
                        _l10n.vocabRootRecapTotal(
                          rootRecap.roots.length,
                          rootRecap.totalAnswers,
                          rootRecap.totalWrong,
                        ),
                        key: const ValueKey<String>('vocab-root-recap-total'),
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 7,
                    runSpacing: 6,
                    children: <Widget>[
                      for (final VocabularyRootResult row in rootRecap.roots)
                        Column(
                          key: ValueKey<String>('vocab-root-recap-${row.root}'),
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Chip(
                              visualDensity: VisualDensity.compact,
                              backgroundColor: row.isWeak
                                  ? scheme.errorContainer.withValues(
                                      alpha: 0.45,
                                    )
                                  : scheme.primaryContainer.withValues(
                                      alpha: 0.4,
                                    ),
                              label: Text(
                                '${row.root} · '
                                '${_l10n.vocabCorrectOfTotal(row.correct, row.total)}',
                                style: const TextStyle(fontSize: 11.5),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.only(left: 4, top: 2),
                              child: Text(
                                _l10n.vocabAnswerDetail(
                                  row.total,
                                  row.wrong,
                                  (row.ratio * 100).round(),
                                ),
                                key: ValueKey<String>(
                                  'vocab-root-recap-detail-${row.root}',
                                ),
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  color: row.isWeak
                                      ? scheme.error
                                      : scheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.only(left: 4, top: 1),
                              child: Text(
                                _l10n.vocabCorrectWrong(row.correct, row.wrong),
                                key: ValueKey<String>(
                                  'vocab-root-recap-answers-${row.root}',
                                ),
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: row.isWeak
                                      ? scheme.error
                                      : scheme.primary,
                                ),
                              ),
                            ),
                            if (rootRetryFocus.containsKey(row.root))
                              TextButton.icon(
                                key: ValueKey<String>(
                                  'vocab-root-retry-${row.root}',
                                ),
                                onPressed: () {
                                  final VocabularyRootQuizFocus focus =
                                      rootRetryFocus[row.root]!;
                                  _startQuiz(
                                    focus.targets,
                                    seed: focus.seed,
                                    mode: session.mode,
                                  );
                                },
                                style: TextButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                  ),
                                  minimumSize: const Size(0, 30),
                                ),
                                icon: const Icon(
                                  Icons.replay_rounded,
                                  size: 15,
                                ),
                                label: Text(
                                  _l10n.vocabRetryRoot(row.root),
                                  style: const TextStyle(fontSize: 10.5),
                                ),
                              ),
                            Tooltip(
                              message: _l10n.vocabRootFilterTooltip(
                                row.root,
                                rootDeckCounts[row.root] ?? 0,
                              ),
                              child: TextButton.icon(
                                key: ValueKey<String>(
                                  'vocab-root-view-deck-${row.root}',
                                ),
                                onPressed: () => _openRootInDeck(row.root),
                                style: TextButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                  ),
                                  minimumSize: const Size(0, 30),
                                ),
                                icon: const Icon(
                                  Icons.filter_alt_outlined,
                                  size: 15,
                                ),
                                label: Text(
                                  _l10n.vocabViewInDeck(
                                    rootDeckCounts[row.root] ?? 0,
                                  ),
                                  style: const TextStyle(fontSize: 10.5),
                                ),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    rootRecap.weakest.isEmpty
                        ? (rootRecap.isEmpty
                              ? _l10n.vocabRootRecapEmpty
                              : _l10n.vocabRootRecapAllCorrect)
                        : _l10n.vocabRootRecapHint(
                            rootRecap.weakest
                                .map((VocabularyRootResult row) => row.root)
                                .join(', '),
                          ),
                    key: const ValueKey<String>('vocab-root-recap-hint'),
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.4,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _l10n.vocabRootRecapOrderHint,
                    key: const ValueKey<String>('vocab-root-recap-order-hint'),
                    style: TextStyle(
                      fontSize: 10.5,
                      height: 1.35,
                      color: scheme.onSurfaceVariant.withValues(alpha: 0.9),
                    ),
                  ),
                  if (weakRootFocus != null) ...<Widget>[
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: FilledButton.tonalIcon(
                        key: const ValueKey<String>('vocab-retry-weak-root'),
                        onPressed: () => _startQuiz(
                          weakRootFocus.targets,
                          seed: weakRootFocus.seed,
                        ),
                        icon: const Icon(Icons.account_tree_outlined, size: 17),
                        label: Text(
                          _l10n.vocabRetryWeakRoot(weakRootFocus.root),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: 8),
        OutlinedButton(
          key: const ValueKey<String>('quiz-exit'),
          onPressed: _exitQuiz,
          child: Text(_l10n.vocabDone),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final QFlowL10n l10n = _l10n;
    final VocabularyQuizSession? quiz = _quiz;
    if (quiz != null) {
      return _buildQuiz(context, quiz);
    }
    final VocabularyWeakReviewFocus? weakReview =
        VocabularyWeakReviewFocus.from(weakWords: _weakWords, mode: _mode);
    final VocabularyDeckFilter deckFilter = _deckFilter;
    final VocabularyRootQuizFocus? rootFocus = VocabularyRootQuizFocus.from(
      filter: deckFilter,
      pool: QFlowCorpus.vocabulary,
      mode: _mode,
    );
    final VocabularyCategoryQuizFocus? categoryFocus = deckFilter.hasCategory
        ? VocabularyCategoryQuizFocus.from(
            category: _category,
            pool: QFlowCorpus.vocabulary,
            mode: _mode,
          )
        : null;
    final List<VocabularyItem> filtered = deckFilter.apply(
      QFlowCorpus.vocabulary,
    );
    final int pageCount = filtered.isEmpty
        ? 1
        : ((filtered.length + _pageSize - 1) ~/ _pageSize);
    final int page = _page.clamp(1, pageCount);
    final List<VocabularyItem> visible = filtered
        .skip((page - 1) * _pageSize)
        .take(_pageSize)
        .toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: <Widget>[
        StudyFlowHeader(
          eyebrow: l10n.vocabHeader,
          title: l10n.vocabTitle,
          onBack: widget.onBack,
        ),
        const SizedBox(height: 14),
        Row(
          children: <Widget>[
            Icon(Icons.filter_alt_outlined, size: 17, color: scheme.primary),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                l10n.vocabFilterCategory,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: <Widget>[
              for (final String category in QFlowCorpus.vocabularyCategories)
                Padding(
                  padding: const EdgeInsets.only(right: 7),
                  child: ChoiceChip(
                    key: ValueKey<String>('vocab-category-$category'),
                    label: Text(l10n.vocabCategoryLabel(category)),
                    selected: _category == category,
                    onSelected: (_) {
                      setState(() {
                        _category = category;
                        _page = 1;
                      });
                    },
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          key: const ValueKey<String>('vocab-search-field'),
          controller: _query,
          onChanged: (_) => setState(() {
            _page = 1;
            // Ketikan manual membatalkan filter akar eksak agar pengguna tetap
            // mendapat hasil pencarian bebas.
            _rootFilter = '';
          }),
          decoration: InputDecoration(
            hintText: l10n.vocabSearchHint,
            prefixIcon: const Icon(Icons.search),
            filled: true,
            fillColor: scheme.surfaceContainerLowest,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(999),
              borderSide: BorderSide(color: scheme.outlineVariant),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(999),
              borderSide: BorderSide(color: scheme.outlineVariant),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(999),
              borderSide: BorderSide(color: scheme.primary, width: 1.4),
            ),
            suffixIcon: _query.text.isEmpty
                ? null
                : IconButton(
                    tooltip: l10n.vocabClearSearch,
                    onPressed: () {
                      _query.clear();
                      setState(() {
                        _page = 1;
                        _rootFilter = '';
                      });
                    },
                    icon: const Icon(Icons.close),
                  ),
          ),
        ),
        const SizedBox(height: 4),
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                l10n.vocabMatchCount(filtered.length),
                key: const ValueKey<String>('vocab-result-count'),
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
            if (deckFilter.isActive)
              TextButton(
                key: const ValueKey<String>('vocab-filter-reset'),
                onPressed: _resetDeckFilters,
                child: Text(l10n.vocabResetFilter),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: <Widget>[
            Text(
              l10n.vocabPracticeMode,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: <Widget>[
                    for (final VocabularyQuizMode mode
                        in VocabularyQuizMode.values)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          key: ValueKey<String>(switch (mode) {
                            VocabularyQuizMode.wordToMeaning =>
                              'quiz-direction-word',
                            VocabularyQuizMode.meaningToWord =>
                              'quiz-direction-meaning',
                            VocabularyQuizMode.root => 'quiz-mode-root',
                            VocabularyQuizMode.sentenceMeaning =>
                              'quiz-mode-sentence',
                          }),
                          label: Text(l10n.vocabModeLabel(mode.name)),
                          selected: _mode == mode,
                          onSelected: (_) => setState(() => _mode = mode),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (categoryFocus != null && rootFocus == null) ...<Widget>[
          Card(
            key: const ValueKey<String>('vocab-category-quick'),
            margin: const EdgeInsets.only(bottom: 12),
            color: scheme.primaryContainer.withValues(alpha: 0.38),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(15, 14, 15, 13),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Icon(
                        Icons.bolt_outlined,
                        size: 19,
                        color: scheme.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${l10n.vocabQuickCategoryTitle} '
                          '${l10n.vocabCategoryLabel(categoryFocus.category)}',
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    l10n.vocabQuickCategoryDesc(
                      l10n.vocabCategoryLabel(categoryFocus.category),
                      categoryFocus.targets.length,
                      l10n.vocabModeLabel(_mode.name),
                      VocabularyQuizSession.defaultQuestionCount,
                    ),
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.4,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 9),
                  FilledButton.icon(
                    key: const ValueKey<String>('vocab-category-quick-start'),
                    onPressed: () => _startQuiz(
                      categoryFocus.targets,
                      seed: categoryFocus.seed,
                    ),
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: Text(l10n.vocabStartQuickQuiz),
                  ),
                ],
              ),
            ),
          ),
        ],
        if (_weakWords.isNotEmpty) ...<Widget>[
          Card(
            key: const ValueKey<String>('weak-words-card'),
            margin: const EdgeInsets.only(bottom: 12),
            color: scheme.errorContainer.withValues(alpha: 0.32),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(15, 14, 15, 13),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Icon(Icons.replay, size: 19, color: scheme.error),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          l10n.vocabWeakWordsTitle,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    l10n.vocabWeakWordsDesc(
                      _weakWords.length,
                      VocabularyQuizSession.defaultQuestionCount,
                    ),
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.4,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 9),
                  if (weakReview != null)
                    FilledButton.icon(
                      key: const ValueKey<String>('quiz-start-weak'),
                      onPressed: () =>
                          _startQuiz(weakReview.targets, seed: weakReview.seed),
                      icon: const Icon(Icons.fitness_center_rounded),
                      label: Text(
                        l10n.vocabPractiseWeakWords(
                          weakReview.targets.length <
                                  VocabularyQuizSession.defaultQuestionCount
                              ? weakReview.targets.length
                              : VocabularyQuizSession.defaultQuestionCount,
                        ),
                      ),
                    )
                  else
                    Text(
                      l10n.vocabNoWeakRootWords,
                      key: const ValueKey<String>('quiz-start-weak-empty'),
                      style: TextStyle(
                        fontSize: 11.5,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
        Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(15, 14, 15, 13),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Icon(Icons.quiz_outlined, size: 19, color: scheme.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        rootFocus == null
                            ? l10n.vocabQuizStartHint(_mode.name)
                            : '${l10n.vocabQuickRootTitle} '
                                  '${rootFocus.root}',
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  rootFocus == null
                      ? l10n.vocabQuizScopeDesc(
                          VocabularyQuizSession.defaultQuestionCount,
                          filtered.length,
                        )
                      : l10n.vocabQuizRootScopeDesc(
                          rootFocus.root,
                          rootFocus.targets.length,
                          VocabularyQuizSession.defaultQuestionCount,
                        ),
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 1.4,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 9),
                FilledButton.icon(
                  key: ValueKey<String>(
                    rootFocus == null ? 'quiz-start' : 'vocab-root-quick-start',
                  ),
                  onPressed: rootFocus != null
                      ? () =>
                            _startQuiz(rootFocus.targets, seed: rootFocus.seed)
                      : filtered.isEmpty
                      ? null
                      : () => _startQuiz(filtered),
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: Text(
                    rootFocus == null
                        ? l10n.vocabStartPractice
                        : l10n.vocabStartRootQuiz,
                  ),
                ),
              ],
            ),
          ),
        ),
        if (visible.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                l10n.vocabNotFound,
                textAlign: TextAlign.center,
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
            ),
          )
        else
          for (final VocabularyItem item in visible)
            Card(
              margin: const EdgeInsets.only(bottom: 9),
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () => _practise(item),
                child: Padding(
                  padding: const EdgeInsets.all(15),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              item.word,
                              style: const TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: scheme.surfaceContainer,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              l10n.vocabCategoryLabel(item.category),
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Text(
                        item.arabic,
                        textAlign: TextAlign.right,
                        textDirection: TextDirection.rtl,
                        style: TextStyle(
                          fontFamily: QFlowArabicTypography.fontFamily,
                          fontFamilyFallback:
                              QFlowArabicTypography.fontFamilyFallback,
                          fontSize: widget.settings.arabicFontSize - 3,
                          color: scheme.primary,
                          height: 1.55,
                        ),
                      ),
                      if (item.hasRoot) ...<Widget>[
                        const SizedBox(height: 2),
                        Text(
                          l10n.vocabRootLabel(item.root),
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                      if (widget.settings.showTranslation) ...<Widget>[
                        const SizedBox(height: 4),
                        Text(
                          item.exampleTranslation,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: scheme.onSurfaceVariant,
                            height: 1.4,
                          ),
                        ),
                      ],
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: <Widget>[
                          if (item.hasRoot)
                            TextButton.icon(
                              key: ValueKey<String>(
                                'vocab-root-search-${item.id}',
                              ),
                              style: TextButton.styleFrom(
                                padding: EdgeInsets.zero,
                                minimumSize: const Size(0, 32),
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              onPressed: () => _searchRoot(item),
                              icon: const Icon(
                                Icons.account_tree_outlined,
                                size: 15,
                              ),
                              label: Text(
                                l10n.vocabSearchSameRoot,
                                style: const TextStyle(fontSize: 11.5),
                              ),
                            ),
                          Text(
                            l10n.vocabPractiseThisWord,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: scheme.primary,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
        const SizedBox(height: 6),
        Row(
          children: <Widget>[
            Expanded(
              child: OutlinedButton(
                onPressed: page > 1
                    ? () => setState(() => _page = page - 1)
                    : null,
                child: Text(l10n.vocabPrevious),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Text(
                l10n.vocabPageLabel(page, pageCount, filtered.length),
                style: TextStyle(
                  fontSize: 11.5,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
            Expanded(
              child: OutlinedButton(
                onPressed: page < pageCount
                    ? () => setState(() => _page = page + 1)
                    : null,
                child: Text(l10n.vocabNext),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _QuizOptionButton extends StatelessWidget {
  final VocabularyItem item;
  final String label;
  final bool answered;
  final bool isTarget;
  final bool isSelected;
  final bool showArabic;
  final VoidCallback? onPressed;

  const _QuizOptionButton({
    required this.item,
    required this.label,
    required this.answered,
    required this.isTarget,
    required this.isSelected,
    required this.showArabic,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool showCorrect = answered && isTarget;
    final bool showWrong = answered && isSelected && !isTarget;
    final Color background = showCorrect
        ? scheme.primaryContainer.withValues(alpha: 0.6)
        : showWrong
        ? scheme.errorContainer.withValues(alpha: 0.55)
        : scheme.surface;
    final Color foreground = scheme.onSurface;
    final Color border = showCorrect
        ? scheme.primary
        : showWrong
        ? scheme.error
        : scheme.outlineVariant;

    return SizedBox(
      width: double.infinity,
      child: OutlinedButton(
        key: ValueKey<String>('quiz-option-${item.id}'),
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          alignment: Alignment.centerLeft,
          backgroundColor: background,
          disabledBackgroundColor: background,
          foregroundColor: foreground,
          disabledForegroundColor: foreground,
          side: BorderSide(color: border),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        ),
        child: Row(
          children: <Widget>[
            Expanded(
              child: showArabic
                  ? Text(
                      label,
                      textDirection: TextDirection.rtl,
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                        fontFamily: QFlowArabicTypography.fontFamily,
                        fontFamilyFallback:
                            QFlowArabicTypography.fontFamilyFallback,
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        height: 1.5,
                      ),
                    )
                  : Text(
                      label,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
            ),
            if (showCorrect)
              Icon(Icons.check_circle_rounded, size: 18, color: scheme.primary)
            else if (showWrong)
              Icon(Icons.cancel_rounded, size: 18, color: scheme.error),
          ],
        ),
      ),
    );
  }
}
