import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:sqflite/sqflite.dart';

import '../../domain/entities/qflow_content.dart';
import '../corpus/qflow_corpus.dart';
import '../corpus/tajwid_catalog.dart';
import '../corpus/tajwid_study_data.dart';

class QuranCorpusException implements Exception {
  final String message;

  const QuranCorpusException(this.message);

  @override
  String toString() => 'QuranCorpusException: $message';
}

class QuranSearchPage {
  final List<QuranVerse> verses;
  final int total;
  final int page;
  final int pageSize;

  const QuranSearchPage({
    required this.verses,
    required this.total,
    required this.page,
    required this.pageSize,
  });

  int get pageCount => total == 0 ? 1 : ((total + pageSize - 1) ~/ pageSize);
  bool get hasPrevious => page > 1;
  bool get hasNext => page < pageCount;
}

/// Akses korpus Quran lengkap dari tabel aditif di database aplikasi.
///
/// Sumber data berupa aset JSON 114 surah / 6236 ayat. Seeding hanya berjalan
/// sekali per versi aset; metadata + jumlah baris diverifikasi sebelum query
/// agar aplikasi tidak menggandakan data saat dibuka ulang atau setelah
/// restore. Jika aset/database tidak tersedia, layar tetap memakai korpus
/// sampel lokal sebagai fallback yang eksplisit.
class QuranCorpusRepository {
  static const String assetPath = 'assets/quran/quran_id.json';
  static const String formatName = 'qflow-quran';
  static const int formatVersion = 1;
  static const int expectedSurahs = 114;
  static const int expectedAyahs = 6236;
  static const int expectedJuz = 30;

  static const List<int> expectedAyahCounts = <int>[
    7,
    286,
    200,
    176,
    120,
    165,
    206,
    75,
    129,
    109,
    123,
    111,
    43,
    52,
    99,
    128,
    111,
    110,
    98,
    135,
    112,
    78,
    118,
    64,
    77,
    227,
    93,
    88,
    69,
    60,
    34,
    30,
    73,
    54,
    45,
    83,
    182,
    88,
    75,
    85,
    54,
    53,
    89,
    59,
    37,
    35,
    38,
    29,
    18,
    45,
    60,
    49,
    62,
    55,
    78,
    96,
    29,
    22,
    24,
    13,
    14,
    11,
    11,
    18,
    12,
    12,
    30,
    52,
    52,
    44,
    28,
    28,
    20,
    56,
    40,
    31,
    50,
    40,
    46,
    42,
    29,
    19,
    36,
    25,
    22,
    17,
    19,
    26,
    30,
    20,
    15,
    21,
    11,
    8,
    8,
    19,
    5,
    8,
    8,
    11,
    11,
    8,
    3,
    9,
    5,
    4,
    7,
    3,
    6,
    3,
    5,
    4,
    5,
    6,
  ];

  static const List<int> expectedJuzCounts = <int>[
    148,
    111,
    126,
    131,
    124,
    110,
    149,
    142,
    159,
    127,
    151,
    170,
    154,
    227,
    185,
    269,
    190,
    202,
    339,
    171,
    178,
    169,
    357,
    175,
    246,
    195,
    399,
    137,
    431,
    564,
  ];

  final Database? db;
  final Future<String> Function()? loadAssetJson;

  bool _initialized = false;
  bool _full = false;
  String? _error;
  Future<void>? _initialization;
  Future<TajwidStudyData>? _tajwidStudyData;

  QuranCorpusRepository({this.db, this.loadAssetJson});

  bool get hasFullCorpus => _full;
  String? get error => _error;

  Future<void> initialize() {
    if (_initialized) {
      return Future<void>.value();
    }
    return _initialization ??= _initialize();
  }

  Future<void> _initialize() async {
    final Database? database = db;
    if (database == null) {
      _initialized = true;
      return;
    }
    try {
      await _ensureSchema(database);
      if (await _isComplete(database)) {
        _full = true;
        _initialized = true;
        return;
      }
      final String json =
          await (loadAssetJson ?? () => rootBundle.loadString(assetPath))();
      final _QuranCorpusData corpus = _parseAndValidate(json);
      await _seed(database, corpus);
      _full = true;
      _error = null;
    } catch (e) {
      _error = e is QuranCorpusException ? e.message : e.toString();
      _full = false;
    }
    _initialized = true;
  }

  Future<void> _ensureSchema(Database database) async {
    await database.execute('''
      CREATE TABLE IF NOT EXISTS quran_surahs (
        number INTEGER PRIMARY KEY,
        name TEXT NOT NULL,
        name_arabic TEXT NOT NULL,
        ayah_count INTEGER NOT NULL,
        revelation_type TEXT
      )
    ''');
    await database.execute('''
      CREATE TABLE IF NOT EXISTS quran_ayahs (
        id TEXT PRIMARY KEY,
        surah_number INTEGER NOT NULL,
        ayah INTEGER NOT NULL,
        juz INTEGER NOT NULL,
        arabic TEXT NOT NULL,
        translation TEXT NOT NULL,
        tajwid_markup TEXT NOT NULL DEFAULT '',
        UNIQUE (surah_number, ayah)
      )
    ''');
    await database.execute(
      'CREATE INDEX IF NOT EXISTS idx_quran_ayahs_juz '
      'ON quran_ayahs(juz, surah_number, ayah)',
    );
    await database.execute(
      'CREATE INDEX IF NOT EXISTS idx_quran_ayahs_surah '
      'ON quran_ayahs(surah_number, ayah)',
    );
    await database.execute('''
      CREATE TABLE IF NOT EXISTS quran_corpus_meta (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');
  }

  Future<bool> _isComplete(Database database) async {
    final List<Map<String, Object?>> meta = await database.query(
      'quran_corpus_meta',
      where: 'key IN (?, ?, ?)',
      whereArgs: const <Object?>['format', 'version', 'total_ayahs'],
    );
    final Map<String, String> values = <String, String>{
      for (final Map<String, Object?> row in meta)
        row['key'] as String: row['value'] as String,
    };
    if (values['format'] != formatName ||
        values['version'] != '$formatVersion' ||
        values['total_ayahs'] != '$expectedAyahs') {
      return false;
    }
    final List<Map<String, Object?>> ayahCount = await database.rawQuery(
      'SELECT COUNT(*) AS c FROM quran_ayahs',
    );
    final List<Map<String, Object?>> surahCount = await database.rawQuery(
      'SELECT COUNT(*) AS c FROM quran_surahs',
    );
    return (ayahCount.first['c'] as num?)?.toInt() == expectedAyahs &&
        (surahCount.first['c'] as num?)?.toInt() == expectedSurahs;
  }

  Future<void> _seed(Database database, _QuranCorpusData corpus) async {
    await database.transaction((Transaction txn) async {
      await txn.delete('quran_ayahs');
      await txn.delete('quran_surahs');
      await txn.delete('quran_corpus_meta');

      final Batch surahBatch = txn.batch();
      for (final _SurahSeed surah in corpus.surahs) {
        surahBatch.insert('quran_surahs', <String, Object?>{
          'number': surah.number,
          'name': surah.name,
          'name_arabic': surah.arabicName,
          'ayah_count': surah.ayahs.length,
          'revelation_type': surah.revelationType,
        });
      }
      await surahBatch.commit(noResult: true);

      // Batch dibatasi agar tekanan memori tetap rendah pada perangkat T3.
      const int chunkSize = 500;
      Batch batch = txn.batch();
      int pending = 0;
      for (final _SurahSeed surah in corpus.surahs) {
        for (final _AyahSeed ayah in surah.ayahs) {
          batch.insert('quran_ayahs', <String, Object?>{
            'id': '${surah.number}:${ayah.number}',
            'surah_number': surah.number,
            'ayah': ayah.number,
            'juz': ayah.juz,
            'arabic': ayah.arabic,
            'translation': ayah.translation,
            'tajwid_markup': '',
          });
          pending++;
          if (pending >= chunkSize) {
            await batch.commit(noResult: true);
            batch = txn.batch();
            pending = 0;
          }
        }
      }
      if (pending > 0) {
        await batch.commit(noResult: true);
      }

      final Batch metaBatch = txn.batch();
      final Map<String, String> metadata = <String, String>{
        'format': formatName,
        'version': '$formatVersion',
        'total_surahs': '${corpus.surahs.length}',
        'total_ayahs': '${corpus.totalAyahs}',
        'source': corpus.source,
        'seeded_at': DateTime.now().toIso8601String(),
      };
      for (final MapEntry<String, String> entry in metadata.entries) {
        metaBatch.insert('quran_corpus_meta', <String, Object?>{
          'key': entry.key,
          'value': entry.value,
        });
      }
      await metaBatch.commit(noResult: true);
    });
  }

  _QuranCorpusData _parseAndValidate(String json) {
    final Object? decoded;
    try {
      decoded = jsonDecode(json);
    } on FormatException {
      throw const QuranCorpusException('Aset korpus bukan JSON yang valid.');
    }
    if (decoded is! Map<String, dynamic>) {
      throw const QuranCorpusException('Akar aset korpus harus berupa objek.');
    }
    if (decoded['format'] != formatName) {
      throw const QuranCorpusException('Format aset korpus tidak dikenali.');
    }
    if (decoded['version'] != formatVersion) {
      throw const QuranCorpusException('Versi aset korpus tidak didukung.');
    }
    final Object? rawSurahs = decoded['surahs'];
    if (rawSurahs is! List || rawSurahs.length != expectedSurahs) {
      throw const QuranCorpusException('Korpus harus berisi tepat 114 surah.');
    }
    if (decoded['totalSurahs'] != expectedSurahs) {
      throw const QuranCorpusException('totalSurahs tidak sesuai (114).');
    }
    if (decoded['totalAyahs'] != expectedAyahs) {
      throw const QuranCorpusException('totalAyahs tidak sesuai (6236).');
    }

    final List<_SurahSeed> surahs = <_SurahSeed>[];
    final Map<int, int> juzCounts = <int, int>{};
    int totalAyahs = 0;
    for (int index = 0; index < rawSurahs.length; index++) {
      final Object? rawSurah = rawSurahs[index];
      if (rawSurah is! Map<String, dynamic>) {
        throw QuranCorpusException('Surah ke-${index + 1} bukan objek.');
      }
      final int number = _requiredInt(rawSurah, 'number');
      if (number != index + 1) {
        throw QuranCorpusException(
          'Nomor surah tidak berurutan pada posisi ${index + 1}.',
        );
      }
      final String name = _requiredString(rawSurah, 'name');
      final String arabicName = _requiredString(rawSurah, 'arabicName');
      final Object? rawAyahs = rawSurah['ayahs'];
      if (rawAyahs is! List || rawAyahs.length != expectedAyahCounts[index]) {
        throw QuranCorpusException(
          'Jumlah ayat $name tidak sesuai dengan korpus 6236 ayat.',
        );
      }
      final List<_AyahSeed> ayahs = <_AyahSeed>[];
      for (int ayahIndex = 0; ayahIndex < rawAyahs.length; ayahIndex++) {
        final Object? rawAyah = rawAyahs[ayahIndex];
        if (rawAyah is! Map<String, dynamic>) {
          throw QuranCorpusException(
            'Ayat $name ${ayahIndex + 1} bukan objek.',
          );
        }
        final int ayahNumber = _requiredInt(rawAyah, 'number');
        if (ayahNumber != ayahIndex + 1) {
          throw QuranCorpusException(
            'Nomor ayat $name tidak berurutan pada ayat ${ayahIndex + 1}.',
          );
        }
        final int juz = _requiredInt(rawAyah, 'juz');
        if (juz < 1 || juz > expectedJuz) {
          throw QuranCorpusException('Juz $name:$ayahNumber di luar 1..30.');
        }
        ayahs.add(
          _AyahSeed(
            number: ayahNumber,
            juz: juz,
            arabic: _requiredString(rawAyah, 'arabic'),
            translation: _requiredString(rawAyah, 'translation'),
          ),
        );
        juzCounts[juz] = (juzCounts[juz] ?? 0) + 1;
      }
      totalAyahs += ayahs.length;
      surahs.add(
        _SurahSeed(
          number: number,
          name: name,
          arabicName: arabicName,
          revelationType: rawSurah['revelationType'] as String?,
          ayahs: ayahs,
        ),
      );
    }
    if (totalAyahs != expectedAyahs) {
      throw QuranCorpusException(
        'Jumlah ayat aktual $totalAyahs, seharusnya $expectedAyahs.',
      );
    }
    for (int juz = 1; juz <= expectedJuz; juz++) {
      if (juzCounts[juz] != expectedJuzCounts[juz - 1]) {
        throw QuranCorpusException(
          'Jumlah ayat Juz $juz tidak sesuai dengan pemetaan 30 juz.',
        );
      }
    }
    return _QuranCorpusData(
      surahs: surahs,
      totalAyahs: totalAyahs,
      source: (decoded['source'] as String?) ?? '',
    );
  }

  static int _requiredInt(Map<String, dynamic> map, String key) {
    final Object? value = map[key];
    if (value is int) {
      return value;
    }
    throw QuranCorpusException('$key harus berupa bilangan bulat.');
  }

  static String _requiredString(Map<String, dynamic> map, String key) {
    final Object? value = map[key];
    if (value is String && value.trim().isNotEmpty) {
      return value;
    }
    throw QuranCorpusException('$key wajib berupa teks tidak kosong.');
  }

  Future<List<int>> juzOptions() async {
    final Database? database = db;
    if (!_full || database == null) {
      return QFlowCorpus.juzOptions;
    }
    final List<Map<String, Object?>> rows = await database.rawQuery(
      'SELECT DISTINCT juz FROM quran_ayahs ORDER BY juz',
    );
    return rows.map((row) => (row['juz'] as num).toInt()).toList();
  }

  Future<List<String>> surahsForJuz(int juz) async {
    final Database? database = db;
    if (!_full || database == null) {
      return QFlowCorpus.surahsForJuz(juz);
    }
    final List<Map<String, Object?>> rows = await database.rawQuery(
      '''
      SELECT s.name
      FROM quran_surahs s
      JOIN quran_ayahs a ON a.surah_number = s.number
      WHERE a.juz = ?
      GROUP BY s.number, s.name
      ORDER BY s.number
      ''',
      <Object?>[juz],
    );
    return rows.map((row) => row['name'] as String).toList();
  }

  Future<List<QuranVerse>> versesFor({
    required int juz,
    required String surah,
    int? fromAyah,
    int? toAyah,
    int? limit,
    int? offset,
  }) async {
    final Database? database = db;
    if (!_full || database == null) {
      final List<QuranVerse> fallback = QFlowCorpus.versesFor(
        juz: juz,
        surah: surah,
        fromAyah: fromAyah,
        toAyah: toAyah,
      );
      return _slice(fallback, limit: limit, offset: offset);
    }
    final List<Object?> args = <Object?>[juz, surah];
    final StringBuffer where = StringBuffer('a.juz = ? AND s.name = ?');
    if (fromAyah != null) {
      where.write(' AND a.ayah >= ?');
      args.add(fromAyah);
    }
    if (toAyah != null) {
      where.write(' AND a.ayah <= ?');
      args.add(toAyah);
    }
    final String limitClause = _limitClause(limit: limit, offset: offset);
    final List<Map<String, Object?>> rows = await database.rawQuery('''
      SELECT a.*, s.name AS surah_name
      FROM quran_ayahs a
      JOIN quran_surahs s ON s.number = a.surah_number
      WHERE $where
      ORDER BY a.surah_number, a.ayah
      $limitClause
      ''', args);
    return rows.map(_verseFromRow).toList();
  }

  Future<QuranVerse?> verseById(String id) async {
    final Database? database = db;
    if (!_full || database == null) {
      return QFlowCorpus.verseById(id);
    }
    final List<Map<String, Object?>> rows = await database.rawQuery(
      '''
      SELECT a.*, s.name AS surah_name
      FROM quran_ayahs a
      JOIN quran_surahs s ON s.number = a.surah_number
      WHERE a.id = ?
      LIMIT 1
      ''',
      <Object?>[id],
    );
    return rows.isEmpty ? null : _verseFromRow(rows.first);
  }

  /// Memuat banyak ayat sekaligus (dipakai alur Tajwid). Query dipecah agar
  /// tetap di bawah batas variabel SQLite saat katalog tumbuh.
  Future<List<QuranVerse>> versesByIds(Iterable<String> ids) async {
    final List<String> wanted = <String>[];
    final Set<String> seen = <String>{};
    for (final String id in ids) {
      if (seen.add(id)) {
        wanted.add(id);
      }
    }
    if (wanted.isEmpty) {
      return const <QuranVerse>[];
    }
    final Database? database = db;
    if (!_full || database == null) {
      return wanted
          .map(QFlowCorpus.verseById)
          .whereType<QuranVerse>()
          .toList(growable: false);
    }
    final Map<String, QuranVerse> byId = <String, QuranVerse>{};
    const int chunkSize = 400;
    for (int start = 0; start < wanted.length; start += chunkSize) {
      final int end = (start + chunkSize).clamp(0, wanted.length);
      final List<String> chunk = wanted.sublist(start, end);
      final String placeholders = List<String>.filled(
        chunk.length,
        '?',
      ).join(',');
      final List<Map<String, Object?>> rows = await database.rawQuery('''
        SELECT a.*, s.name AS surah_name
        FROM quran_ayahs a
        JOIN quran_surahs s ON s.number = a.surah_number
        WHERE a.id IN ($placeholders)
        ''', chunk);
      for (final Map<String, Object?> row in rows) {
        final QuranVerse verse = _verseFromRow(row);
        byId[verse.id] = verse;
      }
    }
    return wanted
        .map((String id) => byId[id])
        .whereType<QuranVerse>()
        .toList(growable: false);
  }

  /// Menyiapkan data Tajwid lengkap sekali per repository.
  ///
  /// Flow Quran, Tajwid, dan General pada satu layar Study memakai repository
  /// yang sama. Dengan begitu, membuka kembali Deck Tajwid atau berpindah dari
  /// Quran tidak lagi membaca ulang 6.198 ayat dan membangun indeksnya.
  Future<TajwidStudyData> loadTajwidStudyData() {
    return _tajwidStudyData ??= _loadTajwidStudyData();
  }

  Future<TajwidStudyData> _loadTajwidStudyData() async {
    await initialize();
    final Iterable<TajwidItem> source = _full
        ? TajwidCatalog.items
        : QFlowCorpus.tajwidItems;
    final List<QuranVerse> verses = await versesByIds(
      source.map((TajwidItem item) => item.verseId),
    );
    return TajwidStudyData.build(source: source, loadedVerses: verses);
  }

  /// Membuang cache data Tajwid, misalnya setelah restore atau perubahan
  /// korpus pada koneksi database yang sama.
  void invalidateTajwidStudyData() {
    _tajwidStudyData = null;
  }

  Future<QuranSearchPage> searchPage(
    String query, {
    int page = 1,
    int pageSize = 6,
  }) async {
    final String needle = query.trim();
    final int safePage = page < 1 ? 1 : page;
    final Database? database = db;
    if (!_full || database == null) {
      final List<QuranVerse> all = QFlowCorpus.search(needle);
      final int total = all.length;
      final int pageCount = total == 0
          ? 1
          : ((total + pageSize - 1) ~/ pageSize);
      final int safe = safePage.clamp(1, pageCount);
      return QuranSearchPage(
        verses: _slice(all, limit: pageSize, offset: (safe - 1) * pageSize),
        total: total,
        page: safe,
        pageSize: pageSize,
      );
    }
    if (needle.isEmpty) {
      return QuranSearchPage(
        verses: const <QuranVerse>[],
        total: 0,
        page: 1,
        pageSize: pageSize,
      );
    }
    final String like = '%${_escapeLike(needle)}%';
    final List<Object?> args = <Object?>[like, like];
    final String where =
        "(a.translation LIKE ? ESCAPE '\\' OR a.arabic LIKE ? ESCAPE '\\')";
    final List<Map<String, Object?>> countRows = await database.rawQuery(
      'SELECT COUNT(*) AS c FROM quran_ayahs a WHERE $where',
      args,
    );
    final int total = (countRows.first['c'] as num?)?.toInt() ?? 0;
    final int pageCount = total == 0 ? 1 : ((total + pageSize - 1) ~/ pageSize);
    final int safe = safePage.clamp(1, pageCount);
    final List<Map<String, Object?>> rows = await database.rawQuery(
      '''
      SELECT a.*, s.name AS surah_name
      FROM quran_ayahs a
      JOIN quran_surahs s ON s.number = a.surah_number
      WHERE $where
      ORDER BY a.surah_number, a.ayah
      LIMIT ? OFFSET ?
      ''',
      <Object?>[...args, pageSize, (safe - 1) * pageSize],
    );
    return QuranSearchPage(
      verses: rows.map(_verseFromRow).toList(),
      total: total,
      page: safe,
      pageSize: pageSize,
    );
  }

  Future<int> totalVerses() async {
    final Database? database = db;
    if (!_full || database == null) {
      return QFlowCorpus.verses.length;
    }
    final List<Map<String, Object?>> rows = await database.rawQuery(
      'SELECT COUNT(*) AS c FROM quran_ayahs',
    );
    return (rows.first['c'] as num?)?.toInt() ?? 0;
  }

  static QuranVerse _verseFromRow(Map<String, Object?> row) {
    final String id = row['id'] as String;
    final String arabic = row['arabic'] as String;
    final String catalogMarkup = TajwidCatalog.markupFor(id, arabic);
    return QuranVerse(
      id: id,
      juz: (row['juz'] as num).toInt(),
      surah: row['surah_name'] as String,
      surahNumber: (row['surah_number'] as num?)?.toInt(),
      ayah: (row['ayah'] as num).toInt(),
      arabic: arabic,
      translation: row['translation'] as String,
      tajwidMarkup: catalogMarkup.isNotEmpty
          ? catalogMarkup
          : (row['tajwid_markup'] as String? ?? ''),
    );
  }

  static List<QuranVerse> _slice(
    List<QuranVerse> values, {
    int? limit,
    int? offset,
  }) {
    final int start = offset ?? 0;
    if (start >= values.length) {
      return <QuranVerse>[];
    }
    if (limit == null) {
      return values.sublist(start);
    }
    return values.sublist(start, (start + limit).clamp(0, values.length));
  }

  static String _limitClause({int? limit, int? offset}) {
    if (limit == null && offset == null) {
      return '';
    }
    final int safeLimit = limit ?? -1;
    final int safeOffset = offset ?? 0;
    return 'LIMIT $safeLimit OFFSET $safeOffset';
  }

  static String _escapeLike(String value) {
    return value
        .replaceAll('\\', '\\\\')
        .replaceAll('%', '\\%')
        .replaceAll('_', '\\_');
  }
}

class _QuranCorpusData {
  final List<_SurahSeed> surahs;
  final int totalAyahs;
  final String source;

  const _QuranCorpusData({
    required this.surahs,
    required this.totalAyahs,
    required this.source,
  });
}

class _SurahSeed {
  final int number;
  final String name;
  final String arabicName;
  final String? revelationType;
  final List<_AyahSeed> ayahs;

  const _SurahSeed({
    required this.number,
    required this.name,
    required this.arabicName,
    required this.revelationType,
    required this.ayahs,
  });
}

class _AyahSeed {
  final int number;
  final int juz;
  final String arabic;
  final String translation;

  const _AyahSeed({
    required this.number,
    required this.juz,
    required this.arabic,
    required this.translation,
  });
}
