import 'dart:async';

import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';

import '../../../data/corpus/qflow_corpus.dart';
import '../../../data/corpus/quran_cross_language_search.dart';
import '../../../data/corpus/quran_search_highlight.dart';
import '../../../data/corpus/tajwid_catalog.dart';
import '../../../data/repositories/quran_corpus_repository.dart';
import '../../../data/repositories/study_repository_impl.dart';
import '../../../domain/entities/qflow_content.dart';
import '../../../domain/entities/settings_model.dart';
import '../../l10n/qflow_l10n.dart';
import '../../widgets/quran_study_widgets.dart';
import '../../widgets/study_flow_header.dart';

class GeneralSearchFlow extends StatefulWidget {
  final Database? db;
  final SettingsModel settings;
  final StudyRepositoryImpl? repository;
  final QuranCorpusRepository? corpus;
  final VoidCallback onBack;
  final VoidCallback onDeckCreated;
  final VoidCallback? onOpenQuran;
  final ValueChanged<String>? onOpenTajwidVerse;
  final ValueChanged<String>? onOpenTajwidLaw;
  final ValueChanged<String>? onOpenVocabulary;

  const GeneralSearchFlow({
    super.key,
    required this.db,
    required this.settings,
    required this.repository,
    this.corpus,
    required this.onBack,
    required this.onDeckCreated,
    this.onOpenQuran,
    this.onOpenTajwidVerse,
    this.onOpenTajwidLaw,
    this.onOpenVocabulary,
  });

  @override
  State<GeneralSearchFlow> createState() => _GeneralSearchFlowState();
}

class _GeneralSearchFlowState extends State<GeneralSearchFlow> {
  static const int _pageSize = 6;

  /// Kata kunci cepat yang mewakili tiap jenis deck tanpa membebani korpus.
  static const List<String> _suggestions = <String>[
    'Allah',
    'Pengasih',
    'dengung',
    'أَحْفَظُ',
    'sabar',
  ];

  final TextEditingController _query = TextEditingController(text: 'Allah');
  late final QuranCorpusRepository _corpus;
  Timer? _debounce;
  bool _loading = true;
  bool _fullCorpus = false;
  String? _error;
  int _searchToken = 0;
  int _page = 1;
  int _pageCount = 1;
  int _total = 0;
  List<QuranVerse> _results = <QuranVerse>[];

  @override
  void initState() {
    super.initState();
    _corpus = widget.corpus ?? QuranCorpusRepository(db: widget.db);
    _initialize();
  }

  Future<void> _initialize() async {
    await _corpus.initialize();
    if (!mounted) {
      return;
    }
    _fullCorpus = _corpus.hasFullCorpus;
    await _search(page: 1);
  }

  void _onQueryChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), () {
      _search(page: 1);
    });
    setState(() => _page = 1);
  }

  Future<void> _search({required int page}) async {
    final int token = ++_searchToken;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final QuranSearchPage result = await _corpus.searchPage(
        _query.text,
        page: page,
        pageSize: _pageSize,
        languageCode: widget.settings.languageCode,
      );
      if (!mounted || token != _searchToken) {
        return;
      }
      setState(() {
        _results = result.verses;
        _total = result.total;
        _page = result.page;
        _pageCount = result.pageCount;
        _loading = false;
        _fullCorpus = _corpus.hasFullCorpus;
      });
    } catch (e) {
      if (mounted && token == _searchToken) {
        setState(() {
          _loading = false;
          _error = QFlowL10n.of(context).generalSearchFailed('$e');
        });
      }
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _query.dispose();
    super.dispose();
  }

  Future<void> _openVerse(QuranVerse verse) async {
    await showModalBottomSheet<void>(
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
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            verse.location,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: scheme.primary,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            QFlowL10n.of(context).generalSearchReadAndReview,
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close),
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
                    showTajwid: true,
                    fontSize: widget.settings.arabicFontSize,
                    maxHeight: 240,
                    keywordQuery: _query.text,
                    mutedRules: TajwidLawRules.mutedFor(
                      widget.settings.tajwidLawToggles,
                    ),
                  ),
                ),
                if (widget.settings.showTranslation) ...<Widget>[
                  const SizedBox(height: 12),
                  Text.rich(
                    _translationSpan(
                      verse.translation,
                      _query.text,
                      scheme,
                      widget.settings.translationFontSize,
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                QuranAudioButton(db: widget.db, verse: verse),
                const SizedBox(height: 10),
                FilledButton.icon(
                  onPressed: () => _addDeck(verse),
                  icon: const Icon(Icons.bookmark_add_outlined),
                  label: Text(QFlowL10n.of(context).generalSearchMakeDeck),
                ),
                if (widget.onOpenTajwidVerse != null) ...<Widget>[
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () {
                      Navigator.of(context).pop();
                      widget.onOpenTajwidVerse!(verse.id);
                    },
                    icon: const Icon(Icons.palette_outlined),
                    label: Text(
                      QFlowL10n.of(context).generalSearchPractiseTajwidVerse,
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _addDeck(QuranVerse verse) async {
    final StudyRepositoryImpl? repository = widget.repository;
    if (repository == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              QFlowL10n.of(context).generalSearchDatabaseUnavailable,
            ),
          ),
        );
      }
      return;
    }
    try {
      final StudyDeckEntry deck = await repository.addVerseAsDeck(verse);
      widget.onDeckCreated();
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            QFlowL10n.of(context).generalSearchDeckAdded(deck.name),
          ),
          action: widget.onOpenQuran == null
              ? null
              : SnackBarAction(
                  label: QFlowL10n.of(context).generalSearchOpenDeck,
                  onPressed: widget.onOpenQuran!,
                ),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              QFlowL10n.of(context).generalSearchAddDeckFailed('$e'),
            ),
          ),
        );
      }
    }
  }

  List<String> _lawMatches(String needle) {
    if (needle.isEmpty) {
      return const <String>[];
    }
    final String lower = needle.toLowerCase();
    final List<String> matches = TajwidCatalog.laws.where((String law) {
      final String summary = TajwidCatalog.summaryFor(law)?.toLowerCase() ?? '';
      return law.toLowerCase().contains(lower) || summary.contains(lower);
    }).toList();
    matches.sort((String a, String b) {
      final String aLower = a.toLowerCase();
      final String bLower = b.toLowerCase();
      final bool aExact = aLower == lower;
      final bool bExact = bLower == lower;
      if (aExact != bExact) {
        return aExact ? -1 : 1;
      }
      final bool aName = aLower.contains(lower);
      final bool bName = bLower.contains(lower);
      if (aName != bName) {
        return aName ? -1 : 1;
      }
      return a.compareTo(b);
    });
    return matches;
  }

  List<VocabularyItem> _vocabularyMatches(String needle) {
    if (needle.isEmpty) {
      return const <VocabularyItem>[];
    }
    return QFlowCorpus.vocabulary
        .where((VocabularyItem item) => item.matches(needle))
        .take(3)
        .toList(growable: false);
  }

  Widget _relatedDecks(
    ColorScheme scheme,
    List<String> laws,
    List<VocabularyItem> words,
  ) {
    if (widget.onOpenTajwidLaw == null &&
        widget.onOpenVocabulary == null &&
        laws.isEmpty &&
        words.isEmpty) {
      return const SizedBox.shrink();
    }
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              QFlowL10n.of(context).generalSearchLowerHeader,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.7,
                color: scheme.primary,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              laws.isEmpty && words.isEmpty
                  ? QFlowL10n.of(context).generalSearchLinkedDecks
                  : QFlowL10n.of(context).generalSearchLinkedDecksHint,
              style: TextStyle(
                fontSize: 11.5,
                height: 1.4,
                color: scheme.onSurfaceVariant,
              ),
            ),
            if (laws.isNotEmpty) ...<Widget>[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: <Widget>[
                  for (final String law in laws.take(4))
                    ActionChip(
                      label: Text(law),
                      onPressed: widget.onOpenTajwidLaw == null
                          ? null
                          : () => widget.onOpenTajwidLaw!(law),
                    ),
                ],
              ),
              if (widget.onOpenTajwidVerse != null &&
                  TajwidCatalog.exampleVerseFor(laws.first) != null)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => widget.onOpenTajwidVerse!(
                      TajwidCatalog.exampleVerseFor(laws.first)!,
                    ),
                    icon: const Icon(Icons.menu_book_outlined, size: 16),
                    label: Text(
                      QFlowL10n.of(context).generalSearchPractiseExampleLaw,
                    ),
                  ),
                ),
            ],
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: <Widget>[
                if (widget.onOpenTajwidLaw != null)
                  OutlinedButton.icon(
                    onPressed: () =>
                        widget.onOpenTajwidLaw!(laws.isEmpty ? '' : laws.first),
                    icon: const Icon(Icons.palette_outlined, size: 17),
                    label: Text(QFlowL10n.of(context).generalSearchOpenTajwid),
                  ),
                if (widget.onOpenVocabulary != null)
                  OutlinedButton.icon(
                    onPressed: () => widget.onOpenVocabulary!(_query.text),
                    icon: const Icon(Icons.translate, size: 17),
                    label: Text(
                      QFlowL10n.of(context).generalSearchOpenVocabulary,
                    ),
                  ),
              ],
            ),
            if (words.isNotEmpty) ...<Widget>[
              const SizedBox(height: 6),
              for (final VocabularyItem word in words)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(word.word),
                  subtitle: Text(
                    '${QFlowL10n.of(context).vocabCategoryLabel(word.category)} · '
                    '${word.exampleTranslation}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: const Icon(Icons.arrow_forward, size: 16),
                  onTap: widget.onOpenVocabulary == null
                      ? null
                      : () => widget.onOpenVocabulary!(word.word),
                ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final List<QuranVerse> visible = _results;
    final String needle = _query.text.trim();
    final List<String> lawMatches = _lawMatches(needle);
    final List<VocabularyItem> vocabularyMatches = _vocabularyMatches(needle);

    final QFlowL10n l10n = QFlowL10n.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: <Widget>[
        StudyFlowHeader(
          eyebrow: l10n.generalSearchEyebrow,
          title: l10n.generalSearchTitle,
          onBack: widget.onBack,
        ),
        if (!_loading && !_fullCorpus) ...<Widget>[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: scheme.errorContainer,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              l10n.generalSearchSampleWarning,
              style: TextStyle(fontSize: 11.5, color: scheme.onErrorContainer),
            ),
          ),
        ],
        const SizedBox(height: 14),
        TextField(
          controller: _query,
          onChanged: _onQueryChanged,
          decoration: InputDecoration(
            hintText: l10n.generalSearchHint,
            prefixIcon: const Icon(Icons.search),
            suffixIcon: IconButton(
              onPressed: () {
                _query.clear();
                _search(page: 1);
              },
              icon: const Icon(Icons.close),
            ),
          ),
        ),
        if (_loading && visible.isNotEmpty) ...<Widget>[
          const SizedBox(height: 8),
          const LinearProgressIndicator(minHeight: 2),
        ],
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: <Widget>[
              for (final String suggestion in _suggestions)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ActionChip(
                    label: Text(suggestion),
                    avatar: const Icon(Icons.bolt_outlined, size: 15),
                    onPressed: () {
                      _query.text = suggestion;
                      _onQueryChanged(suggestion);
                    },
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (_loading && visible.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            ),
          )
        else if (_error != null)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                children: <Widget>[
                  Text(
                    _error!,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: scheme.error),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: () => _search(page: _page),
                    icon: const Icon(Icons.refresh),
                    label: Text(l10n.retryAction),
                  ),
                ],
              ),
            ),
          )
        else if (_query.text.trim().isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: Text(
                l10n.generalSearchTypeQuery,
                textAlign: TextAlign.center,
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
            ),
          )
        else if (visible.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: Text(
                l10n.generalSearchNoResults,
                textAlign: TextAlign.center,
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
            ),
          )
        else
          for (final QuranVerse verse in visible)
            Card(
              margin: const EdgeInsets.only(bottom: 9),
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () => _openVerse(verse),
                child: Padding(
                  padding: const EdgeInsets.all(15),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              verse.location,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                color: scheme.primary,
                              ),
                            ),
                          ),
                          Text(
                            l10n.generalSearchOpenVerse,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 7),
                      Text.rich(
                        _arabicSpan(
                          verse.arabic,
                          _query.text,
                          scheme,
                          widget.settings.arabicFontSize - 5,
                        ),
                        textAlign: TextAlign.right,
                        textDirection: TextDirection.rtl,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (widget.settings.showTranslation) ...<Widget>[
                        const SizedBox(height: 5),
                        Text.rich(
                          _translationSpan(
                            verse.translation,
                            _query.text,
                            scheme,
                            widget.settings.translationFontSize,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
        _relatedDecks(scheme, lawMatches, vocabularyMatches),
        const SizedBox(height: 6),
        Row(
          children: <Widget>[
            Expanded(
              child: OutlinedButton(
                onPressed: _loading || _page <= 1
                    ? null
                    : () => _search(page: _page - 1),
                child: Text(l10n.generalSearchPrevPage),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Text(
                l10n.generalSearchPageLabel(_page, _pageCount, _total),
                style: TextStyle(
                  fontSize: 11.5,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
            Expanded(
              child: OutlinedButton(
                onPressed: _loading || _page >= _pageCount
                    ? null
                    : () => _search(page: _page + 1),
                child: Text(l10n.generalSearchNextPage),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          _fullCorpus
              ? l10n.generalSearchCorpusNoteFull
              : l10n.generalSearchCorpusNoteSample,
          style: TextStyle(
            fontSize: 11,
            color: scheme.onSurfaceVariant,
            height: 1.4,
          ),
        ),
      ],
    );
  }

  /// Menebalkan kata terjemahan yang cocok secara literal maupun lintas
  /// bahasa (mis. kueri `Heaven` menebalkan kata `surga`).
  static TextSpan _translationSpan(
    String text,
    String query,
    ColorScheme scheme,
    double fontSize,
  ) {
    final TextStyle base = TextStyle(
      fontSize: fontSize,
      height: 1.45,
      color: scheme.onSurfaceVariant,
    );
    if (query.trim().isEmpty) {
      return TextSpan(text: text, style: base);
    }
    final List<QuranHighlightRange> ranges =
        QuranSearchHighlight.translationRanges(
          text,
          QuranCrossLanguageSearch.translationNeedles(query),
        );
    if (ranges.isEmpty) {
      return TextSpan(text: text, style: base);
    }
    return TextSpan(
      style: base,
      children: _rangesToSpans(
        text,
        ranges,
        base.copyWith(fontWeight: FontWeight.w800, color: scheme.onSurface),
      ),
    );
  }

  /// Menebalkan potongan kata Arab yang berpadanan langsung di dalam ayat.
  static TextSpan _arabicSpan(
    String arabic,
    String query,
    ColorScheme scheme,
    double fontSize,
  ) {
    final TextStyle base = QFlowArabicTypography.style(
      fontSize: fontSize,
      height: 1.6,
      color: scheme.onSurface,
    );
    if (query.trim().isEmpty) {
      return TextSpan(text: arabic, style: base);
    }
    final List<QuranHighlightRange> ranges =
        QuranSearchHighlight.arabicWordRanges(
          arabic,
          QuranCrossLanguageSearch.arabicNeedles(query),
        );
    if (ranges.isEmpty) {
      return TextSpan(text: arabic, style: base);
    }
    return TextSpan(
      style: base,
      children: _rangesToSpans(
        arabic,
        ranges,
        base.copyWith(fontWeight: FontWeight.w800),
      ),
    );
  }

  static List<InlineSpan> _rangesToSpans(
    String text,
    List<QuranHighlightRange> ranges,
    TextStyle highlighted,
  ) {
    final List<InlineSpan> spans = <InlineSpan>[];
    int cursor = 0;
    for (final QuranHighlightRange range in ranges) {
      if (range.start > cursor) {
        spans.add(TextSpan(text: text.substring(cursor, range.start)));
      }
      spans.add(
        TextSpan(
          text: text.substring(range.start, range.end),
          style: highlighted,
        ),
      );
      cursor = range.end;
    }
    if (cursor < text.length) {
      spans.add(TextSpan(text: text.substring(cursor)));
    }
    return spans;
  }
}
