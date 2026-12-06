import 'dart:async';
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:sqflite/sqflite.dart';

import '../../data/audio/qari_audio_service.dart';
import '../../data/corpus/quran_cross_language_search.dart';
import '../../data/corpus/quran_search_highlight.dart';
import '../../data/corpus/tajwid_catalog.dart';
import '../../domain/entities/qflow_content.dart';
import '../../domain/usecases/quran_recall_exercise.dart';
import '../l10n/qflow_l10n.dart';

/// Penjelasan ringkas satu warna tajwid untuk ketukan huruf/klaster.
///
/// Nama hukum dan warna mengikuti palet Al-Quran Indonesia yang dipakai
/// [TajwidPalette]; panduan baca diambil dari katalog agar tidak ada dua
/// sumber kebenaran.
class TajwidRuleDetail {
  final String law;
  final String colorName;
  final String readingTip;

  const TajwidRuleDetail({
    required this.law,
    required this.colorName,
    required this.readingTip,
  });

  static TajwidRuleDetail? forRule(TajwidRule rule) {
    final String? law;
    final String? colorName;
    switch (rule) {
      case TajwidRule.mad:
        law = 'Mad Thabi’i';
        colorName = 'oranye/emas';
        break;
      case TajwidRule.madBadal:
        law = 'Mad Badal';
        colorName = 'oranye/emas';
        break;
      case TajwidRule.madMunfasil:
        law = 'Mad Munfasil';
        colorName = 'oranye/emas';
        break;
      case TajwidRule.ghunnah:
        law = 'Ghunnah';
        colorName = 'merah muda';
        break;
      case TajwidRule.ikhfa:
        law = 'Ikhfa';
        colorName = 'merah';
        break;
      case TajwidRule.ikhfaSyafawi:
        law = 'Ikhfa Syafawi';
        colorName = 'merah';
        break;
      case TajwidRule.izharHalqi:
        law = 'Izhar Halqi';
        colorName = 'biru/tosca';
        break;
      case TajwidRule.qalqalah:
        law = 'Qalqalah';
        colorName = 'hijau';
        break;
      case TajwidRule.idgham:
        law = 'Idgham Bilaghunnah';
        colorName = 'abu-abu biru';
        break;
      case TajwidRule.idghamBighunnah:
        law = 'Idgham Bighunnah';
        colorName = 'ungu';
        break;
      case TajwidRule.iqlab:
        law = 'Iqlab';
        colorName = 'biru muda';
        break;
      case TajwidRule.none:
        return null;
    }
    final String? readingTip = TajwidCatalog.readingTipFor(law);
    if (readingTip == null) {
      return null;
    }
    return TajwidRuleDetail(
      law: law,
      colorName: colorName,
      readingTip: readingTip,
    );
  }
}

/// Pemetaan aturan warna Tajwid ke 10 kunci hukum Model 6.
///
/// Satu kunci dapat menaungi beberapa aturan katalog (mis. `Mad Far'i`
/// mencakup mad badal & munfasil) agar sakelar Setelan mematikan seluruh
/// turunannya secara konsisten.
abstract final class TajwidLawRules {
  static String? keyFor(TajwidRule rule) {
    switch (rule) {
      case TajwidRule.ikhfa:
        return 'ikhfa';
      case TajwidRule.qalqalah:
        return 'qalqalah';
      case TajwidRule.idghamBighunnah:
        return 'idgham_bi';
      case TajwidRule.idgham:
        return 'idgham_bila';
      case TajwidRule.iqlab:
        return 'iqlab';
      case TajwidRule.mad:
        return 'mad_thabii';
      case TajwidRule.madBadal:
      case TajwidRule.madMunfasil:
        return 'mad_farqi';
      case TajwidRule.izharHalqi:
        return 'izhar';
      case TajwidRule.ghunnah:
        return 'ghunnah';
      case TajwidRule.ikhfaSyafawi:
        return 'idgham_mimi';
      case TajwidRule.none:
        return null;
    }
  }

  /// Hukum yang harus dirender netral karena sakelarnya dimatikan.
  static Set<TajwidRule> mutedFor(Map<String, bool> toggles) {
    final Set<TajwidRule> muted = <TajwidRule>{};
    for (final TajwidRule rule in TajwidRule.values) {
      final String? key = keyFor(rule);
      if (key != null && toggles[key] == false) {
        muted.add(rule);
      }
    }
    return muted;
  }

  /// Seluruh [TajwidRule] yang bernaung di bawah satu kunci hukum Model 6.
  static Set<TajwidRule> rulesForKey(String lawKey) {
    final Set<TajwidRule> rules = <TajwidRule>{};
    for (final TajwidRule rule in TajwidRule.values) {
      if (keyFor(rule) == lawKey) {
        rules.add(rule);
      }
    }
    return rules;
  }
}

class QuranArabicText extends StatefulWidget {
  final QuranVerse verse;
  final bool showTajwid;
  final double fontSize;
  final double maxHeight;
  final TextAlign textAlign;

  /// Saat false, ketukan pada huruf berwarna tidak menampilkan penjelasan.
  /// Dipakai Mode Tes Tajwid sebagai lapisan pengaman kedua: warna sudah
  /// disembunyikan, dan detail tetap tidak dapat bocor lewat ketukan.
  final bool tajwidDetailEnabled;

  /// Hukum yang dimatikan lewat Setelan Model 6. Segmennya dirender sebagai
  /// teks biasa (tanpa warna & tanpa ketuk penjelasan) tanpa memecah klaster
  /// huruf, sehingga hukum lain tetap bisa disorot.
  final Set<TajwidRule> mutedRules;

  /// Saat disetel (Interactive Tajwid Rule Spotlight), hanya segmen dengan
  /// aturan di himpunan ini yang disorot berwarna; aturan lain dirender netral.
  final Set<TajwidRule>? spotlightRules;

  /// Bila false, teks tidak dibungkus `ConstrainedBox + SingleChildScrollView`
  /// internal (dipakai di `QuranMushafPage` agar tidak bentrok dengan scroll
  /// halaman dan ayat panjang tidak terpotong).
  final bool scrollable;

  /// Span tambahan di akhir ayat (mis. segel nomor ayat `﴿١﴾` inline agar
  /// menyatu rapi dengan baris terakhir teks Arab).
  final InlineSpan? trailingSpan;

  /// Kata kunci hasil pencarian; potongan kata Arab yang berpadanan
  /// ditebalkan tanpa mengubah teks asli ayat.
  final String? keywordQuery;

  const QuranArabicText({
    super.key,
    required this.verse,
    required this.showTajwid,
    required this.fontSize,
    this.maxHeight = 230,
    this.textAlign = TextAlign.right,
    this.tajwidDetailEnabled = true,
    this.mutedRules = const <TajwidRule>{},
    this.spotlightRules,
    this.scrollable = true,
    this.trailingSpan,
    this.keywordQuery,
  });

  @override
  State<QuranArabicText> createState() => _QuranArabicTextState();
}

class _QuranArabicTextState extends State<QuranArabicText> {
  final List<TapGestureRecognizer> _recognizers = <TapGestureRecognizer>[];

  void _clearRecognizers() {
    for (final TapGestureRecognizer recognizer in _recognizers) {
      recognizer.dispose();
    }
    _recognizers.clear();
  }

  @override
  void dispose() {
    _clearRecognizers();
    super.dispose();
  }

  /// Penjelasan non-intrusif: SnackBar singkat berisi nama hukum, warna palet,
  /// dan satu panduan baca. Tidak menambah kartu atau menggeser tata letak.
  void _showDetail(TajwidRule rule) {
    final TajwidRuleDetail? detail = TajwidRuleDetail.forRule(rule);
    final ScaffoldMessengerState? messenger = ScaffoldMessenger.maybeOf(
      context,
    );
    if (detail == null || messenger == null) {
      return;
    }
    final ColorScheme scheme = Theme.of(context).colorScheme;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          key: const ValueKey<String>('tajwid-quick-detail'),
          duration: const Duration(seconds: 5),
          content: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Container(
                width: 12,
                height: 12,
                margin: const EdgeInsets.only(top: 4),
                decoration: BoxDecoration(
                  color: TajwidPalette.colorFor(scheme, rule),
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      QFlowL10n.of(context)
                          .tajwidQuickDetail(detail.law, detail.colorName),
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      detail.readingTip,
                      style: const TextStyle(fontSize: 11.5, height: 1.4),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final List<TajwidSegment> segments = widget.showTajwid
        ? widget.verse.tajwidSegments
        : <TajwidSegment>[
            TajwidSegment(widget.verse.plainArabic, TajwidRule.none),
          ];
    final TextStyle base = QFlowArabicTypography.style(
      fontSize: widget.fontSize,
      height: widget.scrollable ? 1.75 : 2.05,
      color: scheme.onSurface,
    );
    // Recognizer lama dibuang setiap rebuild agar tidak menumpuk saat ayat
    // berganti (mis. lompat cepat antarayat) atau mode tes dinyalakan.
    _clearRecognizers();
    final bool tappable = widget.showTajwid && widget.tajwidDetailEnabled;
    final List<QuranHighlightRange> keywordRanges =
        (widget.keywordQuery?.trim().isEmpty ?? true)
        ? const <QuranHighlightRange>[]
        : QuranSearchHighlight.arabicWordRanges(
            widget.verse.arabic,
            QuranCrossLanguageSearch.arabicNeedles(widget.keywordQuery!),
          );

    final List<InlineSpan> spans = <InlineSpan>[];
    int offset = 0;
    for (final TajwidSegment segment in segments) {
      spans.addAll(
        _spansFor(
          segment,
          base,
          scheme,
          tappable,
          offset: offset,
          keywordRanges: keywordRanges,
        ),
      );
      offset += segment.text.length;
    }
    if (widget.trailingSpan != null) {
      spans.add(widget.trailingSpan!);
    }
    final Widget richText = Text.rich(
      TextSpan(children: spans),
      textAlign: widget.textAlign,
      textDirection: TextDirection.rtl,
    );

    if (!widget.scrollable) {
      return KeyedSubtree(
        key: ValueKey<String>('quran-text-${widget.verse.id}'),
        child: richText,
      );
    }

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: widget.maxHeight),
      child: SingleChildScrollView(
        key: ValueKey<String>('quran-text-${widget.verse.id}'),
        child: richText,
      ),
    );
  }

  List<InlineSpan> _spansFor(
    TajwidSegment segment,
    TextStyle base,
    ColorScheme scheme,
    bool tappable, {
    required int offset,
    required List<QuranHighlightRange> keywordRanges,
  }) {
    final bool neutral =
        segment.rule == TajwidRule.none ||
        widget.mutedRules.contains(segment.rule) ||
        (widget.spotlightRules != null &&
            !widget.spotlightRules!.contains(segment.rule));
    final TextStyle style = neutral
        ? base
        : base.copyWith(color: TajwidPalette.colorFor(scheme, segment.rule));
    final bool canTap =
        !neutral && tappable && TajwidRuleDetail.forRule(segment.rule) != null;

    final int segmentStart = offset;
    final int segmentEnd = offset + segment.text.length;
    final List<QuranHighlightRange> local = keywordRanges
        .where(
          (QuranHighlightRange range) =>
              range.start < segmentEnd && range.end > segmentStart,
        )
        .toList(growable: false);
    if (local.isEmpty) {
      return <InlineSpan>[_textSpan(segment.text, style, segment.rule, canTap)];
    }

    // Pecah segmen tajwid tepat di batas kata kunci; warna tajwid tetap
    // dipertahankan dan hanya bobot huruf yang bertambah.
    final List<int> boundaries = <int>[0];
    for (final QuranHighlightRange range in local) {
      final int start = (range.start - segmentStart).clamp(
        0,
        segment.text.length,
      );
      final int end = (range.end - segmentStart).clamp(0, segment.text.length);
      if (start > 0) boundaries.add(start);
      if (end < segment.text.length) boundaries.add(end);
    }
    boundaries.sort();
    final List<int> unique = <int>[];
    for (final int boundary in boundaries) {
      if (unique.isEmpty || unique.last != boundary) {
        unique.add(boundary);
      }
    }
    if (unique.last != segment.text.length) {
      unique.add(segment.text.length);
    }

    final List<InlineSpan> spans = <InlineSpan>[];
    for (int i = 0; i < unique.length - 1; i++) {
      final int start = unique[i];
      final int end = unique[i + 1];
      if (end <= start) {
        continue;
      }
      final int absoluteStart = segmentStart + start;
      final bool highlighted = local.any(
        (QuranHighlightRange range) =>
            absoluteStart >= range.start && absoluteStart < range.end,
      );
      spans.add(
        _textSpan(
          segment.text.substring(start, end),
          highlighted ? style.copyWith(fontWeight: FontWeight.w800) : style,
          segment.rule,
          canTap,
        ),
      );
    }
    return spans;
  }

  TextSpan _textSpan(
    String text,
    TextStyle style,
    TajwidRule rule,
    bool canTap,
  ) {
    if (!canTap) {
      return TextSpan(text: text, style: style);
    }
    final TapGestureRecognizer recognizer = TapGestureRecognizer()
      ..onTap = () => _showDetail(rule);
    _recognizers.add(recognizer);
    return TextSpan(text: text, style: style, recognizer: recognizer);
  }
}

/// Teks ayat untuk latihan hafalan aktif.
///
/// Saat tidak ada kata yang disembunyikan, widget mendelegasikan ke
/// [QuranArabicText] agar warna tajwid tetap tampil. Saat aktif, kata
/// tersembunyi memakai placeholder tanpa teks Arab agar tidak bocor.
class QuranActiveRecallText extends StatelessWidget {
  final QuranVerse verse;
  final QuranRecallMode mode;
  final bool showTajwid;
  final double fontSize;
  final double maxHeight;
  final bool revealedAll;
  final Set<int> revealedWords;
  final ValueChanged<int> onRevealWord;
  final VoidCallback onRevealAll;
  final Set<TajwidRule> mutedRules;

  const QuranActiveRecallText({
    super.key,
    required this.verse,
    required this.mode,
    required this.showTajwid,
    required this.fontSize,
    this.maxHeight = 240,
    required this.revealedAll,
    required this.revealedWords,
    required this.onRevealWord,
    required this.onRevealAll,
    this.mutedRules = const <TajwidRule>{},
  });

  @override
  Widget build(BuildContext context) {
    if (mode == QuranRecallMode.off || revealedAll) {
      return QuranArabicText(
        verse: verse,
        showTajwid: showTajwid,
        fontSize: fontSize,
        maxHeight: maxHeight,
        mutedRules: mutedRules,
      );
    }
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final List<String> words = QuranRecallExercise.words(verse.arabic);
    final Set<int> hidden = QuranRecallExercise.hiddenWordIndexes(
      verse.arabic,
      mode,
    );
    if (hidden.isEmpty) {
      return QuranArabicText(
        verse: verse,
        showTajwid: showTajwid,
        fontSize: fontSize,
        maxHeight: maxHeight,
        mutedRules: mutedRules,
      );
    }
    final TextStyle base = QFlowArabicTypography.style(
      fontSize: fontSize,
      height: 1.85,
      color: scheme.onSurface,
    );

    if (mode == QuranRecallMode.continuation) {
      final int start = hidden.reduce((int a, int b) => a < b ? a : b);
      final int remaining = hidden.length;
      return ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: SingleChildScrollView(
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: Wrap(
              spacing: 6,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                for (int index = 0; index < start; index++)
                  Text(words[index], style: base),
                Semantics(
                  button: true,
                  label: QFlowL10n.of(context).quranPeekContinuation(remaining),
                  child: InkWell(
                    key: const ValueKey<String>('quran-recall-continuation'),
                    onTap: onRevealAll,
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.primaryContainer.withValues(alpha: 0.5),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: scheme.outlineVariant),
                      ),
                      child: Text(
                        QFlowL10n.of(context)
                            .quranContinuationHidden(remaining),
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: scheme.onPrimaryContainer,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: SingleChildScrollView(
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: Wrap(
            spacing: 6,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              for (int index = 0; index < words.length; index++)
                if (!hidden.contains(index) || revealedWords.contains(index))
                  Text(words[index], style: base)
                else
                  Semantics(
                    button: true,
                    label: QFlowL10n.of(context).quranWordHidden(index + 1),
                    child: InkWell(
                      key: ValueKey<String>('quran-recall-word-$index'),
                      onTap: () => onRevealWord(index),
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        width: 48,
                        height: fontSize * 1.1 + 14,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: scheme.primaryContainer.withValues(
                            alpha: 0.45,
                          ),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: scheme.outlineVariant),
                        ),
                        child: Text(
                          '•••',
                          style: TextStyle(
                            fontSize: 11,
                            color: scheme.onPrimaryContainer,
                          ),
                        ),
                      ),
                    ),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Tipografi Arab kanonik Q-Flow (`Amiri` + fallback Arab yang jelas & nyaman
/// di mata) dipakai konsisten di Quran, Latihan, Kosakata, dan Review.
abstract final class QFlowArabicTypography {
  static const String fontFamily = 'Amiri';
  static const List<String> fontFamilyFallback = <String>[
    'Noto Naskh Arabic',
    'Scheherazade New',
    'serif',
  ];

  static TextStyle style({
    required double fontSize,
    required Color color,
    double height = 1.95,
    FontWeight fontWeight = FontWeight.w400,
  }) {
    return TextStyle(
      fontFamily: fontFamily,
      fontFamilyFallback: fontFamilyFallback,
      fontSize: fontSize,
      height: height,
      color: color,
      fontWeight: fontWeight,
    );
  }
}

/// Warna potongan tajwid yang mengikuti standar aplikasi Al-Quran Indonesia
/// dan palet Model 6 (`docs/model_6.html`).
///
/// Seluruh warna bersih, jernih (bebas kesan kusam/coklat redup), dan lulus
/// kontras WCAG AA >= 4.5:1 di tema Sunlit Sand (terang) maupun Basalt Night
/// (gelap).
class TajwidPalette {
  TajwidPalette._();

  static Color colorFor(ColorScheme scheme, TajwidRule rule) {
    final bool dark = scheme.brightness == Brightness.dark;
    switch (rule) {
      case TajwidRule.ikhfa:
        return dark ? const Color(0xFFFF6B6B) : const Color(0xFFBE1B1B);
      case TajwidRule.ikhfaSyafawi:
        return dark ? const Color(0xFF818CF8) : const Color(0xFF4338CA);
      case TajwidRule.qalqalah:
        return dark ? const Color(0xFF4ADE80) : const Color(0xFF147236);
      case TajwidRule.idghamBighunnah:
        return dark ? const Color(0xFFC084FC) : const Color(0xFF7E22CE);
      case TajwidRule.idgham:
        return dark ? const Color(0xFF94A3B8) : const Color(0xFF475569);
      case TajwidRule.iqlab:
        return dark ? const Color(0xFF38BDF8) : const Color(0xFF0369A1);
      case TajwidRule.mad:
        // Emas Hangat (terang) / Limau Emas (gelap) — terpisah tegas (>= 45°)
        // dari Mad Far'i (Zaitun Emas / Oranye Emas).
        return dark ? const Color(0xFFA3E635) : const Color(0xFFA64B08);
      case TajwidRule.madBadal:
      case TajwidRule.madMunfasil:
        return dark ? const Color(0xFFF59E0B) : const Color(0xFF556B00);
      case TajwidRule.izharHalqi:
        return dark ? const Color(0xFF2DD4BF) : const Color(0xFF0B6A63);
      case TajwidRule.ghunnah:
        return dark ? const Color(0xFFF472B6) : const Color(0xFFBE185D);
      case TajwidRule.none:
        return scheme.onSurface;
    }
  }

  /// Memetakan label hukum katalog ke aturan warna yang sama dengan TextSpan.
  static TajwidRule ruleForLaw(String law) {
    switch (law.trim()) {
      case 'Mad Thabi’i':
      case 'Mad Lazim':
        return TajwidRule.mad;
      case 'Mad Badal':
        return TajwidRule.madBadal;
      case 'Mad Munfasil':
        return TajwidRule.madMunfasil;
      case 'Ghunnah':
        return TajwidRule.ghunnah;
      case 'Ikhfa':
        return TajwidRule.ikhfa;
      case 'Izhar Halqi':
        return TajwidRule.izharHalqi;
      case 'Ikhfa Syafawi':
        return TajwidRule.ikhfaSyafawi;
      case 'Qalqalah':
      case 'Qalqalah Kubra':
      case 'Qalqalah Sughra':
        return TajwidRule.qalqalah;
      case 'Ikhfa & Ghunnah':
        // Bahan anotasi sampel memakai label gabungan; warnanya mengikuti
        // ikhfa agar chip/badge tidak jatuh ke warna netral.
        return TajwidRule.ikhfa;
      case 'Idgham Bilaghunnah':
        return TajwidRule.idgham;
      case 'Idgham Bighunnah':
        return TajwidRule.idghamBighunnah;
      case 'Iqlab':
        return TajwidRule.iqlab;
      default:
        return TajwidRule.none;
    }
  }

  /// Warna label hukum untuk chip, lencana, dan legenda.
  static Color colorForLaw(ColorScheme scheme, String law) {
    return colorFor(scheme, ruleForLaw(law));
  }
}

/// Tombol murottal yang hanya memutar audio jika file qari benar-benar ada.
/// Tidak ada audio palsu/placeholder yang diputar.
class QuranAudioButton extends StatefulWidget {
  final Database? db;
  final QuranVerse verse;
  final String qariId;
  final String qariName;

  /// Service milik layar agar hanya satu audio aktif. Bila null, tombol
  /// membuat service sendiri (mis. bottom sheet General) dan membuangnya
  /// saat widget ditutup.
  final QariAudioService? audioService;

  const QuranAudioButton({
    super.key,
    required this.db,
    required this.verse,
    this.qariId = 'qari-001',
    this.qariName = 'Mishari Al-Ajamy',
    this.audioService,
  });

  @override
  State<QuranAudioButton> createState() => _QuranAudioButtonState();
}

class _QuranAudioButtonState extends State<QuranAudioButton> {
  late QariAudioService _audio;
  late bool _ownsAudio;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _attachService(widget.audioService);
  }

  @override
  void didUpdateWidget(covariant QuranAudioButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.audioService != widget.audioService) {
      if (_ownsAudio) {
        _audio.dispose();
      }
      _attachService(widget.audioService);
    }
  }

  void _attachService(QariAudioService? service) {
    _ownsAudio = service == null;
    _audio = service ?? QariAudioService();
  }

  Future<void> _toggle() async {
    if (_busy) {
      return;
    }
    setState(() => _busy = true);
    final QariAudioResult result = await _audio.toggle(
      verse: widget.verse,
      qariId: widget.qariId,
      qariName: widget.qariName,
    );
    if (!mounted) {
      return;
    }
    setState(() => _busy = false);
    final String? message = result.message;
    if (message != null && message.isNotEmpty) {
      _message(message);
    }
  }

  void _message(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  void dispose() {
    if (_ownsAudio) {
      _audio.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _audio,
      builder: (BuildContext context, Widget? child) {
        final QariAudioState state = _audio.state;
        final bool active = state.verseId == widget.verse.id;
        final bool loading = active && state.status == QariAudioStatus.loading;
        final bool playing = active && state.status == QariAudioStatus.playing;
        final bool paused = active && state.status == QariAudioStatus.paused;
        final bool completed =
            active && state.status == QariAudioStatus.completed;
        final bool missing = active && state.status == QariAudioStatus.missing;
        final bool failed = active && state.status == QariAudioStatus.error;

        final QFlowL10n l10n = QFlowL10n.of(context);
        final String label;
        final IconData icon;
        if (loading) {
          label = l10n.audioLoading;
          icon = Icons.hourglass_top;
        } else if (playing) {
          label = l10n.audioStop;
          icon = Icons.stop;
        } else if (paused) {
          label = l10n.audioResume;
          icon = Icons.play_arrow;
        } else if (completed) {
          label = l10n.audioReplay;
          icon = Icons.replay;
        } else if (missing) {
          label = l10n.audioMissing;
          icon = Icons.volume_off_outlined;
        } else if (failed) {
          label = l10n.audioRetry;
          icon = Icons.error_outline;
        } else {
          label = l10n.audioListenQari;
          icon = Icons.volume_up_outlined;
        }

        return OutlinedButton.icon(
          key: ValueKey<String>('qari-audio-state-${widget.verse.id}-$label'),
          onPressed: loading || _busy ? null : _toggle,
          icon: loading
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Icon(icon),
          label: Text(label),
        );
      },
    );
  }
}

/// Perekam mandiri tanpa database: menyimpan file AAC ke dokumen aplikasi.
class StudyRecorder extends StatefulWidget {
  const StudyRecorder({super.key});

  @override
  State<StudyRecorder> createState() => _StudyRecorderState();
}

class _StudyRecorderState extends State<StudyRecorder> {
  final AudioRecorder _recorder = AudioRecorder();
  final AudioPlayer _player = AudioPlayer();
  final Stopwatch _stopwatch = Stopwatch();
  StreamSubscription<PlayerState>? _playerStateSubscription;
  Timer? _timer;
  bool _recording = false;
  bool _playing = false;
  String? _path;
  Duration _elapsed = Duration.zero;
  String? _error;

  @override
  void initState() {
    super.initState();
    _playerStateSubscription = _player.playerStateStream.listen((
      PlayerState state,
    ) {
      if (mounted && state.processingState == ProcessingState.completed) {
        setState(() => _playing = false);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _stopwatch.stop();
    _playerStateSubscription?.cancel();
    _recorder.dispose();
    _player.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    await _player.stop();
    if (mounted) {
      setState(() {
        _error = null;
        _playing = false;
        _path = null;
      });
    }
    if (!await _recorder.hasPermission()) {
      setState(() => _error = 'Izin mikrofon ditolak.');
      return;
    }
    try {
      final Directory docs = await getApplicationDocumentsDirectory();
      final Directory audio = Directory(p.join(docs.path, 'audio'));
      if (!audio.existsSync()) {
        await audio.create(recursive: true);
      }
      final String path = p.join(
        audio.path,
        'study_${DateTime.now().microsecondsSinceEpoch}.aac',
      );
      await _recorder.start(
        const RecordConfig(
          encoder: AudioEncoder.aacLc,
          bitRate: 64000,
          sampleRate: 44100,
        ),
        path: path,
      );
      _stopwatch
        ..reset()
        ..start();
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) {
          return;
        }
        setState(() => _elapsed = _stopwatch.elapsed);
        if (_stopwatch.elapsed >= const Duration(minutes: 3)) {
          _stop();
        }
      });
      if (mounted) {
        setState(() {
          _recording = true;
          _elapsed = Duration.zero;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = QFlowL10n.of(context).recorderFailed('$e'));
      }
    }
  }

  Future<void> _stop() async {
    _timer?.cancel();
    _stopwatch.stop();
    final String? path;
    try {
      path = await _recorder.stop();
    } catch (e) {
      if (mounted) {
        setState(() {
          _recording = false;
          _error = QFlowL10n.of(context).recorderStopFailed('$e');
        });
      }
      return;
    }
    if (!mounted) {
      return;
    }
    setState(() {
      _recording = false;
      _path = path;
    });
    if (path != null) {
      try {
        await _player.setFilePath(path);
      } catch (e) {
        if (mounted) {
          setState(
            () => _error = QFlowL10n.of(context).recorderOpenFailed('$e'),
          );
        }
      }
    }
  }

  Future<void> _togglePlayback() async {
    final String? path = _path;
    if (path == null) {
      return;
    }
    if (_playing) {
      await _player.pause();
      if (mounted) {
        setState(() => _playing = false);
      }
      return;
    }
    try {
      if (_player.audioSource == null) {
        await _player.setFilePath(path);
      }
      if (_player.processingState == ProcessingState.completed) {
        await _player.seek(Duration.zero);
      }
      unawaited(_player.play());
      if (mounted) {
        setState(() => _playing = true);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = QFlowL10n.of(context).recorderPlayFailed('$e'));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _recording ? _stop : _start,
                icon: Icon(
                  _recording ? Icons.stop_circle : Icons.mic_none,
                  color: _recording ? scheme.error : null,
                ),
                label: Text(
                  _recording
                      ? QFlowL10n.of(context).recorderStop(_format(_elapsed))
                      : QFlowL10n.of(context).recorderRecord,
                ),
              ),
            ),
            if (_path != null) ...<Widget>[
              const SizedBox(width: 8),
              IconButton.outlined(
                onPressed: _togglePlayback,
                tooltip: QFlowL10n.of(context).recorderPlayTooltip,
                icon: Icon(_playing ? Icons.stop : Icons.play_arrow),
              ),
            ],
          ],
        ),
        if (_path != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              QFlowL10n.of(context).recorderSaved,
              style: TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant),
            ),
          ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              _error!,
              style: TextStyle(fontSize: 11.5, color: scheme.error),
            ),
          ),
      ],
    );
  }

  static String _format(Duration duration) {
    final int minutes = duration.inMinutes;
    final int seconds = duration.inSeconds.remainder(60);
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }
}
