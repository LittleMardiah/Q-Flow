import '../entities/qflow_content.dart';

/// Menyempitkan sorotan tajwid ke huruf pemicu, bukan seluruh kata/frasa.
///
/// Anotasi katalog dapat menandai satu kata penuh (mis. `سَبْعَ`) walaupun
/// hukum hanya terjadi pada satu huruf (`بْ`). Refiner ini membaca teks ayat
/// aktif, menemukan klaster huruf+harakat pemicu di dalam rentang anotasi, dan
/// memecah segmen menjadi:
///
/// * awalan tanpa warna,
/// * klaster pemicu berwarna (satu atau dua klaster untuk hukum nun/mim),
/// * sisa tanpa warna.
///
/// Anotasi yang sudah presisi (pemicu tepat di awal segmen) dibiarkan utuh agar
/// jumlah dan batas `TextSpan` stabil. Pemecahan hanya menghasilkan `TextSpan`
/// murni pada batas klaster huruf, sehingga penyambungan huruf Arab tetap utuh.
class TajwidHighlightRefiner {
  TajwidHighlightRefiner._();

  static const int _superscriptAlef = 0x0670;
  static const int _alef = 0x0627;
  static const int _waw = 0x0648;
  static const int _ya = 0x064A;
  static const int _nun = 0x0646;
  static const int _mim = 0x0645;
  static const int _ba = 0x0628;

  static const Set<int> _qalqalahLetters = <int>{
    0x0642, // ق
    0x0637, // ط
    0x0628, // ب
    0x062C, // ج
    0x062F, // د
  };
  static const Set<int> _idghamLetters = <int>{0x0644, 0x0631}; // ل ر
  static const Set<int> _idghamBighunnahLetters = <int>{
    0x064A, // ي
    0x0646, // ن
    0x0645, // م
    0x0648, // و
  };
  static const Set<int> _iqlabLetters = <int>{_ba};
  static const Set<int> _izharHalqiLetters = <int>{
    0x0621, // ء
    0x0623, // أ
    0x0624, // ؤ
    0x0625, // إ
    0x0626, // ئ
    0x0647, // ه
    0x0639, // ع
    0x062D, // ح
    0x063A, // غ
    0x062E, // خ
  };
  static const Set<int> _ikhfaLetters = <int>{
    0x062A, // ت
    0x062B, // ث
    0x062C, // ج
    0x062F, // د
    0x0630, // ذ
    0x0632, // ز
    0x0633, // س
    0x0634, // ش
    0x0635, // ص
    0x0636, // ض
    0x0637, // ط
    0x0638, // ظ
    0x0641, // ف
    0x0642, // ق
    0x0643, // ك
  };

  /// Mengembalikan segmen dengan sorotan yang dipersempit ke pemicu.
  ///
  /// [text] harus sama persis dengan gabungan seluruh [segments]. Bila tidak,
  /// segmen asli dikembalikan tanpa perubahan agar teks ayat tidak pernah
  /// berubah karena anotasi yang bergeser.
  static List<TajwidSegment> refine(String text, List<TajwidSegment> segments) {
    if (segments.isEmpty || text.isEmpty) {
      return segments;
    }
    final String joined = segments
        .map((TajwidSegment segment) => segment.text)
        .join();
    if (joined != text) {
      return segments;
    }
    final List<_Cluster> clusters = _clusters(text);
    if (clusters.isEmpty) {
      return segments;
    }
    final List<TajwidSegment> result = <TajwidSegment>[];
    int offset = 0;
    for (final TajwidSegment segment in segments) {
      final int start = offset;
      final int end = start + segment.text.length;
      offset = end;
      if (segment.rule == TajwidRule.none || segment.text.isEmpty) {
        _append(result, segment.text, TajwidRule.none);
        continue;
      }
      final List<_Span> spans = _triggerSpans(
        segment.rule,
        clusters,
        start,
        end,
      );
      if (spans.isEmpty) {
        _append(result, segment.text, segment.rule);
        continue;
      }
      int cursor = start;
      for (final _Span span in spans) {
        if (span.start > cursor) {
          _append(result, text.substring(cursor, span.start), TajwidRule.none);
        }
        _append(result, text.substring(span.start, span.end), segment.rule);
        cursor = span.end;
      }
      if (cursor < end) {
        _append(result, text.substring(cursor, end), TajwidRule.none);
      }
    }
    return List<TajwidSegment>.unmodifiable(_joinSplitClusters(result));
  }

  /// Anotasi katalog kadang berakhir di tengah klaster (mis. sebelum alif
  /// khanjariyah). Pindahkan tanda lanjutan ke segmen sebelumnya agar batas
  /// `TextSpan` tidak pernah memisahkan harakat dari huruf induknya.
  static List<TajwidSegment> _joinSplitClusters(List<TajwidSegment> segments) {
    final List<TajwidSegment> normalized = <TajwidSegment>[];
    for (final TajwidSegment segment in segments) {
      String text = segment.text;
      if (normalized.isNotEmpty) {
        int continuation = 0;
        while (continuation < text.length &&
            _isClusterContinuation(text.codeUnitAt(continuation))) {
          continuation++;
        }
        if (continuation > 0) {
          final TajwidSegment previous = normalized.removeLast();
          normalized.add(
            TajwidSegment(
              previous.text + text.substring(0, continuation),
              previous.rule,
            ),
          );
          text = text.substring(continuation);
        }
      }
      if (text.isNotEmpty) {
        normalized.add(TajwidSegment(text, segment.rule));
      }
    }
    return normalized;
  }

  static bool _isClusterContinuation(int code) {
    if (_isMark(code)) {
      return true;
    }
    // Low surrogate yang mengikuti high surrogate di segmen sebelumnya.
    return code >= 0xDC00 && code <= 0xDFFF;
  }

  static void _append(
    List<TajwidSegment> target,
    String text,
    TajwidRule rule, {
    bool sanitize = true,
  }) {
    if (text.isEmpty) {
      return;
    }
    // Tanda waqaf dan spasi tepi tidak pernah boleh berwarna, termasuk saat
    // anotasi sudah presisi dan tidak perlu dipersempit lagi.
    if (rule != TajwidRule.none && sanitize) {
      int first = 0;
      while (first < text.length && !_isLetter(text.codeUnitAt(first))) {
        first++;
      }
      if (first == text.length) {
        _append(target, text, TajwidRule.none);
        return;
      }
      int last = text.length;
      while (last > first) {
        final int code = text.codeUnitAt(last - 1);
        if (_isLetter(code) || _isMark(code) || _isWaqfMark(code)) {
          break;
        }
        last--;
      }
      _append(target, text.substring(0, first), TajwidRule.none);
      int cursor = first;
      for (int index = first; index < last; index++) {
        if (!_isWaqfMark(text.codeUnitAt(index))) {
          continue;
        }
        _append(target, text.substring(cursor, index), rule);
        _append(target, text.substring(index, index + 1), TajwidRule.none);
        cursor = index + 1;
      }
      _append(target, text.substring(cursor, last), rule, sanitize: false);
      _append(target, text.substring(last), TajwidRule.none);
      return;
    }
    if (target.isNotEmpty && target.last.rule == rule) {
      final TajwidSegment previous = target.removeLast();
      target.add(TajwidSegment(previous.text + text, rule));
      return;
    }
    target.add(TajwidSegment(text, rule));
  }

  static List<_Span> _triggerSpans(
    TajwidRule rule,
    List<_Cluster> clusters,
    int start,
    int end,
  ) {
    switch (rule) {
      case TajwidRule.qalqalah:
        final _Cluster? letter = _firstCluster(
          clusters,
          start,
          end,
          (_Cluster cluster) =>
              _qalqalahLetters.contains(cluster.letter) && cluster.hasSukun,
        );
        if (letter == null) {
          return const <_Span>[];
        }
        return <_Span>[_Span(letter.start, letter.end)];
      case TajwidRule.ghunnah:
        final _Cluster? letter = _firstCluster(
          clusters,
          start,
          end,
          (_Cluster cluster) =>
              (cluster.letter == _nun || cluster.letter == _mim) &&
              cluster.hasShadda,
        );
        if (letter == null) {
          return const <_Span>[];
        }
        return <_Span>[_Span(letter.start, letter.end)];
      case TajwidRule.ikhfa:
        return _nunSpans(clusters, start, end, _ikhfaLetters);
      case TajwidRule.izharHalqi:
        return _nunSpans(clusters, start, end, _izharHalqiLetters);
      case TajwidRule.idgham:
        return _nunSpans(clusters, start, end, _idghamLetters);
      case TajwidRule.idghamBighunnah:
        return _nunSpans(clusters, start, end, _idghamBighunnahLetters);
      case TajwidRule.iqlab:
        return _nunSpans(clusters, start, end, _iqlabLetters);
      case TajwidRule.ikhfaSyafawi:
        final _Cluster? source = _firstCluster(
          clusters,
          start,
          end,
          (_Cluster cluster) =>
              cluster.letter == _mim &&
              (cluster.hasSukun || cluster.isBareLetter),
        );
        if (source == null) {
          return const <_Span>[];
        }
        final _Cluster? target = _nextTarget(clusters, source, end);
        if (target == null || !_iqlabLetters.contains(target.letter)) {
          return const <_Span>[];
        }
        return <_Span>[
          _Span(source.start, source.end),
          _Span(target.start, target.end <= end ? target.end : end),
        ];
      case TajwidRule.mad:
      case TajwidRule.madBadal:
      case TajwidRule.madMunfasil:
        return _madSpans(clusters, start, end);
      case TajwidRule.none:
        return const <_Span>[];
    }
  }

  /// Nun sukun/tanwin + huruf sasaran, atau mim sukun + ba.
  ///
  /// Sumber dan sasaran dikembalikan sebagai dua rentang terpisah agar spasi
  /// dan tanda waqaf di antaranya tidak ikut berwarna.
  static List<_Span> _nunSpans(
    List<_Cluster> clusters,
    int start,
    int end,
    Set<int> targets,
  ) {
    for (final _Cluster source in clusters) {
      if (source.start < start || source.end > end || !source.isLetter) {
        continue;
      }
      final bool isSource =
          source.hasTanwin ||
          (source.letter == _nun && (source.hasSukun || source.isBareLetter));
      if (!isSource) {
        continue;
      }
      final _Cluster? target = _nextTarget(clusters, source, end);
      if (target == null || !targets.contains(target.letter)) {
        return const <_Span>[];
      }
      final int sourceEnd = _tanwinAlefEnd(clusters, source, target);
      return <_Span>[
        _Span(source.start, sourceEnd),
        _Span(target.start, target.end <= end ? target.end : end),
      ];
    }
    return const <_Span>[];
  }

  /// Mad: huruf mad (ا و ي / alif khanjariyah / maddah) beserta huruf
  /// berharakat yang memanjangkannya, tanpa kata lain di sebelahnya.
  static List<_Span> _madSpans(List<_Cluster> clusters, int start, int end) {
    for (int index = 0; index < clusters.length; index++) {
      final _Cluster cluster = clusters[index];
      if (cluster.start < start || cluster.end > end || !cluster.isLetter) {
        continue;
      }
      if (!_isMadLetter(cluster)) {
        continue;
      }
      int spanStart = cluster.start;
      if (index > 0) {
        final _Cluster previous = clusters[index - 1];
        if (previous.isLetter &&
            previous.end == cluster.start &&
            previous.start >= start &&
            _isLengtheningVowel(previous, cluster)) {
          spanStart = previous.start;
        }
      }
      return <_Span>[_Span(spanStart, cluster.end)];
    }
    return const <_Span>[];
  }

  static bool _isMadLetter(_Cluster cluster) {
    if (cluster.hasSuperscriptAlef || cluster.hasMaddah) {
      return true;
    }
    if (cluster.hasTanwin || cluster.hasAnyVowel || cluster.hasShadda) {
      return false;
    }
    return cluster.letter == _alef ||
        cluster.letter == _waw ||
        cluster.letter == _ya;
  }

  static bool _isLengtheningVowel(_Cluster previous, _Cluster mad) {
    if (mad.letter == _alef) {
      return previous.hasFatha || previous.hasSuperscriptAlef;
    }
    if (mad.letter == _waw) {
      return previous.hasDamma;
    }
    if (mad.letter == _ya) {
      return previous.hasKasra;
    }
    return false;
  }

  /// Huruf sasaran setelah sumber, melewati spasi, tanda waqaf, dan alif
  /// ortografis yang menempel pada tanwin fatha (`قًا`).
  static _Cluster? _nextTarget(
    List<_Cluster> clusters,
    _Cluster source,
    int end,
  ) {
    final int index = clusters.indexOf(source);
    if (index < 0) {
      return null;
    }
    int next = index + 1;
    if (source.hasTanwin &&
        next < clusters.length &&
        clusters[next].isLetter &&
        clusters[next].letter == _alef &&
        clusters[next].start == source.end) {
      next++;
    }
    for (; next < clusters.length; next++) {
      final _Cluster candidate = clusters[next];
      if (candidate.start >= end) {
        return null;
      }
      if (candidate.isLetter) {
        // Tanda yang menempel boleh melewati batas anotasi dan akan disatukan
        // kembali oleh _joinSplitClusters. Tatweel tidak boleh dipotong karena
        // akan memisahkan sambungan huruf; biarkan anotasi utuh.
        if (candidate.end > end && candidate.hasTatweel) {
          return null;
        }
        return candidate;
      }
    }
    return null;
  }

  static int _tanwinAlefEnd(
    List<_Cluster> clusters,
    _Cluster source,
    _Cluster target,
  ) {
    if (!source.hasTanwin) {
      return source.end;
    }
    final int index = clusters.indexOf(source);
    if (index < 0 || index + 1 >= clusters.length) {
      return source.end;
    }
    final _Cluster alef = clusters[index + 1];
    if (alef.isLetter &&
        alef.letter == _alef &&
        alef.start == source.end &&
        alef.end <= target.start) {
      return alef.end;
    }
    return source.end;
  }

  static _Cluster? _firstCluster(
    List<_Cluster> clusters,
    int start,
    int end,
    bool Function(_Cluster cluster) test,
  ) {
    for (final _Cluster cluster in clusters) {
      if (cluster.start < start) {
        continue;
      }
      if (cluster.end > end) {
        return null;
      }
      if (cluster.isLetter && test(cluster)) {
        return cluster;
      }
    }
    return null;
  }

  static List<_Cluster> _clusters(String text) {
    final List<_Cluster> clusters = <_Cluster>[];
    _Cluster? current;
    for (int index = 0; index < text.length; index++) {
      final int code = text.codeUnitAt(index);
      // Jangan pernah membelah surrogate pair. Karakter di luar BMP tidak
      // pernah menjadi pemicu, jadi cukup disimpan sebagai klaster netral.
      if (code >= 0xD800 && code <= 0xDBFF && index + 1 < text.length) {
        final int low = text.codeUnitAt(index + 1);
        if (low >= 0xDC00 && low <= 0xDFFF) {
          current = null;
          clusters.add(_Cluster.neutral(index, index + 2));
          index++;
          continue;
        }
      }
      // Tanda waqaf tetap netral walau menempel pada huruf sebelumnya, agar
      // tidak ikut berwarna saat pemicu berada tepat sebelum tanda tersebut.
      if (_isWaqfMark(code)) {
        current = null;
        clusters.add(_Cluster.neutral(index, index + 1));
        continue;
      }
      if (_isMark(code)) {
        if (current != null) {
          current.end = index + 1;
          current.marks.add(code);
        } else {
          clusters.add(_Cluster.neutral(index, index + 1));
        }
        continue;
      }
      if (code == 0x0640 && current != null) {
        // Tatweel menyambung huruf sebelumnya; jangan memecah klaster.
        current.end = index + 1;
        current.hasTatweel = true;
        continue;
      }
      if (_isLetter(code)) {
        current = _Cluster.letter(index, index + 1, code);
        clusters.add(current);
        continue;
      }
      current = null;
      clusters.add(_Cluster.neutral(index, index + 1));
    }
    return clusters;
  }

  static bool _isLetter(int code) {
    return (code >= 0x0621 && code <= 0x064A) ||
        (code >= 0x066E && code <= 0x06D3) ||
        (code >= 0x06FA && code <= 0x06FC) ||
        (code >= 0x0750 && code <= 0x077F);
  }

  static bool _isMark(int code) {
    return (code >= 0x0610 && code <= 0x061A) ||
        (code >= 0x064B && code <= 0x065F) ||
        code == _superscriptAlef ||
        (code >= 0x06D6 && code <= 0x06ED && !_isWaqfMark(code)) ||
        (code >= 0x08D3 && code <= 0x08FF);
  }

  /// Tanda baca/waqaf Utsmani yang harus tetap netral, termasuk saat
  /// menempel langsung pada huruf sebelumnya (`رَّبِّهِمۡۖ`).
  static bool _isWaqfMark(int code) {
    return (code >= 0x06D6 && code <= 0x06DC) ||
        code == 0x06DE ||
        (code >= 0x06E9 && code <= 0x06ED);
  }
}

class _Span {
  const _Span(this.start, this.end);

  final int start;
  final int end;
}

class _Cluster {
  _Cluster.letter(this.start, this.end, this.letter) : isLetter = true;

  _Cluster.neutral(this.start, this.end) : isLetter = false, letter = -1;

  int start;
  int end;
  final int letter;
  final bool isLetter;
  bool hasTatweel = false;
  final Set<int> marks = <int>{};

  bool get hasFatha => marks.contains(0x064E);
  bool get hasDamma => marks.contains(0x064F);
  bool get hasKasra => marks.contains(0x0650);
  bool get hasShadda => marks.contains(0x0651);
  bool get hasMaddah => marks.contains(0x0653);
  bool get hasSuperscriptAlef => marks.contains(0x0670);
  bool get hasSukun => marks.contains(0x0652) || marks.contains(0x06E1);
  bool get hasTanwin => marks.any(
    (int mark) =>
        mark == 0x064B || mark == 0x064C || mark == 0x064D || mark == 0x0657,
  );
  bool get hasAnyVowel => hasFatha || hasDamma || hasKasra || hasTanwin;

  /// Nun/mim tanpa harakat pendek dianggap sukun dalam teks Utsmani.
  bool get isBareLetter => !hasAnyVowel && !hasShadda && !hasSukun;
}
