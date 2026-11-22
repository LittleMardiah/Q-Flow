import 'dart:async';

import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';

import '../../../data/audio/qari_audio_service.dart';
import '../../../data/repositories/quran_corpus_repository.dart';
import '../../../data/repositories/quran_memorization_store.dart';
import '../../../data/repositories/study_repository_impl.dart';
import '../../../domain/entities/qflow_content.dart';
import '../../../domain/entities/settings_model.dart';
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

  /// Service yang dapat diinjeksi test. Bila null, flow memiliki service sendiri.
  final QariAudioService? audioService;

  const QuranStudyFlow({
    super.key,
    required this.db,
    required this.settings,
    required this.repository,
    this.corpus,
    required this.studyDecks,
    required this.onBack,
    required this.onProgressChanged,
    this.audioService,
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
  bool _reviewOnly = false;
  Map<String, QuranMemoryStatus> _marks = <String, QuranMemoryStatus>{};
  Map<String, QuranMemoryStatus> _selectionMarks =
      <String, QuranMemoryStatus>{};
  bool _initializing = true;
  bool _loadingSelection = false;
  bool _starting = false;
  bool _scoring = false;
  bool _fullCorpus = false;
  String? _corpusWarning;
  int _loadToken = 0;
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
    _memorization = QuranMemorizationStore(widget.db);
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
      return;
    }
    setState(() {
      _juz = juzs.first;
      _juzOptions = juzs;
      _fullCorpus = _corpus.hasFullCorpus;
      _corpusWarning = _corpus.error;
      _initializing = false;
    });
    await _loadJuz(_juz);
  }

  Future<void> _loadJuz(int juz) async {
    final int token = ++_loadToken;
    setState(() {
      _juz = juz;
      _surah = null;
      _surahs = <String>[];
      _surahVerses = <QuranVerse>[];
      _loadingSelection = true;
    });
    try {
      final List<String> surahs = await _corpus.surahsForJuz(juz);
      if (!mounted || token != _loadToken) {
        return;
      }
      if (surahs.isEmpty) {
        setState(() => _loadingSelection = false);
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
        _surahs = surahs;
        _surah = surah;
        _surahVerses = verses;
        _fromAyah = verses.isEmpty ? 1 : verses.first.ayah;
        _toAyah = verses.isEmpty ? 1 : verses.last.ayah;
        _loadingSelection = false;
      });
      await _refreshSelectionMarks(verses);
    } catch (e) {
      if (mounted && token == _loadToken) {
        setState(() {
          _loadingSelection = false;
          _corpusWarning = 'Gagal memuat surah: $e';
        });
      }
    }
  }

  Future<void> _refreshSelectionMarks(List<QuranVerse> verses) async {
    if (!_memorization.isAvailable) {
      return;
    }
    final Map<String, QuranMemoryStatus> marks = await _memorization
        .statusesFor(verses.map((QuranVerse verse) => verse.id));
    if (!mounted) {
      return;
    }
    setState(() => _selectionMarks = marks);
  }

  Future<void> _loadSurah(String surah) async {
    final int token = ++_loadToken;
    setState(() {
      _surah = surah;
      _surahVerses = <QuranVerse>[];
      _loadingSelection = true;
    });
    try {
      final List<QuranVerse> verses = await _corpus.versesFor(
        juz: _juz,
        surah: surah,
      );
      if (!mounted || token != _loadToken) {
        return;
      }
      setState(() {
        _surahVerses = verses;
        _fromAyah = verses.isEmpty ? 1 : verses.first.ayah;
        _toAyah = verses.isEmpty ? 1 : verses.last.ayah;
        _loadingSelection = false;
      });
      await _refreshSelectionMarks(verses);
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
    if (_ownsAudio) {
      _qariAudio.dispose();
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
      final Map<String, QuranMemoryStatus> marks = await _memorization
          .statusesFor(verses.map((QuranVerse verse) => verse.id));
      if (!mounted) {
        return;
      }
      List<QuranVerse> sessionVerses = verses;
      if (_reviewOnly) {
        sessionVerses = verses
            .where(
              (QuranVerse verse) =>
                  marks[verse.id] == QuranMemoryStatus.needsReview,
            )
            .toList();
        if (sessionVerses.isEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Belum ada ayat bertanda perlu diulang pada rentang ini.',
              ),
            ),
          );
          return;
        }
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
        _index = 0;
        _peekArabic = false;
        _scores.clear();
        _finished = false;
        _scoring = false;
        _started = true;
      });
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
      await _qariAudio.stop();
      if (!mounted) {
        return;
      }
      setState(() {
        _verses = <QuranVerse>[verse];
        _marks = marks;
        _index = 0;
        _peekArabic = false;
        _scores.clear();
        _finished = false;
        _scoring = false;
        _started = true;
      });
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
        if (_index >= _verses.length - 1) {
          _finished = true;
        } else {
          _index++;
        }
      });
    } finally {
      if (mounted) {
        setState(() => _scoring = false);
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
              'Korpus penuh belum termuat; memakai sampel. '
              '${_corpusWarning!}',
              style: TextStyle(
                fontSize: 11.5,
                height: 1.4,
                color: scheme.onErrorContainer,
              ),
            ),
          ),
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
                  items: <DropdownMenuItem<String>>[
                    for (final String surah in _surahs)
                      DropdownMenuItem<String>(
                        value: surah,
                        child: Text(surah),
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
                    _starting ? 'Menyiapkan sesi…' : 'Mulai Sesi Hafalan',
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

  Widget _buildSession() {
    if (_finished) {
      return _buildCompletion();
    }
    final QuranVerse verse = _verses[_index];
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return ListView(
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
        Row(
          children: <Widget>[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: scheme.primaryContainer,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                'Ayat ${_index + 1} / ${_verses.length}',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                  color: scheme.onPrimaryContainer,
                ),
              ),
            ),
            const Spacer(),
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
              }),
              icon: Icon(
                _hideArabic ? Icons.visibility_off : Icons.visibility,
                size: 18,
              ),
              label: Text('Mode Hafalan: ${_hideArabic ? 'ON' : 'OFF'}'),
            ),
            if (_marks[verse.id] != null)
              Chip(
                key: ValueKey<String>('quran-memory-${verse.id}'),
                visualDensity: VisualDensity.compact,
                label: Text('Status: ${_marks[verse.id]!.label}'),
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
                    QuranAudioButton(
                      key: ValueKey<String>('quran-audio-${verse.id}'),
                      db: widget.db,
                      verse: verse,
                      audioService: _qariAudio,
                    ),
                  ],
                ),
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
                          onTap: () => setState(() => _peekArabic = true),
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
                      : QuranArabicText(
                          verse: verse,
                          showTajwid: _showTajwid,
                          fontSize: widget.settings.arabicFontSize,
                          maxHeight: 240,
                        ),
                ),
                if (widget.settings.showTranslation) ...<Widget>[
                  const SizedBox(height: 12),
                  Text(
                    verse.translation,
                    style: TextStyle(
                      fontSize: widget.settings.translationFontSize,
                      height: 1.55,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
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
                color: const Color(0xFFBE123C),
                onTap: _scoring ? null : () => _score(1),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _ScoreButton(
                score: 2,
                label: 'Cukup Ingat',
                color: const Color(0xFFB45309),
                onTap: _scoring ? null : () => _score(2),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _ScoreButton(
                score: 3,
                label: 'Sangat Ingat',
                color: const Color(0xFF047857),
                onTap: _scoring ? null : () => _score(3),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          'Warna tajwid hanya mengubah warna huruf/harakat, tanpa kotak latar.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
        ),
      ],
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
