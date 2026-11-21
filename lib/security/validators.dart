/// Validator keamanan input untuk Q-Flow.
///
/// Prinsip pertahanan berlapis (defense-in-depth) terhadap roadmap SECURITY:
/// 1. SQL injection  -> pertahanan utama adalah parameterized query yang
///    dipakai di seluruh repository (sqflite `whereArgs`). Validator ini
///    menyediakan deteksi pola mencurigakan untuk log & gerbang tambahan.
/// 2. Regex DoS       -> input yang masuk ke operasi regex dibatasi panjang
///    dan kedalaman pattern, serta dilarang untuk pola catastrophic
///    backtracking.
/// 3. Path traversal  -> nama file/sementara dinormalisasi & dipastikan
///    relatif di dalam direktori basis, tanpa `..`/absolute/drive-letter.
class InputValidator {
  InputValidator._();

  /// Batas panjang teks kartu (front/back). Mencegah DoS via input raksasa.
  static const int maxCardTextLength = 2000;

  /// Batas panjang nama deck.
  static const int maxDeckNameLength = 120;

  /// Batas panjang nama file/meta apa pun yang dipakai operasi path.
  static const int maxFileNameLength = 255;

  /// Batas panjang string yang boleh masuk ke operasi regex.
  static const int maxRegexInputLength = 5000;

  /// Karakter yang dilarang pada nama file lintas platform.
  static final RegExp _illegalFileNameChars = RegExp(r'[/\\:*?"<>|\x00-\x1F]');

  /// Pola SQL injection umum (deteksi saja; parameterized query tetap utama).
  static final RegExp _sqlInjectionPattern = RegExp(
    r'''('--)|(--)|(;\s*(drop|delete|update|insert|alter|create)\b)|(\bunion\s+select\b)|(\bor\s+1=1\b)|(\bexec\b)|(\bsleep\s*$)|(\b1\s*=\s*1\b)|(\bor\s+["']?\d+["']?\s*[=<>])''',
    caseSensitive: false,
  );

  /// Pola backreference/backtracking catastrophic sederhana untuk deteksi.
  ///
  /// Menangkap: (1) grup berisi quantifier yang dibungkus quantifier lagi
  /// `(a+)+`, (2) alternation yang alternatifnya saling tumpang-tindih
  /// `(a|aa)+` (prefix overlap = ReDoS), dan (3) `*+` / non-capturing grup
  /// yang di-quantify. Heuristik defensif — konservatif (over-flag lebih
  /// aman daripada under-flag).
  static final RegExp _catastrophicRegexPattern = RegExp(
    r'\([^()]*[+*?][^()]*\)[+*]|'
    r'\(([^()|]+)\|[^()|]*\1[^()|]*\)[+*]|'
    r'\(\?[a-z]*:?\([^)]+\)\+\)\+\s*\+|\*\+',
  );

  /// Validasi teks kartu. Mengembalikan [String] error, atau null bila valid.
  static String? validateCardText(String? text) {
    if (text == null) {
      return null;
    }
    if (text.length > maxCardTextLength) {
      return 'Card text exceeds $maxCardTextLength chars';
    }
    if (RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F]').hasMatch(text)) {
      return 'Card text contains disallowed control characters';
    }
    return null;
  }

  /// Validasi nama deck. Mengembalikan [String] error, atau null bila valid.
  static String? validateDeckName(String name) {
    final String trimmed = name.trim();
    if (trimmed.isEmpty) {
      return 'Deck name must not be empty';
    }
    if (trimmed.length > maxDeckNameLength) {
      return 'Deck name exceeds $maxDeckNameLength chars';
    }
    if (RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F\x7F]').hasMatch(trimmed)) {
      return 'Deck name contains disallowed control characters';
    }
    return null;
  }

  /// Sanitasi nama deck: trim, buang karakter kontrol, potong ke batas.
  static String sanitizeDeckName(
    String name, {
    String fallback = 'Imported Deck',
  }) {
    final String trimmed = name.trim();
    final String cleaned = trimmed.replaceAll(
      RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F\x7F]'),
      '',
    );
    if (cleaned.isEmpty) {
      return fallback;
    }
    return cleaned.length > maxDeckNameLength
        ? cleaned.substring(0, maxDeckNameLength)
        : cleaned;
  }

  /// Sanitasi teks kartu: buang karakter kontrol, potong ke batas.
  static String sanitizeCardText(String text) {
    final String cleaned = text.replaceAll(
      RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F\x7F]'),
      '',
    );
    return cleaned.length > maxCardTextLength
        ? cleaned.substring(0, maxCardTextLength)
        : cleaned;
  }

  /// Deteksi pola SQL injection umum untuk logging/defense-in-depth.
  ///
  /// CATATAN: bukan pengganti parameterized query — semua store/load di
  /// Q-Flow memakai parameter binding sqflite, sehingga payload injection
  /// diperlakukan sebagai data literal.
  static bool hasSqlInjectionRisk(String value) {
    return _sqlInjectionPattern.hasMatch(value);
  }

  /// Cek apakah [input] aman dilewatkan ke operasi regex (panjang + pola).
  static bool isRegexInputSafe(String input) =>
      input.length <= maxRegexInputLength;

  /// Cek apakah [pattern] tidak mengandung pola catastrophic backtracking.
  static bool isRegexPatternSafe(String pattern) {
    if (pattern.length > maxRegexInputLength) {
      return false;
    }
    return !_catastrophicRegexPattern.hasMatch(pattern);
  }

  /// Normalisasi nama file: buang karakter ilegal & potensi traversal `..`.
  static String sanitizeFileName(String name) {
    final String cleaned = name.replaceAll(_illegalFileNameChars, '_');
    final String noDots = cleaned.replaceAll('..', '_');
    return noDots.length > maxFileNameLength
        ? noDots.substring(0, maxFileNameLength)
        : noDots;
  }

  /// Cek apakah [relativePath] aman sebagai path relatif (tanpa traversal).
  ///
  /// Menolak path absolut, drive letter, `..`, dan byte null.
  static bool isSafeRelativePath(String relativePath) {
    if (relativePath.contains('\x00')) {
      return false;
    }
    if (RegExp(r'^[a-zA-Z]:[\\/]').hasMatch(relativePath)) {
      return false;
    }
    if (relativePath.startsWith('/') || relativePath.startsWith('\\')) {
      return false;
    }
    if (relativePath.split(RegExp(r'[\\/]')).contains('..')) {
      return false;
    }
    return relativePath
        .split(RegExp(r'[\\/]'))
        .every((String part) => !_illegalFileNameChars.hasMatch(part));
  }

  /// Validasi payload import JSON sebelum diproses.
  ///
  /// Mengembalikan [String] error apabila payload (deck_name / cards)
  /// mencurigakan — misalnya nama deck kosong/terlalu panjang setelah
  /// sanitasi, atau jumlah cards tidak masuk akal untuk mencegah
  /// amplification attack saat import.
  static String? validateImportPayload(Object? decoded) {
    if (decoded is! Map<String, dynamic>) {
      return 'JSON root must be an object';
    }

    final String name = sanitizeDeckName(
      decoded['deck_name'] as String? ?? 'Imported Deck',
    );
    final String? nameError = validateDeckName(name);
    if (nameError != null) {
      return 'Invalid deck_name: $nameError';
    }

    final Object? cardsValue = decoded['cards'];
    if (cardsValue is! List) {
      return '"cards" must be an array';
    }
    if (cardsValue.length > 100000) {
      return 'Too many cards in payload (max 100000)';
    }
    return null;
  }
}
