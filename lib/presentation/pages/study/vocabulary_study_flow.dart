import 'package:flutter/material.dart';

import '../../../data/corpus/qflow_corpus.dart';
import '../../../data/repositories/study_repository_impl.dart';
import '../../../domain/entities/qflow_content.dart';
import '../../../domain/entities/settings_model.dart';
import '../../widgets/study_flow_header.dart';

class VocabularyStudyFlow extends StatefulWidget {
  final SettingsModel settings;
  final StudyRepositoryImpl? repository;
  final VoidCallback onBack;
  final VoidCallback onProgressChanged;

  /// Query awal dari General Search agar deck langsung terfilter.
  final String initialQuery;

  const VocabularyStudyFlow({
    super.key,
    required this.settings,
    required this.repository,
    required this.onBack,
    required this.onProgressChanged,
    this.initialQuery = '',
  });

  @override
  State<VocabularyStudyFlow> createState() => _VocabularyStudyFlowState();
}

class _VocabularyStudyFlowState extends State<VocabularyStudyFlow> {
  static const int _pageSize = 4;

  late final TextEditingController _query;
  String _category = 'Semua';
  int _page = 1;

  @override
  void initState() {
    super.initState();
    _query = TextEditingController(text: widget.initialQuery);
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  List<VocabularyItem> get _filtered {
    return QFlowCorpus.vocabulary.where((VocabularyItem item) {
      final bool categoryMatch =
          _category == 'Semua' || item.category == _category;
      return categoryMatch && item.matches(_query.text);
    }).toList();
  }

  Future<void> _practise(VocabularyItem item) async {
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
                    Chip(label: Text(item.category)),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  item.arabic,
                  textAlign: TextAlign.right,
                  textDirection: TextDirection.rtl,
                  style: TextStyle(
                    fontFamily: 'serif',
                    fontSize: widget.settings.arabicFontSize,
                    height: 1.7,
                    color: scheme.primary,
                  ),
                ),
                if (item.hasRoot) ...<Widget>[
                  const SizedBox(height: 8),
                  Text(
                    'Akar kata: ${item.root}',
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: scheme.onSurfaceVariant,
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
                          fontFamily: 'serif',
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
                const SizedBox(height: 18),
                Text(
                  'Bagaimana ingatanmu?',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 8),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(context).pop(1),
                        child: const Text('Perlu diulang'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton(
                        onPressed: () => Navigator.of(context).pop(3),
                        child: const Text('Sudah lancar'),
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
    if (score == null || !mounted) {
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
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              score == 1
                  ? '"${item.word}" ditandai perlu diulang.'
                  : '"${item.word}" tercatat sudah lancar.',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Gagal menyimpan progres: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final List<VocabularyItem> filtered = _filtered;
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
          eyebrow: 'DECK VOCABULARY',
          title: 'Kosakata Bahasa Arab',
          onBack: widget.onBack,
        ),
        const SizedBox(height: 14),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: <Widget>[
              for (final String category in QFlowCorpus.vocabularyCategories)
                Padding(
                  padding: const EdgeInsets.only(right: 7),
                  child: ChoiceChip(
                    label: Text(category),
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
        const SizedBox(height: 12),
        TextField(
          controller: _query,
          onChanged: (_) => setState(() => _page = 1),
          decoration: InputDecoration(
            hintText: 'Ketik kata, arti, atau teks Arab…',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: _query.text.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Hapus pencarian',
                    onPressed: () {
                      _query.clear();
                      setState(() => _page = 1);
                    },
                    icon: const Icon(Icons.close),
                  ),
          ),
        ),
        const SizedBox(height: 14),
        if (visible.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Kosakata tidak ditemukan untuk filter ini.',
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
                              item.category,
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
                          fontFamily: 'serif',
                          fontSize: widget.settings.arabicFontSize - 3,
                          color: scheme.primary,
                          height: 1.55,
                        ),
                      ),
                      if (item.hasRoot) ...<Widget>[
                        const SizedBox(height: 2),
                        Text(
                          'Akar: ${item.root}',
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
                      Align(
                        alignment: Alignment.centerRight,
                        child: Text(
                          'Latih kata ini →',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: scheme.primary,
                          ),
                        ),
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
                child: const Text('Sebelumnya'),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Text(
                'Hal $page / $pageCount · ${filtered.length} kata',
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
                child: const Text('Berikutnya'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
