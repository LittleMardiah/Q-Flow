import 'dart:async';

import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';

import '../../../data/audio/qari_audio_service.dart';
import '../../../data/corpus/qflow_corpus.dart';
import '../../../data/corpus/tajwid_browse_index.dart';
import '../../../data/corpus/tajwid_catalog.dart';
import '../../../data/repositories/quran_corpus_repository.dart';
import '../../../domain/entities/qflow_content.dart';
import '../../../domain/entities/settings_model.dart';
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
    this.onOpenQuran,
  });

  @override
  State<TajwidStudyFlow> createState() => _TajwidStudyFlowState();
}

class _TajwidStudyFlowState extends State<TajwidStudyFlow> {
  late final QuranCorpusRepository _corpus;
  late final QariAudioService _qariAudio;
  late final bool _ownsAudio;
  bool _tickerActive = true;
  final Map<String, QuranVerse> _versesById = <String, QuranVerse>{};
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
  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    _corpus = widget.corpus ?? QuranCorpusRepository(db: widget.db);
    _ownsAudio = widget.audioService == null;
    _qariAudio = widget.audioService ?? QariAudioService();
    _initializeCorpus();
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
    await _corpus.initialize();
    final List<TajwidItem> source = _corpus.hasFullCorpus
        ? TajwidCatalog.items
        : QFlowCorpus.tajwidItems;
    final List<QuranVerse> loaded = await _corpus.versesByIds(
      source.map((TajwidItem item) => item.verseId),
    );
    final Map<String, QuranVerse> versesById = <String, QuranVerse>{
      for (final QuranVerse verse in loaded) verse.id: verse,
    };
    final List<TajwidItem> items = <TajwidItem>[];
    for (final TajwidItem item in source) {
      final QuranVerse? verse = versesById[item.verseId];
      if (verse == null) {
        continue;
      }
      if (!verse.tajwidSegments.any(
        (TajwidSegment segment) => segment.rule != TajwidRule.none,
      )) {
        continue;
      }
      items.add(item);
      _versesById[item.verseId] = verse;
    }
    items.sort((TajwidItem a, TajwidItem b) {
      final QuranVerse verseA = _versesById[a.verseId]!;
      final QuranVerse verseB = _versesById[b.verseId]!;
      final int surahOrder = (verseA.surahNumber ?? 0).compareTo(
        verseB.surahNumber ?? 0,
      );
      if (surahOrder != 0) {
        return surahOrder;
      }
      return verseA.ayah.compareTo(verseB.ayah);
    });
    if (!mounted) {
      return;
    }
    // Dibangun sekali agar rebuild (ganti mode, toggle tes, pilih hukum)
    // tidak memindai 6.198 anotasi berulang kali.
    final TajwidBrowseIndex browseIndex = TajwidBrowseIndex.build(
      items,
      _versesById,
    );
    _browseIndex = browseIndex;
    final List<int> juzs = browseIndex.juzOptions;
    if (juzs.isEmpty) {
      setState(() {
        _initializing = false;
        _corpusWarning = 'Belum ada anotasi tajwid yang dapat dimuat.';
      });
      return;
    }
    setState(() {
      _allItems = items;
      _juzOptions = juzs;
      _fullCorpus = _corpus.hasFullCorpus;
      _corpusWarning = _fullCorpus
          ? null
          : (_corpus.error ??
                'Korpus penuh tidak tersedia; anotasi memakai bahan sampel.');
      _initializing = false;
      _applyJuzValues(juzs.first);
      _applyInitialSelection();
    });
  }

  void _applyInitialSelection() {
    final String? verseId = widget.initialVerseId;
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
        return;
      }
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
  }

  List<TajwidItem> get _scope => _browseIndex.itemsFor(_juz, _surah);

  List<String> _lawsFor(TajwidItem item) {
    if (!_fullCorpus) {
      return <String>[item.law];
    }
    final List<String> derived = TajwidCatalog.lawsForVerse(item.verseId);
    return derived.isEmpty ? <String>[item.law] : derived;
  }

  List<String> get _laws {
    final List<String> laws = <String>[];
    for (final TajwidItem item in _scope) {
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
    return _scope
        .where((TajwidItem item) => _lawsFor(item).contains(law))
        .toList();
  }

  TajwidItem? get _item {
    final List<TajwidItem> items = _byLaw ? _lawItems : _scope;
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

  String? get _activeSummary {
    final TajwidItem? item = _item;
    final String? law = _activeLaw;
    if (item == null || law == null) {
      return null;
    }
    return TajwidCatalog.summaryFor(law) ?? item.summary;
  }

  String _noteFor(TajwidItem item) {
    final String? law = _activeLaw;
    if (!_byLaw || law == null || law == item.law) {
      return item.note;
    }
    final String summary = TajwidCatalog.summaryFor(law) ?? law;
    return '$summary. Potongan berwarna pada ayat ini menandai hukum tersebut.';
  }

  @override
  void dispose() {
    if (_ownsAudio) {
      _qariAudio.dispose();
    }
    super.dispose();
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
    });
  }

  void _setMode(bool byLaw) {
    _stopAudio();
    setState(() {
      _byLaw = byLaw;
      _selectedIndex = 0;
    });
  }

  void _selectLaw(String law) {
    _stopAudio();
    setState(() {
      _selectedLaw = law;
      _selectedIndex = 0;
    });
  }

  void _selectIndex(int index) {
    _stopAudio();
    setState(() => _selectedIndex = index);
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
      _selectedLaw = law;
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
            'Contoh lain · $law',
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 2),
          Text(
            'Bandingkan penerapan hukum yang sama pada ayat berbeda.',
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

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    if (_initializing) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: <Widget>[
          StudyFlowHeader(
            eyebrow: 'DECK TAJWID',
            title: 'Hukum Bacaan & Mode Tes',
            onBack: widget.onBack,
          ),
          const SizedBox(height: 60),
          const Center(child: CircularProgressIndicator()),
          const SizedBox(height: 14),
          Text(
            'Menyiapkan anotasi tajwid…',
            textAlign: TextAlign.center,
            style: TextStyle(color: scheme.onSurfaceVariant),
          ),
        ],
      );
    }

    final List<String> surahs = _surahs;
    final List<TajwidItem> scope = _scope;
    final TajwidItem? item = _item;
    final QuranVerse? verse = _verse;
    final Widget? exampleLinks = !_testMode && item != null && verse != null
        ? _buildExampleLinks(item, verse)
        : null;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: <Widget>[
        StudyFlowHeader(
          eyebrow: 'DECK TAJWID',
          title: 'Hukum Bacaan & Mode Tes',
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
        const SizedBox(height: 14),
        Text('Pilih Juz', style: Theme.of(context).textTheme.labelMedium),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: <Widget>[
            for (final int juz in _juzOptions)
              ChoiceChip(
                label: Text('Juz $juz'),
                selected: _juz == juz,
                onSelected: (_) => _selectJuz(juz),
              ),
          ],
        ),
        const SizedBox(height: 12),
        InputDecorator(
          decoration: const InputDecoration(labelText: 'Pilih Surah'),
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
        const SizedBox(height: 14),
        SegmentedButton<bool>(
          segments: const <ButtonSegment<bool>>[
            ButtonSegment<bool>(value: false, label: Text('Jalur A · Ayat')),
            ButtonSegment<bool>(value: true, label: Text('Jalur B · Hukum')),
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
                'Belum ada anotasi tajwid untuk pilihan ini. Cakupan anotasi '
                'ditambahkan bertahap; ayat tanpa anotasi tetap tampil bersih.',
                textAlign: TextAlign.center,
                style: TextStyle(color: scheme.onSurfaceVariant, height: 1.5),
              ),
            ),
          )
        else if (!_byLaw) ...<Widget>[
          _TajwidDropdown<int>(
            label: 'Pilih Ayat',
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
            label: 'Pilih Hukum Tajwid',
            value: _effectiveLaw ?? '',
            items: _laws,
            labelFor: (String law) => law,
            onChanged: _selectLaw,
          ),
          const SizedBox(height: 10),
          _TajwidDropdown<int>(
            label: 'Pilih Ayat Terkait',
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
              title: const Text('Mode Tes Tajwid'),
              subtitle: const Text(
                'Sembunyikan warna dan penjelasan hukum untuk menguji '
                'kepekaan bacaan.',
              ),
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
                              : scheme.primaryContainer,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          _testMode ? 'MODE TES' : (_activeLaw ?? item.law),
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: _testMode
                                ? scheme.onErrorContainer
                                : scheme.onPrimaryContainer,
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
                      fontSize: widget.settings.arabicFontSize,
                      maxHeight: 250,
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
                      _activeSummary ?? item.summary,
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
                          'Cara baca: '
                          '${TajwidCatalog.readingTipFor(_activeLaw ?? item.law)}',
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.5,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ] else ...<Widget>[
                    const SizedBox(height: 12),
                    Text(
                      'Warna dan penjelasan hukum disembunyikan. Baca ayat, '
                      'lalu matikan mode tes untuk memeriksa kaidah.',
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
                label: const Text('Buka ayat ini di Deck Quran'),
              ),
            ),
          ],
          ?exampleLinks,
        ],
        const SizedBox(height: 16),
        Text(
          _fullCorpus
              ? '${_allItems.length} contoh anotasi pada ${_juzOptions.length} '
                    'juz. Hanya potongan yang dianotasi diberi warna; ayat lain '
                    'tetap bersih.'
              : 'Mode sampel: ${_allItems.length} bahan anotasi lokal. '
                    'Korpus penuh tidak dapat dimuat pada perangkat ini.',
          style: TextStyle(
            fontSize: 11,
            height: 1.45,
            color: scheme.onSurfaceVariant,
          ),
        ),
        if (!_testMode) ...<Widget>[
          const SizedBox(height: 12),
          _TajwidLegend(
            items: _fullCorpus ? TajwidCatalog.items : QFlowCorpus.tajwidItems,
          ),
        ],
      ],
    );
  }
}

class _TajwidDropdown<T> extends StatelessWidget {
  final String label;
  final T value;
  final List<T> items;
  final String Function(T value) labelFor;
  final ValueChanged<T> onChanged;

  const _TajwidDropdown({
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

class _TajwidLegend extends StatelessWidget {
  final List<TajwidItem> items;

  const _TajwidLegend({required this.items});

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
