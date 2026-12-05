/// Pencarian lintas bahasa (`id` ↔ `en` ↔ `ar`) yang ringan untuk HP low-range.
///
/// Menyediakan:
/// 1. Normalisasi teks Arab tanpa harakat (termasuk penyatuan alif/ya/ta marbutah)
///    agar pencarian huruf Arab polos menemukan ayat berharakat Uthmani.
/// 2. Pemetaan konsep inti Al-Qur'an (`Surga`/`Heaven`/`Paradise`/`جنة`,
///    `Neraka`/`Hell`/`جهنم`, nabi, buah, ibadah, akhlak) sehingga kueri dari
///    bahasa Indonesia, Inggris, maupun Arab menemukan ayat relevan di seluruh
///    korpus 6.236 ayat.
abstract final class QuranCrossLanguageSearch {
  static final RegExp _arabicDiacritics = RegExp(
    r'[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06ED\u0640]',
  );

  /// Menormalkan teks Arab untuk pencocokan bebas harakat.
  static String normalizeArabic(String input) {
    if (input.isEmpty) return '';
    return input
        .replaceAll(_arabicDiacritics, '')
        .replaceAll(RegExp(r'[أإآٱ]'), 'ا')
        .replaceAll('ى', 'ي')
        .replaceAll('ة', 'ه')
        .replaceAll('ؤ', 'و')
        .replaceAll('ئ', 'ي');
  }

  /// Grup padanan konsep inti lintas bahasa (`id`, `en`, dan Arab ternormalisasi).
  static const List<List<String>> _conceptGroups = <List<String>>[
    <String>[
      'surga',
      'syurga',
      'heaven',
      'paradise',
      'jannah',
      'garden',
      'جنه',
      'جنات',
    ],
    <String>['neraka', 'hell', 'hellfire', 'jahannam', 'fire', 'جهنم', 'نار'],
    <String>[
      'maut',
      'kematian',
      'mati',
      'meninggal',
      'death',
      'dead',
      'die',
      'الموت',
      'موت',
      'يموت',
      'ميت',
    ],
    <String>[
      'istana',
      'kastil',
      'palace',
      'castle',
      'castles',
      'قصر',
      'صرح',
      'قصور',
    ],
    <String>['allah', 'god', 'tuhan', 'الله'],
    <String>[
      'rahmat',
      'pengasih',
      'penyayang',
      'mercy',
      'merciful',
      'gracious',
      'رحمه',
      'الرحمن',
      'الرحيم',
    ],
    <String>['sabar', 'patience', 'patient', 'steadfast', 'صبر'],
    <String>[
      'shalat',
      'salat',
      'sholat',
      'prayer',
      'sembahyang',
      'صلاه',
      'الصلاه',
    ],
    <String>['zakat', 'charity', 'alms', 'sedekah', 'زكاه'],
    <String>['puasa', 'fasting', 'ramadan', 'صيام'],
    <String>['nabi', 'rasul', 'prophet', 'messenger', 'نبي', 'رسول'],
    <String>['musa', 'moses', 'موسي'],
    <String>['isa', 'jesus', 'عيسي'],
    <String>['ibrahim', 'abraham', 'ابراهيم'],
    <String>['nuh', 'noah', 'نوح'],
    <String>['yusuf', 'joseph', 'يوسف'],
    <String>['maryam', 'mary', 'مريم'],
    <String>['malaikat', 'angel', 'angels', 'ملائكه'],
    <String>['setan', 'syaitan', 'satan', 'devil', 'iblis', 'شيطان'],
    <String>['bumi', 'earth', 'ارض'],
    <String>['langit', 'sky', 'skies', 'heavens', 'سماء'],
    <String>['air', 'water', 'hujan', 'rain', 'ماء'],
    <String>[
      'buah',
      'fruit',
      'fruits',
      'kurma',
      'dates',
      'zaitun',
      'olive',
      'anggur',
      'grapes',
      'فاكهه',
      'نخل',
      'زيتون',
    ],
    <String>['ilmu', 'knowledge', 'hikmah', 'wisdom', 'علم', 'حكمه'],
    <String>['iman', 'beriman', 'faith', 'believe', 'believers', 'ايمان'],
    <String>['takwa', 'bertakwa', 'taqwa', 'piety', 'righteous', 'تقوي'],
    <String>['ampun', 'ampunan', 'forgive', 'forgiveness', 'مغفره'],
    <String>['hidayah', 'petunjuk', 'guidance', 'guide', 'هدي'],
    <String>['hati', 'heart', 'hearts', 'qalb', 'قلب', 'قلوب'],
    <String>['kiamat', 'akhirat', 'hereafter', 'resurrection', 'قيامه', 'اخره'],
  ];

  /// Apakah teks mengandung huruf Arab (bukan sekadar harakat).
  static bool containsArabic(String input) =>
      RegExp(r'[\u0621-\u064A]').hasMatch(input);

  /// Needle Arab ternormalisasi untuk penebalan kata di dalam ayat.
  ///
  /// Kueri Latin seperti `Death` tetap menghasilkan jangkar Arab dari grup
  /// konsepnya (`الموت`, `موت`, ...) sehingga kata Arab yang berpadanan ikut
  /// ditebalkan walau pengguna mengetik dalam bahasa lain.
  static List<String> arabicNeedles(String rawQuery) {
    final String trimmed = rawQuery.trim();
    if (trimmed.isEmpty) {
      return const <String>[];
    }
    final Set<String> needles = <String>{};
    final String normalizedQuery = normalizeArabic(trimmed);
    if (containsArabic(normalizedQuery) && normalizedQuery.length >= 2) {
      needles.add(normalizedQuery);
    }
    for (final String term in expandTerms(trimmed)) {
      if (!containsArabic(term)) {
        continue;
      }
      final String normalized = normalizeArabic(term);
      if (normalized.length >= 2) {
        needles.add(normalized);
      }
    }
    return needles.toList(growable: false);
  }

  /// Istilah Latin/Indonesia/Inggris yang layak ditebalkan pada terjemahan.
  static List<String> translationNeedles(String rawQuery) {
    final String trimmed = rawQuery.trim();
    if (trimmed.isEmpty) {
      return const <String>[];
    }
    final Set<String> needles = <String>{trimmed.toLowerCase()};
    for (final String term in expandTerms(trimmed)) {
      if (!containsArabic(term) && term.length >= 2) {
        needles.add(term.toLowerCase());
      }
    }
    return needles.toList(growable: false);
  }

  /// Mengembalikan daftar istilah pencarian yang diperluas (termasuk kueri
  /// asli) untuk pencocokan lintas bahasa.
  static List<String> expandTerms(String rawQuery) {
    final String trimmed = rawQuery.trim();
    if (trimmed.isEmpty) {
      return const <String>[];
    }
    final String lower = trimmed.toLowerCase();
    final String normAr = normalizeArabic(trimmed);
    final Set<String> terms = <String>{lower};
    if (normAr.isNotEmpty && normAr != lower) {
      terms.add(normAr);
    }
    for (final List<String> group in _conceptGroups) {
      if (group.contains(lower) ||
          (normAr.isNotEmpty && group.contains(normAr))) {
        terms.addAll(group);
        break;
      }
    }
    return terms.toList(growable: false);
  }

  /// Mengecek apakah sebuah ayat cocok dengan [terms] (terjemahan ID, EN
  /// opsional, teks Arab mentah, atau teks Arab bebas harakat).
  static bool matchesVerse({
    required List<String> terms,
    required String rawNeedle,
    required String arabic,
    required String translationId,
    String? translationEn,
  }) {
    if (terms.isEmpty) return false;
    final String lowerId = translationId.toLowerCase();
    final String? lowerEn = translationEn?.toLowerCase();
    final String normAr = normalizeArabic(arabic);
    if (arabic.contains(rawNeedle)) {
      return true;
    }
    for (final String term in terms) {
      if (lowerId.contains(term)) return true;
      if (lowerEn != null && lowerEn.contains(term)) return true;
      if (normAr.contains(term)) return true;
    }
    return false;
  }
}
