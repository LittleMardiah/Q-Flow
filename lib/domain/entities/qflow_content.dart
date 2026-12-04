/// Model konten lokal untuk alur Study Q-Flow.
///
/// Korpus tahap ini sengaja kecil (sampel terkurasi) agar seluruh alur
/// Quran, Vocabulary, Tajwid, dan General dapat diuji end-to-end sebelum
/// pengisian korpus penuh. Tidak ada teks yang diambil dari jaringan.
library;

import '../services/tajwid_highlight_refiner.dart';

enum TajwidRule {
  none,
  mad,
  madBadal,
  madMunfasil,
  ghunnah,
  ikhfa,
  izharHalqi,
  ikhfaSyafawi,
  qalqalah,
  idgham,
  idghamBighunnah,
  iqlab,
}

class TajwidSegment {
  final String text;
  final TajwidRule rule;

  const TajwidSegment(this.text, this.rule);
}

/// Satu hukum yang terdeteksi pada ayat beserta jumlah segmen berwarnanya.
class TajwidLawCount {
  final String law;
  final int segments;

  const TajwidLawCount({required this.law, required this.segments});

  String get label => '$law · $segments segmen';
}

/// Satu pilihan surah untuk pemilih Surah halaman Baca Quran Model 6.
class QuranSurahOption {
  final int number;
  final String name;
  final String arabicName;
  final int ayahCount;

  const QuranSurahOption({
    required this.number,
    required this.name,
    this.arabicName = '',
    this.ayahCount = 0,
  });

  /// Label pemilih: `1. Al-Fatihah (7 Ayat)`.
  String get label => '$number. $name ($ayahCount Ayat)';
}

class QuranVerse {
  final String id;
  final int juz;
  final String surah;

  /// Nomor surah 1..114. Dipakai untuk kunci audio kanonik `surah:ayah`.
  /// Boleh null pada data lama; pemanggil dapat menurunkannya dari [id].
  final int? surahNumber;
  final int ayah;
  final String arabic;
  final String translation;
  final String tajwidMarkup;

  const QuranVerse({
    required this.id,
    required this.juz,
    required this.surah,
    this.surahNumber,
    required this.ayah,
    required this.arabic,
    required this.translation,
    this.tajwidMarkup = '',
  });

  String get reference => '$surah : $ayah';

  /// Kunci audio kanonik. Id korpus penuh sudah berbentuk `surah:ayah`;
  /// data sampel memakai [surahNumber] agar tetap memetakan ke kunci yang sama.
  String get audioKey {
    final RegExpMatch? canonical = RegExp(r'^(\d+):(\d+)$').firstMatch(id);
    if (canonical != null) {
      return '${canonical.group(1)}:${canonical.group(2)}';
    }
    if (surahNumber != null) {
      return '$surahNumber:$ayah';
    }
    return reference.replaceAll(' : ', ':');
  }

  String get location => 'Juz $juz • $surah : $ayah';

  String get _validTajwidMarkup =>
      isValidTajwidMarkup(tajwidMarkup, arabic) ? tajwidMarkup : '';

  /// Teks Arab asli tanpa penanda warna.
  ///
  /// Markup hanya dipakai bila hasil akhirnya identik dengan [arabic]. Dengan
  /// begitu anotasi yang rusak/bergeser tidak pernah mengubah teks ayat.
  String get plainArabic => arabic;

  List<TajwidSegment> get tajwidSegments {
    final String markup = _validTajwidMarkup;
    if (markup.isEmpty) {
      return <TajwidSegment>[TajwidSegment(arabic, TajwidRule.none)];
    }
    return TajwidHighlightRefiner.refine(arabic, _parseMarkup(markup));
  }

  /// True bila seluruh teks di dalam markup merekonstruksi [arabic] persis.
  static bool isValidTajwidMarkup(String markup, String arabic) {
    if (markup.isEmpty) {
      return false;
    }
    final List<TajwidSegment> segments = _parseMarkup(markup);
    final String plain = segments
        .map((TajwidSegment segment) => segment.text)
        .join();
    return plain == arabic &&
        segments.any(
          (TajwidSegment segment) =>
              segment.rule != TajwidRule.none && segment.text.isNotEmpty,
        );
  }

  static List<TajwidSegment> _parseMarkup(String markup) {
    final RegExp pattern = RegExp(
      r'\[(mad_badal|mad_munfasil|mad|ghunnah|ikhfa|izhar_halqi|ikhfa_syafawi|qalqalah|idgham|idgham_bighunnah|iqlab)\](.*?)\[/\1\]',
    );
    final List<TajwidSegment> segments = <TajwidSegment>[];
    int cursor = 0;
    for (final RegExpMatch match in pattern.allMatches(markup)) {
      if (match.start > cursor) {
        segments.add(
          TajwidSegment(markup.substring(cursor, match.start), TajwidRule.none),
        );
      }
      segments.add(
        TajwidSegment(match.group(2) ?? '', _ruleFrom(match.group(1) ?? '')),
      );
      cursor = match.end;
    }
    if (cursor < markup.length) {
      segments.add(TajwidSegment(markup.substring(cursor), TajwidRule.none));
    }
    return segments;
  }

  static TajwidRule _ruleFrom(String value) {
    switch (value) {
      case 'mad':
        return TajwidRule.mad;
      case 'mad_badal':
        return TajwidRule.madBadal;
      case 'mad_munfasil':
        return TajwidRule.madMunfasil;
      case 'ghunnah':
        return TajwidRule.ghunnah;
      case 'ikhfa':
        return TajwidRule.ikhfa;
      case 'izhar_halqi':
        return TajwidRule.izharHalqi;
      case 'ikhfa_syafawi':
        return TajwidRule.ikhfaSyafawi;
      case 'qalqalah':
        return TajwidRule.qalqalah;
      case 'idgham':
        return TajwidRule.idgham;
      case 'idgham_bighunnah':
        return TajwidRule.idghamBighunnah;
      case 'iqlab':
        return TajwidRule.iqlab;
      default:
        return TajwidRule.none;
    }
  }
}

class VocabularyItem {
  final String id;
  final String word;
  final String arabic;
  final String category;
  final String exampleArabic;
  final String exampleTranslation;

  /// Akar kata (mis. "ك ت ب" untuk كِتَابٌ). Opsional: entri kurasi lama
  /// belum memiliki akar, sehingga UI hanya menampilkannya bila tersedia.
  final String root;

  /// Rujukan ayat Al-Qur'an (id kanonik `surah:ayah`) yang memuat kata ini.
  /// Opsional dan hanya ditampilkan bila korpus aktif benar-benar memiliki
  /// ayatnya, sehingga rujukan tidak pernah dikarang atau menunjuk ayat hilang.
  final String quranVerseId;

  const VocabularyItem({
    required this.id,
    required this.word,
    required this.arabic,
    required this.category,
    required this.exampleArabic,
    required this.exampleTranslation,
    this.root = '',
    this.quranVerseId = '',
  });

  bool get hasRoot => root.trim().isNotEmpty;

  bool get hasQuranContext => quranVerseId.trim().isNotEmpty;

  /// Karakter tak terlihat (zero-width/BOM/arah) dan tanda baca Arab.
  /// Karakter ini sering ikut tersalin dari clipboard, tetapi tidak pernah
  /// mengubah kata yang dimaksud, sehingga dibuang dari kedua sisi pencarian.
  static final RegExp _arabicNoise = RegExp(
    r'[\u064B-\u065F\u0670\u0640\u200B-\u200F\u202A-\u202E\uFEFF]',
  );

  /// Merapatkan spasi/tab/newline berlebih agar "ك  ت  ب" setara "ك ت ب".
  static String _collapseSpaces(String value) {
    return value.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  /// Membuang harakat, tanwin, sukun, tatweel, dan karakter tak terlihat agar
  /// pencarian Arab tetap cocok saat pengguna mengetik tanpa tanda baca.
  /// Spasi berlebih juga dirapatkan supaya query ekstrem tetap deterministik.
  static String normalizeArabic(String value) {
    return _collapseSpaces(value.replaceAll(_arabicNoise, ''));
  }

  /// Akar kata diketik bebas: `ك ت ب`, `ك-ت-ب`, dan `كتب` harus setara.
  static String normalizeRoot(String value) {
    return normalizeArabic(value).replaceAll(RegExp(r'[\s\-_·]'), '');
  }

  bool matches(String query) {
    // Query ekstrem (spasi berlebih, harakat saja, teks sangat panjang) dinorma-
    // lisasi dengan aturan yang sama di kedua sisi agar hasil tidak bergantung
    // pada bentuk mentah input.
    final String collapsed = _collapseSpaces(query);
    if (collapsed.isEmpty) {
      return true;
    }
    final String needle = collapsed.toLowerCase();
    if (word.toLowerCase().contains(needle) ||
        exampleTranslation.toLowerCase().contains(needle)) {
      return true;
    }
    final String arabicNeedle = normalizeArabic(collapsed);
    if (arabicNeedle.isEmpty) {
      return false;
    }
    final String rootNeedle = normalizeRoot(collapsed);
    return normalizeArabic(arabic).contains(arabicNeedle) ||
        normalizeArabic(exampleArabic).contains(arabicNeedle) ||
        (hasRoot &&
            (normalizeArabic(root).contains(arabicNeedle) ||
                (rootNeedle.isNotEmpty &&
                    normalizeRoot(root).contains(rootNeedle))));
  }
}

class TajwidItem {
  final String id;
  final String law;
  final String summary;
  final String note;
  final String verseId;

  const TajwidItem({
    required this.id,
    required this.law,
    required this.summary,
    required this.note,
    required this.verseId,
  });
}
