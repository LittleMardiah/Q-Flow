/// Mesin aturan tajwid konservatif untuk menghasilkan kandidat markup.
///
/// Aturan sengaja dibuat sempit: pola yang ambigu (mis. mad 'aridh,
/// qalqalah kubra tanpa sukun) dilewati, bukan dipaksakan. Mad badal dan
/// mad munfasil hanya ditandai bila harakat hamza dan batas katanya jelas.
/// Setiap span selalu berada di batas klaster huruf+harakat, sehingga hasilnya
/// dapat direkonstruksi persis menjadi teks Arab asli.
library;

/// Hasil generasi untuk satu ayat.
class TajwidGeneratedVerse {
  const TajwidGeneratedVerse({
    required this.markup,
    required this.laws,
    required this.tagCount,
  });

  final String markup;
  final List<String> laws;
  final int tagCount;

  bool get isEmpty => tagCount == 0;
}

/// Satu kandidat ayat yang siap ditinjau/dimasukkan ke katalog.
class TajwidCandidate {
  const TajwidCandidate({
    required this.verseId,
    required this.surah,
    required this.ayah,
    required this.markup,
    required this.laws,
    required this.tagCount,
  });

  final String verseId;
  final int surah;
  final int ayah;
  final String markup;
  final List<String> laws;
  final int tagCount;
}

/// Mesin aturan tajwid deterministik.
class TajwidRuleEngine {
  TajwidRuleEngine._();

  static const String madThabii = 'Mad Thabi’i';
  static const String madLazim = 'Mad Lazim';
  static const String madBadal = 'Mad Badal';
  static const String madMunfasil = 'Mad Munfasil';
  static const String ikhfa = 'Ikhfa';
  static const String izharHalqi = 'Izhar Halqi';
  static const String ikhfaSyafawi = 'Ikhfa Syafawi';
  static const String ghunnah = 'Ghunnah';
  static const String idgham = 'Idgham Bilaghunnah';
  static const String idghamBighunnah = 'Idgham Bighunnah';
  static const String iqlab = 'Iqlab';
  static const String qalqalah = 'Qalqalah';

  static const int _fatha = 0x064E;
  static const int _damma = 0x064F;
  static const int _kasra = 0x0650;
  static const int _shadda = 0x0651;
  static const int _maddah = 0x0653;
  static const int _superscriptAlef = 0x0670;
  static const int _sukun = 0x0652;
  static const int _sukunUthmani = 0x06E1;
  static const int _tanwinFathaUthmani = 0x0657;
  static const List<int> _tanwin = <int>[
    0x064B,
    0x064C,
    0x064D,
    _tanwinFathaUthmani,
  ];

  static const Set<int> _idghamLetters = <int>{0x0644, 0x0631}; // ل ر
  // Idgham bighunnah hanya berlaku lintas kata; dalam satu kata (دُنْيَا)
  // nun sukun dibaca jelas (izhar mutlak), jadi tidak ditandai.
  static const Set<int> _idghamBighunnahLetters = <int>{
    0x064A, // ي
    0x0646, // ن
    0x0645, // م
    0x0648, // و
  };
  static const Set<int> _iqlabLetters = <int>{0x0628}; // ب
  // Huruf halqi: ء ه ع ح غ خ. Nun sukun/tanwin dibaca jelas (izhar).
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
  static const Set<int> _qalqalahLetters = <int>{
    0x0642, // ق
    0x0637, // ط
    0x0628, // ب
    0x062C, // ج
    0x062F, // د
  };
  static const Set<int> _hamzaLetters = <int>{
    0x0621,
    0x0623,
    0x0624,
    0x0625,
    0x0626,
  };

  static const Map<String, int> _lawPriority = <String, int>{
    madLazim: 0,
    madMunfasil: 1,
    madBadal: 2,
    iqlab: 3,
    ikhfaSyafawi: 4,
    idghamBighunnah: 5,
    ghunnah: 6,
    idgham: 7,
    izharHalqi: 8,
    ikhfa: 9,
    qalqalah: 10,
    madThabii: 11,
  };

  /// Apakah karakter merupakan huruf Arab (bukan harakat/tanda).
  static bool _isLetter(int c) {
    return (c >= 0x0621 && c <= 0x064A) ||
        (c >= 0x066E && c <= 0x06D3) ||
        (c >= 0x06FA && c <= 0x06FC) ||
        (c >= 0x0750 && c <= 0x077F);
  }

  static bool _isMark(int c) {
    return (c >= 0x0610 && c <= 0x061A) ||
        (c >= 0x064B && c <= 0x065F) ||
        c == 0x0670 ||
        (c >= 0x06D6 && c <= 0x06ED) ||
        (c >= 0x08D3 && c <= 0x08FF);
  }

  /// Menghapus seluruh tag `[nama]`/`[/nama]` dari markup.
  static String stripTags(String markup) {
    return markup.replaceAll(RegExp(r'\[/?[a-z_]+\]'), '');
  }

  /// Apakah markup merekonstruksi teks asli persis dan berisi minimal satu tag.
  static bool isValidMarkup(String markup, String arabic) {
    if (markup.isEmpty || arabic.isEmpty) {
      return false;
    }
    if (stripTags(markup) != arabic) {
      return false;
    }
    return RegExp(r'\[[a-z_]+\]').hasMatch(markup);
  }

  /// Menghasilkan markup untuk satu ayat, atau markup kosong bila tidak ada
  /// pola berkonfidensi tinggi.
  static TajwidGeneratedVerse generate(String arabic) {
    final List<_Cluster> clusters = _clusters(arabic);
    if (clusters.isEmpty) {
      return const TajwidGeneratedVerse(
        markup: '',
        laws: <String>[],
        tagCount: 0,
      );
    }
    final bool compactVerse = _isMuqattaat(clusters, arabic);
    final List<_Span> raw = <_Span>[];

    for (int i = 0; i < clusters.length; i++) {
      final _Cluster current = clusters[i];
      final _Cluster? previous = i > 0 ? clusters[i - 1] : null;
      final _Cluster? next = i + 1 < clusters.length ? clusters[i + 1] : null;
      final _Cluster? nextNext = i + 2 < clusters.length
          ? clusters[i + 2]
          : null;

      // Ghunnah: nun/mim bertasydid.
      if ((current.letter == 0x0646 || current.letter == 0x0645) &&
          current.hasShadda) {
        raw.add(_Span(current.start, current.end, 'ghunnah', ghunnah));
      }

      // Idgham bilaghunnah / ikhfa: nun sukun atau tanwin + huruf berikutnya.
      final bool hasTanwin = current.hasTanwin;
      // Sumber ikhfa/idgham hanya nun sukun atau tanwin, bukan sembarang
      // huruf bersukun. Teks Utsmani sering menulis nun sukun tanpa tanda
      // sukun (mis. مِن ضَرِيع), jadi nun tanpa harakat dianggap sukun.
      final bool bareNun =
          current.letter == 0x0646 &&
          !current.hasAnyVowel &&
          !current.hasTanwin &&
          !current.hasShadda;
      final bool nunSource = bareNun || hasTanwin;
      if (nunSource) {
        // Teks Utsmani menulis tanwin fatha + alif (مَٰ/مًا). Alif itu
        // ortografis; huruf yang dibaca setelahnya adalah awal kata
        // berikutnya. Gunakan kata berikutnya sebagai sasaran hanya bila
        // alif benar-benar menempel pada tanwin dan kata berikutnya terpisah.
        final _Cluster? target =
            _tanwinAlifTarget(
              current: current,
              next: next,
              nextNext: nextNext,
            ) ??
            next;
        if (target != null) {
          final int start = hasTanwin && !current.hasSukun
              ? current.firstTanwinIndex
              : current.start;
          final bool crossWord = target.start > current.end;
          if (_iqlabLetters.contains(target.letter)) {
            // Iqlab: nun sukun/tanwin bertemu ba, dengan ghunnah.
            raw.add(_Span(start, target.end, 'iqlab', iqlab));
          } else if (crossWord &&
              _idghamBighunnahLetters.contains(target.letter)) {
            // Lintas kata nun/tanwin bertemu ya/nun/mim/waw: lebur + dengung.
            raw.add(
              _Span(start, target.end, 'idgham_bighunnah', idghamBighunnah),
            );
          } else if (_idghamLetters.contains(target.letter)) {
            raw.add(_Span(start, target.end, 'idgham', idgham));
          } else if (_izharHalqiLetters.contains(target.letter)) {
            // Izhar halqi: nun sukun/tanwin bertemu salah satu huruf halqi.
            raw.add(_Span(start, target.end, 'izhar_halqi', izharHalqi));
          } else if (_ikhfaLetters.contains(target.letter)) {
            raw.add(_Span(start, target.end, 'ikhfa', ikhfa));
          }
        }
      }

      // Ikhfa syafawi: mim sukun bertemu ba. Hanya lintas kata agar mim
      // tanpa harakat di tengah kata tidak salah dianggap sakinah.
      final bool bareMeem =
          current.letter == 0x0645 &&
          !current.hasAnyVowel &&
          !current.hasTanwin &&
          !current.hasShadda;
      if ((current.hasSukun || bareMeem) &&
          current.letter == 0x0645 &&
          next != null &&
          next.start > current.end &&
          next.letter == 0x0628) {
        raw.add(_Span(current.start, next.end, 'ikhfa_syafawi', ikhfaSyafawi));
      }

      // Qalqalah sughra: huruf qalqalah bersukun.
      if (_qalqalahLetters.contains(current.letter) && current.hasSukun) {
        raw.add(_Span(current.start, current.end, 'qalqalah', qalqalah));
      }

      // Mad lazim: maddah pada ayat muqatta'at atau diikuti sukun/syaddah.
      if (current.hasMaddah) {
        final bool sameWordNext = next != null && next.start == current.end;
        final bool badal =
            previous != null &&
            previous.end == current.start &&
            _hamzaLetters.contains(previous.letter);
        // Mad lazim yang aman dikenali: maddah pada alef yang diikuti huruf
        // bertasydid, atau seluruh ayat berupa huruf muqatta'at. Waw/ya
        // bermaddah pada teks Utsmani sering berupa tanda lain (mis. mad
        // silah), jadi tidak dipaksakan.
        final bool alefBeforeShadda =
            current.letter == 0x0627 && sameWordNext && next.hasShadda;
        if (!badal && (compactVerse || alefBeforeShadda)) {
          raw.add(_Span(current.start, current.end, 'mad', madLazim));
        } else if (!badal &&
            _isMadMunfasil(current: current, previous: previous, next: next)) {
          raw.add(
            _Span(current.start, current.end, 'mad_munfasil', madMunfasil),
          );
        }
        continue;
      }

      // Mad badal: hamza berharakat diikuti huruf mad yang sesuai dalam
      // kata yang sama. Harakat hamza wajib cocok agar أَوْ/أَيُّ tidak
      // salah ditandai sebagai badal.
      if (_isMadBadal(current: current, previous: previous, next: next)) {
        raw.add(_Span(current.start, current.end, 'mad_badal', madBadal));
        continue;
      }

      // Mad thabi'i: mad letter dengan harakat sebelumnya yang sesuai.
      final bool madThabiiSpan = _isMadThabii(
        current: current,
        previous: previous,
        next: next,
      );
      if (madThabiiSpan) {
        raw.add(_Span(current.start, current.end, 'mad', madThabii));
      }
    }

    final List<_Span> selected = _resolveOverlaps(raw);
    if (selected.isEmpty) {
      return const TajwidGeneratedVerse(
        markup: '',
        laws: <String>[],
        tagCount: 0,
      );
    }

    final String markup = _render(arabic, selected);
    if (!isValidMarkup(markup, arabic)) {
      return const TajwidGeneratedVerse(
        markup: '',
        laws: <String>[],
        tagCount: 0,
      );
    }
    final List<String> laws = <String>[];
    for (final _Span span in selected) {
      if (!laws.contains(span.law)) {
        laws.add(span.law);
      }
    }
    laws.sort(
      (String a, String b) =>
          (_lawPriority[a] ?? 99).compareTo(_lawPriority[b] ?? 99),
    );
    return TajwidGeneratedVerse(
      markup: markup,
      laws: List<String>.unmodifiable(laws),
      tagCount: selected.length,
    );
  }

  /// Heuristik aman untuk ayat muqatta'at: tanpa spasi, maksimal enam huruf,
  /// dan seluruh hurufnya berasal dari huruf muqatta'at yang lazim.
  static bool _isMuqattaat(List<_Cluster> clusters, String arabic) {
    if (arabic.contains(' ') || clusters.isEmpty || clusters.length > 6) {
      return false;
    }
    const Set<int> muqattaatLetters = <int>{
      0x0627, // ا
      0x0644, // ل
      0x0645, // م
      0x0635, // ص
      0x0631, // ر
      0x0643, // ك
      0x0647, // ه
      0x064A, // ي
      0x0639, // ع
      0x0637, // ط
      0x0633, // س
      0x062D, // ح
      0x0642, // ق
      0x0646, // ن
    };
    return clusters.every(
      (_Cluster cluster) => muqattaatLetters.contains(cluster.letter),
    );
  }

  /// Mad badal: hamza + alef/waw/ya dalam satu kata, dengan harakat hamza
  /// yang sesuai (fatha/damma/kasra). Huruf mad harus tanpa harakat pendek
  /// dan bukan akhir ayat agar tidak bercampur mad 'aridh.
  static bool _isMadBadal({
    required _Cluster current,
    required _Cluster? previous,
    required _Cluster? next,
  }) {
    if (previous == null || next == null) {
      return false;
    }
    if (previous.end != current.start ||
        !_hamzaLetters.contains(previous.letter)) {
      return false;
    }
    if (current.hasTanwin || current.hasAnyVowel) {
      return false;
    }
    int requiredVowel;
    if (current.letter == 0x0627) {
      requiredVowel = _fatha;
    } else if (current.letter == 0x0648) {
      requiredVowel = _damma;
    } else if (current.letter == 0x064A) {
      requiredVowel = _kasra;
    } else {
      return false;
    }
    // أَوْ (fatha + waw) dan أَيُّ (fatha + ya) bukan mad badal.
    return previous.marks.contains(String.fromCharCode(requiredVowel));
  }

  /// Mad munfasil: huruf mad bermaddah di akhir kata bertemu hamza awal
  /// kata berikutnya. Maddah pada teks Utsmani menjadi bukti panjang yang
  /// eksplisit; tanpa maddah pola ini dibiarkan untuk tinjauan manual.
  static bool _isMadMunfasil({
    required _Cluster current,
    required _Cluster? previous,
    required _Cluster? next,
  }) {
    if (previous == null || next == null) {
      return false;
    }
    if (next.start <= current.end || !_hamzaLetters.contains(next.letter)) {
      return false;
    }
    if (previous.end != current.start ||
        current.hasTanwin ||
        current.hasAnyVowel) {
      return false;
    }
    int requiredVowel;
    if (current.letter == 0x0627) {
      requiredVowel = _fatha;
    } else if (current.letter == 0x0648) {
      requiredVowel = _damma;
    } else if (current.letter == 0x064A) {
      requiredVowel = _kasra;
    } else {
      return false;
    }
    return previous.marks.contains(String.fromCharCode(requiredVowel));
  }

  static bool _isMadThabii({
    required _Cluster current,
    required _Cluster? previous,
    required _Cluster? next,
  }) {
    // Mad di akhir ayat adalah mad 'aridh, bukan thabi'i.
    if (next == null) {
      return false;
    }
    // Lintas kata: mad sebelum alif wasl (ٱ) elided, sedangkan mad sebelum
    // hamza adalah mad munfasil. Keduanya bukan mad thabi'i.
    if (next.start > current.end) {
      if (next.letter == 0x0671 || _hamzaLetters.contains(next.letter)) {
        return false;
      }
    }
    final bool superscriptAlef = current.marks.contains(
      String.fromCharCode(_superscriptAlef),
    );
    // Teks Utsmani menulis mad pendek sebagai fatha + alef superscript pada
    // huruf yang sama (مَٰ). Fatha berada di klaster ini, bukan di huruf
    // sebelumnya, sehingga tidak boleh bergantung pada previous.marks.
    final bool ownFatha = current.marks.contains(String.fromCharCode(_fatha));
    if (superscriptAlef && ownFatha) {
      if (next.start == current.end &&
          (next.hasSukun ||
              next.hasShadda ||
              _hamzaLetters.contains(next.letter))) {
        return false;
      }
      if (next.start > current.end && _hamzaLetters.contains(next.letter)) {
        return false;
      }
      return true;
    }
    int? requiredVowel;
    if (superscriptAlef || current.letter == 0x0627) {
      requiredVowel = _fatha;
    } else if (current.letter == 0x0648) {
      requiredVowel = _damma;
    } else if (current.letter == 0x064A) {
      requiredVowel = _kasra;
    } else {
      return false;
    }
    if (previous == null || previous.end != current.start) {
      return false;
    }
    // Alef setelah hamza adalah mad badal, bukan thabi'i.
    if (current.letter == 0x0627 && _hamzaLetters.contains(previous.letter)) {
      return false;
    }
    if (!previous.marks.contains(String.fromCharCode(requiredVowel))) {
      return false;
    }
    // Huruf mad tidak boleh berharakat pendek/tanwin. Khusus huruf dengan
    // alef superscript, fatha pada huruf yang sama justru penanda mad.
    if (current.hasTanwin) {
      return false;
    }
    if (current.hasAnyVowel && !superscriptAlef) {
      return false;
    }
    // Mad muttasil/wajib (bertemu hamza) dan mad lazim tidak diberi tag
    // thabi'i; biarkan polanya untuk review manual.
    if (next.start == current.end) {
      if (next.hasSukun || next.hasShadda) {
        return false;
      }
      if (_hamzaLetters.contains(next.letter)) {
        return false;
      }
    }
    return true;
  }

  /// Sasaran setelah tanwin + alif ortografis pada kata yang sama.
  ///
  /// Hanya dipakai bila alif berada tepat setelah tanwin dan kata berikutnya
  /// benar-benar terpisah oleh spasi. Ini mencegah alif wasl atau alif biasa
  /// di tengah kata diperlakukan sebagai jembatan.
  static _Cluster? _tanwinAlifTarget({
    required _Cluster current,
    required _Cluster? next,
    required _Cluster? nextNext,
  }) {
    if (!current.hasTanwin || next == null || nextNext == null) {
      return null;
    }
    if (next.letter != 0x0627 || next.start != current.end) {
      return null;
    }
    if (nextNext.start <= next.end) {
      return null;
    }
    return nextNext;
  }

  static List<_Span> _resolveOverlaps(List<_Span> raw) {
    raw.sort((_Span a, _Span b) {
      final int byPriority = (_lawPriority[a.law] ?? 99).compareTo(
        _lawPriority[b.law] ?? 99,
      );
      return byPriority != 0 ? byPriority : a.start.compareTo(b.start);
    });
    final List<_Span> selected = <_Span>[];
    for (final _Span candidate in raw) {
      final bool overlaps = selected.any(
        (_Span other) =>
            candidate.start < other.end && other.start < candidate.end,
      );
      if (!overlaps) {
        selected.add(candidate);
      }
    }
    selected.sort((_Span a, _Span b) => a.start.compareTo(b.start));
    return selected;
  }

  static String _render(String arabic, List<_Span> spans) {
    final StringBuffer buffer = StringBuffer();
    int cursor = 0;
    for (final _Span span in spans) {
      buffer.write(arabic.substring(cursor, span.start));
      buffer.write('[${span.tag}]');
      buffer.write(arabic.substring(span.start, span.end));
      buffer.write('[/${span.tag}]');
      cursor = span.end;
    }
    buffer.write(arabic.substring(cursor));
    return buffer.toString();
  }

  static List<_Cluster> _clusters(String arabic) {
    final List<_Cluster> result = <_Cluster>[];
    int i = 0;
    while (i < arabic.length) {
      final int code = arabic.codeUnitAt(i);
      if (!_isLetter(code)) {
        i++;
        continue;
      }
      int end = i + 1;
      while (end < arabic.length && _isMark(arabic.codeUnitAt(end))) {
        end++;
      }
      result.add(
        _Cluster(
          start: i,
          end: end,
          letter: code,
          marks: arabic.substring(i + 1, end),
        ),
      );
      i = end;
    }
    return result;
  }
}

class _Cluster {
  const _Cluster({
    required this.start,
    required this.end,
    required this.letter,
    required this.marks,
  });

  final int start;
  final int end;
  final int letter;
  final String marks;

  bool get hasShadda =>
      marks.contains(String.fromCharCode(TajwidRuleEngine._shadda));
  bool get hasSukun =>
      marks.contains(String.fromCharCode(TajwidRuleEngine._sukun)) ||
      marks.contains(String.fromCharCode(TajwidRuleEngine._sukunUthmani));
  bool get hasMaddah =>
      marks.contains(String.fromCharCode(TajwidRuleEngine._maddah));
  bool get hasAnyVowel =>
      marks.contains(String.fromCharCode(0x064E)) ||
      marks.contains(String.fromCharCode(0x064F)) ||
      marks.contains(String.fromCharCode(0x0650));
  bool get hasTanwin => TajwidRuleEngine._tanwin.any(
    (int code) => marks.contains(String.fromCharCode(code)),
  );

  int get firstTanwinIndex {
    for (int i = 0; i < marks.length; i++) {
      final int code = marks.codeUnitAt(i);
      if (code == 0x064B ||
          code == 0x064C ||
          code == 0x064D ||
          code == TajwidRuleEngine._tanwinFathaUthmani) {
        return start + 1 + i;
      }
    }
    return start;
  }
}

class _Span {
  const _Span(this.start, this.end, this.tag, this.law);

  final int start;
  final int end;
  final String tag;
  final String law;
}
