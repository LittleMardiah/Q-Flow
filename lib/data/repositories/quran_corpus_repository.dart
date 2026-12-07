import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart' show rootBundle;
import 'package:sqflite/sqflite.dart';

import '../../domain/entities/qflow_content.dart';
import '../corpus/qflow_corpus.dart';
import '../corpus/quran_cross_language_search.dart';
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

  /// `pageSize` bisa datang dari slider/CTA; nilai 0 atau negatif akan
  /// membuat pembagian di sini melempar error, jadi dijaga eksplisit.
  int get pageCount =>
      pageSize <= 0 || total == 0 ? 1 : ((total + pageSize - 1) ~/ pageSize);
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
  static const String englishAssetPath = 'assets/quran/quran_en.json';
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
  final Future<String> Function()? loadEnglishAssetJson;
  final bool loadFullCorpusFromAsset;

  bool _initialized = false;
  bool _full = false;
  String? _error;
  Future<void>? _initialization;
  Future<TajwidStudyData>? _tajwidStudyData;
  static _QuranCorpusData? _memoryCorpus;
  _QuranCorpusData? _customMemoryCorpus;
  static Map<String, String>? _englishTranslations;
  Map<String, String>? _customEnglishTranslations;

  _QuranCorpusData? get _activeMemoryCorpus =>
      _customMemoryCorpus ?? (loadAssetJson == null ? _memoryCorpus : null);

  Map<String, String>? get _activeEnglishTranslations =>
      _customEnglishTranslations ??
      (loadEnglishAssetJson == null ? _englishTranslations : null);

  QuranCorpusRepository({
    this.db,
    this.loadAssetJson,
    this.loadEnglishAssetJson,
    bool? loadFullCorpusFromAsset,
  }) : loadFullCorpusFromAsset = loadFullCorpusFromAsset ?? kIsWeb;

  /// Memuat terjemahan Bahasa Inggris penuh (6.236 ayat) secara lazy agar
  /// start-up di HP low-range tetap ringan.
  Future<Map<String, String>> ensureEnglishTranslations() async {
    final Map<String, String>? cached = _activeEnglishTranslations;
    if (cached != null) {
      return cached;
    }
    try {
      final String raw =
          await (loadEnglishAssetJson?.call() ??
              rootBundle.loadString(englishAssetPath));
      final Object? decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        return const <String, String>{};
      }
      final Object? rawMap = decoded['translations'];
      if (rawMap is! Map) {
        return const <String, String>{};
      }
      final Map<String, String> parsed = <String, String>{};
      rawMap.forEach((Object? key, Object? value) {
        if (key is String && value is String && value.trim().isNotEmpty) {
          parsed[key] = value.trim();
        }
      });
      if (parsed.length == expectedAyahs) {
        if (loadEnglishAssetJson != null) {
          _customEnglishTranslations = parsed;
        } else {
          _englishTranslations = parsed;
        }
        return parsed;
      }
      return parsed;
    } catch (_) {
      return const <String, String>{};
    }
  }

  /// Mengembalikan terjemahan ayat sesuai bahasa aktif (`en` memakai korpus
  /// Inggris lazy bila sudah termuat, selain itu memakai terjemahan bawaan).
  String localizedTranslation(
    QuranVerse verse, {
    required String languageCode,
  }) {
    if (languageCode == 'en') {
      final String? en = _activeEnglishTranslations?[verse.audioKey];
      if (en != null && en.isNotEmpty) {
        return en;
      }
    }
    return verse.translation;
  }

  bool get hasFullCorpus => _full;
  String? get error => _error;

  /// Menyiapkan korpus sekali saja, walaupun dipanggil bersamaan.
  ///
  /// Kegagalan (aset rusak, koneksi tertutup) tidak lagi disimpan permanen:
  /// pemanggilan berikutnya mencoba lagi, sehingga corpus yang sempat jatuh
  /// ke fallback sampel dapat pulih tanpa membuat repository baru.
  Future<void> initialize() {
    if (_initialized && _error == null) {
      return Future<void>.value();
    }
    final Future<void>? inFlight = _initialization;
    if (inFlight != null) {
      return inFlight;
    }
    final Completer<void> completer = Completer<void>();
    // Didaftarkan sebelum pekerjaan dimulai supaya pemanggil bersamaan
    // memakai future yang sama, dan dibersihkan di zona async yang sama agar
    // tidak ada future basi yang tertinggal.
    _initialization = completer.future;
    _startInitialize(completer);
    return completer.future;
  }

  void _startInitialize(Completer<void> completer) {
    _initialize().then<void>(
      (_) {
        if (identical(_initialization, completer.future)) {
          _initialization = null;
        }
        if (!completer.isCompleted) {
          completer.complete();
        }
      },
      onError: (Object error, StackTrace stack) {
        if (identical(_initialization, completer.future)) {
          _initialization = null;
        }
        if (!completer.isCompleted) {
          completer.completeError(error, stack);
        }
      },
    );
  }

  /// Melupakan status inisialisasi dan cache Tajwid.
  ///
  /// Dipakai setelah koneksi database dibuka ulang atau isi korpus diganti,
  /// agar pemanggilan berikutnya memvalidasi ulang tabel `quran_*`.
  void reset() {
    _initialized = false;
    _full = false;
    _error = null;
    _initialization = null;
    _tajwidStudyData = null;
  }

  Future<void> _initialize() async {
    final Database? database = db;
    if (database == null) {
      if (loadFullCorpusFromAsset) {
        final bool wasFull = _full;
        await _ensureMemoryCorpus();
        if (_activeMemoryCorpus != null) {
          _error = null;
          _markFull(wasFull: wasFull);
          return;
        }
      }
      _initialized = true;
      return;
    }
    final bool wasFull = _full;
    try {
      await _ensureSchema(database);
      if (await _isComplete(database)) {
        _markFull(wasFull: wasFull);
        return;
      }
      final String json =
          await (loadAssetJson ?? () => rootBundle.loadString(assetPath))();
      final _QuranCorpusData corpus = _parseAndValidate(json);
      await _seed(database, corpus);
      _error = null;
      _markFull(wasFull: wasFull);
    } catch (e) {
      _error = e is QuranCorpusException ? e.message : e.toString();
      _full = false;
      _initialized = true;
    }
  }

  void _markFull({required bool wasFull}) {
    _full = true;
    _initialized = true;
    if (!wasFull) {
      // Data Tajwid yang terlanjur dibangun dari korpus sampel (saat init
      // gagal) tidak boleh dipakai sebagai cache korpus penuh.
      _tajwidStudyData = null;
    }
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
    if (database == null) {
      if (_full && _activeMemoryCorpus != null) {
        return List<int>.generate(expectedJuz, (int i) => i + 1);
      }
      return QFlowCorpus.juzOptions;
    }
    if (!_full) {
      return QFlowCorpus.juzOptions;
    }
    final List<Map<String, Object?>> rows = await database.rawQuery(
      'SELECT DISTINCT juz FROM quran_ayahs ORDER BY juz',
    );
    final List<int> values = rows
        .map((row) => (row['juz'] as num?)?.toInt() ?? 0)
        .where((juz) => juz >= 1 && juz <= expectedJuz)
        .toList();
    // Tabel kosong/rusak tidak boleh membuat layar tanpa pilihan juz.
    return values.isEmpty ? QFlowCorpus.juzOptions : values;
  }

  /// Ayat pertama pada [juz] (surah/ayah terkecil). Dipakai lompat cepat
  /// Juz di Mushaf; `null` bila juz di luar 1..30 atau tidak ada data.
  Future<QuranVerse?> firstVerseOfJuz(int juz) async {
    if (juz < 1 || juz > expectedJuz) {
      return null;
    }
    final Database? database = db;
    if (!_full || database == null) {
      final _QuranCorpusData? mem = _full ? _activeMemoryCorpus : null;
      if (mem != null) {
        _AyahSeed? bestAyah;
        _SurahSeed? bestSurah;
        for (final _SurahSeed surah in mem.surahs) {
          for (final _AyahSeed ayah in surah.ayahs) {
            if (ayah.juz != juz) {
              continue;
            }
            if (bestSurah == null ||
                surah.number < bestSurah.number ||
                (surah.number == bestSurah.number &&
                    ayah.number < (bestAyah?.number ?? 1 << 30))) {
              bestSurah = surah;
              bestAyah = ayah;
            }
          }
        }
        if (bestSurah != null && bestAyah != null) {
          return _memoryVerse(bestSurah, bestAyah);
        }
      }
      return QFlowCorpus.firstVerseOfJuz(juz);
    }
    final List<Map<String, Object?>> rows = await database.rawQuery(
      '''
      SELECT a.*, s.name AS surah_name
      FROM quran_ayahs a
      JOIN quran_surahs s ON s.number = a.surah_number
      WHERE a.juz = ?
      ORDER BY a.surah_number, a.ayah
      LIMIT 1
      ''',
      <Object?>[juz],
    );
    if (rows.isEmpty) {
      return QFlowCorpus.firstVerseOfJuz(juz);
    }
    return _verseFromRow(rows.first);
  }

  Future<List<String>> surahsForJuz(int juz) async {
    if (juz < 1 || juz > expectedJuz) {
      return const <String>[];
    }
    final Database? database = db;
    if (database == null) {
      final _QuranCorpusData? mem = _full ? _activeMemoryCorpus : null;
      if (mem != null) {
        return <String>[
          for (final _SurahSeed surah in mem.surahs)
            if (surah.ayahs.any((_AyahSeed a) => a.juz == juz)) surah.name,
        ];
      }
      return QFlowCorpus.surahsForJuz(juz);
    }
    if (!_full) {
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

  Future<void> _ensureMemoryCorpus() async {
    if (_activeMemoryCorpus != null) {
      return;
    }
    try {
      final String raw =
          await (loadAssetJson?.call() ?? rootBundle.loadString(assetPath));
      final _QuranCorpusData parsed = _parseAndValidate(raw);
      if (loadAssetJson != null) {
        _customMemoryCorpus = parsed;
      } else {
        _memoryCorpus = parsed;
      }
    } catch (e) {
      _error = e is QuranCorpusException ? e.message : e.toString();
      // Tetap gunakan QFlowCorpus sampel bila aset tidak tersedia di env uji.
    }
  }

  static QuranVerse _memoryVerse(_SurahSeed surah, _AyahSeed a) {
    final String id = '${surah.number}:${a.number}';
    return QuranVerse(
      id: id,
      juz: a.juz,
      surah: surah.name,
      surahNumber: surah.number,
      ayah: a.number,
      arabic: a.arabic,
      translation: a.translation,
      tajwidMarkup: TajwidCatalog.markupFor(id, a.arabic),
    );
  }

  static QuranVerse? _memoryVerseById(_QuranCorpusData mem, String id) {
    final List<String> parts = id.split(':');
    if (parts.length != 2) {
      return null;
    }
    final int? surahNumber = int.tryParse(parts[0]);
    final int? ayahNumber = int.tryParse(parts[1]);
    if (surahNumber == null ||
        ayahNumber == null ||
        surahNumber < 1 ||
        surahNumber > mem.surahs.length) {
      return null;
    }
    final _SurahSeed surah = mem.surahs[surahNumber - 1];
    if (ayahNumber < 1 || ayahNumber > surah.ayahs.length) {
      return null;
    }
    return _memoryVerse(surah, surah.ayahs[ayahNumber - 1]);
  }

  /// Daftar seluruh surah beserta jumlah ayatnya (1..114).
  ///
  /// Dipakai pemilih Surah pada halaman `Baca Quran` Model 6 yang harus
  /// mendukung seluruh surah, bukan hanya surah yang muncul pada satu juz.
  Future<List<QuranSurahOption>> surahOptions() async {
    final Database? database = db;
    if (!_full || database == null) {
      final _QuranCorpusData? mem = _activeMemoryCorpus;
      if (mem != null && mem.surahs.length == expectedSurahs) {
        return mem.surahs
            .map(
              (_SurahSeed s) => QuranSurahOption(
                number: s.number,
                name: s.name,
                arabicName: s.arabicName,
                ayahCount: s.ayahs.length,
              ),
            )
            .toList(growable: false);
      }
      return QFlowCorpus.surahOptions;
    }
    final List<Map<String, Object?>> rows = await database.rawQuery('''
      SELECT number, name, name_arabic, ayah_count
      FROM quran_surahs
      ORDER BY number
    ''');
    final List<QuranSurahOption> options = <QuranSurahOption>[];
    for (final Map<String, Object?> row in rows) {
      final int number = (row['number'] as num?)?.toInt() ?? 0;
      final String name = row['name'] as String? ?? '';
      if (number < 1 || number > expectedSurahs || name.isEmpty) {
        continue;
      }
      options.add(
        QuranSurahOption(
          number: number,
          name: name,
          arabicName: row['name_arabic'] as String? ?? '',
          ayahCount: (row['ayah_count'] as num?)?.toInt() ?? 0,
        ),
      );
    }
    // Tabel kosong/rusak tidak boleh membuat layar tanpa pilihan surah.
    return options.isEmpty ? QFlowCorpus.surahOptions : options;
  }

  /// Seluruh ayat satu surah berurutan (dipakai mode Lembaran & Fokus Ayat).
  Future<List<QuranVerse>> versesForSurah(int surahNumber) async {
    if (surahNumber < 1 || surahNumber > expectedSurahs) {
      return const <QuranVerse>[];
    }
    final Database? database = db;
    if (!_full || database == null) {
      final _QuranCorpusData? mem = _activeMemoryCorpus;
      if (mem != null && surahNumber <= mem.surahs.length) {
        final _SurahSeed surah = mem.surahs[surahNumber - 1];
        return surah.ayahs
            .map((_AyahSeed a) => _memoryVerse(surah, a))
            .toList(growable: false);
      }
      return QFlowCorpus.versesForSurah(surahNumber);
    }
    final List<Map<String, Object?>> rows = await database.rawQuery(
      '''
      SELECT a.*, s.name AS surah_name
      FROM quran_ayahs a
      JOIN quran_surahs s ON s.number = a.surah_number
      WHERE a.surah_number = ?
      ORDER BY a.ayah
      ''',
      <Object?>[surahNumber],
    );
    return rows.map(_verseFromRow).toList();
  }

  Future<List<QuranVerse>> versesFor({
    required int juz,
    required String surah,
    int? fromAyah,
    int? toAyah,
    int? limit,
    int? offset,
  }) async {
    if (offset != null && offset < 0) {
      offset = 0;
    }
    if (limit != null && limit < 0) {
      limit = null;
    }
    if (fromAyah != null && toAyah != null && fromAyah > toAyah) {
      return const <QuranVerse>[];
    }
    final String trimmedSurah = surah.trim();
    if (juz < 1 || juz > expectedJuz || trimmedSurah.isEmpty) {
      return const <QuranVerse>[];
    }
    final Database? database = db;
    if (database == null) {
      final _QuranCorpusData? mem = _full ? _activeMemoryCorpus : null;
      if (mem != null) {
        final List<QuranVerse> matches = <QuranVerse>[];
        for (final _SurahSeed s in mem.surahs) {
          if (s.name != trimmedSurah) {
            continue;
          }
          for (final _AyahSeed a in s.ayahs) {
            if (a.juz != juz) continue;
            if (fromAyah != null && a.number < fromAyah) continue;
            if (toAyah != null && a.number > toAyah) continue;
            matches.add(_memoryVerse(s, a));
          }
        }
        return _slice(matches, limit: limit, offset: offset);
      }
      final List<QuranVerse> fallback = QFlowCorpus.versesFor(
        juz: juz,
        surah: trimmedSurah,
        fromAyah: fromAyah,
        toAyah: toAyah,
      );
      return _slice(fallback, limit: limit, offset: offset);
    }
    if (!_full) {
      final List<QuranVerse> fallback = QFlowCorpus.versesFor(
        juz: juz,
        surah: trimmedSurah,
        fromAyah: fromAyah,
        toAyah: toAyah,
      );
      return _slice(fallback, limit: limit, offset: offset);
    }
    final List<Object?> args = <Object?>[juz, trimmedSurah];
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
    final String needle = id.trim();
    if (needle.isEmpty) {
      return null;
    }
    final Database? database = db;
    if (database == null) {
      final _QuranCorpusData? mem = _full ? _activeMemoryCorpus : null;
      if (mem != null) {
        return _memoryVerseById(mem, needle);
      }
      // Samakan kontrak dengan jalur SQL: id ber-spasi tepi tetap menemukan
      // ayat yang sama, bukan dianggap tidak ada.
      return QFlowCorpus.verseById(needle);
    }
    if (!_full) {
      return QFlowCorpus.verseById(needle);
    }
    final List<Map<String, Object?>> rows = await database.rawQuery(
      '''
      SELECT a.*, s.name AS surah_name
      FROM quran_ayahs a
      JOIN quran_surahs s ON s.number = a.surah_number
      WHERE a.id = ?
      LIMIT 1
      ''',
      <Object?>[needle],
    );
    return rows.isEmpty ? null : _verseFromRow(rows.first);
  }

  /// Memuat banyak ayat sekaligus (dipakai alur Tajwid). Query dipecah agar
  /// tetap di bawah batas variabel SQLite saat katalog tumbuh.
  Future<List<QuranVerse>> versesByIds(Iterable<String> ids) async {
    final List<String> wanted = <String>[];
    final Set<String> seen = <String>{};
    for (final String raw in ids) {
      final String id = raw.trim();
      if (id.isNotEmpty && seen.add(id)) {
        wanted.add(id);
      }
    }
    if (wanted.isEmpty) {
      return const <QuranVerse>[];
    }
    final Database? database = db;
    if (database == null) {
      final _QuranCorpusData? mem = _full ? _activeMemoryCorpus : null;
      if (mem != null) {
        return wanted
            .map((String id) => _memoryVerseById(mem, id))
            .whereType<QuranVerse>()
            .toList(growable: false);
      }
      return wanted
          .map(QFlowCorpus.verseById)
          .whereType<QuranVerse>()
          .toList(growable: false);
    }
    if (!_full) {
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
  /// Quran tidak lagi membaca ulang 6.219 ayat dan membangun indeksnya.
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
    String languageCode = 'id',
  }) async {
    final String needle = query.trim();
    final int safePage = page < 1 ? 1 : page;
    // pageSize 0/negatif/ekstrem pernah menjadi sumber RangeError dan
    // pembagian nol; nilai dibatasi ke rentang yang aman untuk UI.
    final int safePageSize = pageSize < 1
        ? 1
        : (pageSize > 100 ? 100 : pageSize);
    // Korpus Inggris hanya wajib saat bahasa tampilan `en`; pencarian
    // lintas bahasa dari UI `id`/`ar` memakai jangkar Arab pada kelompok
    // konsep (`Heaven` -> `جنه`) sehingga tidak perlu menunggu I/O 968 KB.
    if (_full && languageCode == 'en' && _activeEnglishTranslations == null) {
      await ensureEnglishTranslations();
    }
    final Map<String, String>? enMap = _activeEnglishTranslations;

    QuranVerse localize(QuranVerse verse) {
      if (languageCode != 'en' || enMap == null) {
        return verse;
      }
      final String? en = enMap[verse.audioKey];
      if (en == null || en.isEmpty) {
        return verse;
      }
      return QuranVerse(
        id: verse.id,
        juz: verse.juz,
        surah: verse.surah,
        surahNumber: verse.surahNumber,
        ayah: verse.ayah,
        arabic: verse.arabic,
        translation: en,
        tajwidMarkup: verse.tajwidMarkup,
      );
    }

    final Database? database = db;
    if (database == null) {
      final _QuranCorpusData? mem = _full ? _activeMemoryCorpus : null;
      if (mem != null) {
        if (needle.isEmpty) {
          return QuranSearchPage(
            verses: const <QuranVerse>[],
            total: 0,
            page: 1,
            pageSize: safePageSize,
          );
        }
        final String lower = needle.toLowerCase();
        final String? reference = _referenceId(needle);
        final List<QuranVerse> matches = <QuranVerse>[];
        for (final _SurahSeed surah in mem.surahs) {
          for (final _AyahSeed a in surah.ayahs) {
            final String id = '${surah.number}:${a.number}';
            final String? enText = enMap?[id];
            if ((reference != null && id == reference) ||
                a.translation.toLowerCase().contains(lower) ||
                (enText != null && enText.toLowerCase().contains(lower)) ||
                a.arabic.contains(needle)) {
              matches.add(localize(_memoryVerse(surah, a)));
            }
          }
        }
        final List<String> expanded = QuranCrossLanguageSearch.expandTerms(
          needle,
        );
        // Kueri konsep yang hasil literalnya sangat sedikit (mis. "Maut"
        // hanya 6 ayat) tetap digabung dengan padanan lintas bahasa agar
        // `Death`, `kematian`, dan kata Arab `الموت` menemukan himpunan yang
        // sama. Kueri besar seperti "Allah"/"Surga" tidak dipindai ulang.
        if (matches.isEmpty || (matches.length < 20 && expanded.length > 1)) {
          final Set<String> seen = matches
              .map((QuranVerse verse) => verse.id)
              .toSet();
          for (final _SurahSeed surah in mem.surahs) {
            for (final _AyahSeed a in surah.ayahs) {
              final String id = '${surah.number}:${a.number}';
              if (!seen.add(id)) {
                continue;
              }
              if (QuranCrossLanguageSearch.matchesVerse(
                terms: expanded,
                rawNeedle: needle,
                arabic: a.arabic,
                translationId: a.translation,
                translationEn: enMap?[id],
              )) {
                matches.add(localize(_memoryVerse(surah, a)));
              }
            }
          }
        }
        final int total = matches.length;
        final int pageCount = total == 0
            ? 1
            : ((total + safePageSize - 1) ~/ safePageSize);
        final int safe = safePage.clamp(1, pageCount);
        return QuranSearchPage(
          verses: _slice(
            matches,
            limit: safePageSize,
            offset: (safe - 1) * safePageSize,
          ),
          total: total,
          page: safe,
          pageSize: safePageSize,
        );
      }
      final List<QuranVerse> all = QFlowCorpus.search(needle);
      final int total = all.length;
      final int pageCount = total == 0
          ? 1
          : ((total + safePageSize - 1) ~/ safePageSize);
      final int safe = safePage.clamp(1, pageCount);
      return QuranSearchPage(
        verses: _slice(
          all,
          limit: safePageSize,
          offset: (safe - 1) * safePageSize,
        ),
        total: total,
        page: safe,
        pageSize: safePageSize,
      );
    }
    if (!_full) {
      final List<QuranVerse> all = QFlowCorpus.search(needle);
      final int total = all.length;
      final int pageCount = total == 0
          ? 1
          : ((total + safePageSize - 1) ~/ safePageSize);
      final int safe = safePage.clamp(1, pageCount);
      return QuranSearchPage(
        verses: _slice(
          all,
          limit: safePageSize,
          offset: (safe - 1) * safePageSize,
        ),
        total: total,
        page: safe,
        pageSize: safePageSize,
      );
    }
    if (needle.isEmpty) {
      return QuranSearchPage(
        verses: const <QuranVerse>[],
        total: 0,
        page: 1,
        pageSize: safePageSize,
      );
    }
    final String like = '%${_escapeLike(needle)}%';
    // Kueri "surah:ayah" (termasuk spasi di sekitar titik dua) harus membuka
    // ayat yang sama pada korpus penuh seperti pencarian korpus sampel;
    // sebelumnya nomor rujukan hanya cocok lewat LIKE teks terjemahan/arab.
    final String? reference = _referenceId(needle);
    final String where = reference == null
        ? "(a.translation LIKE ? ESCAPE '\\' OR a.arabic LIKE ? ESCAPE '\\')"
        : "(a.id = ? OR a.translation LIKE ? ESCAPE '\\' "
              "OR a.arabic LIKE ? ESCAPE '\\')";
    final List<Object?> args = <Object?>[?reference, like, like];
    final List<Map<String, Object?>> countRows = await database.rawQuery(
      'SELECT COUNT(*) AS c FROM quran_ayahs a WHERE $where',
      args,
    );
    final int total = (countRows.first['c'] as num?)?.toInt() ?? 0;
    final List<String> expanded = QuranCrossLanguageSearch.expandTerms(needle);
    // Hasil literal yang sangat sedikit (mis. "Maut" = 6 ayat) digabung
    // dengan padanan lintas bahasa supaya konsep yang sama tidak terbelah
    // menjadi himpunan hasil yang berbeda antar bahasa.
    final bool mergeConcept = total < 20 && expanded.length > 1;
    if (total > 0 && !mergeConcept) {
      final int pageCount = (total + safePageSize - 1) ~/ safePageSize;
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
        <Object?>[...args, safePageSize, (safe - 1) * safePageSize],
      );
      return QuranSearchPage(
        verses: rows.map(_verseFromRow).map(localize).toList(),
        total: total,
        page: safe,
        pageSize: safePageSize,
      );
    }

    // Gabungkan hasil langsung (bila ada) dengan pemindaian lintas bahasa
    // (EN/ID/Arab bebas harakat) untuk "Heaven", "Hell", "Death", "جنه".
    final List<QuranVerse> crossMatches = <QuranVerse>[];
    final Set<String> seen = <String>{};
    if (total > 0) {
      final List<Map<String, Object?>> directRows = await database.rawQuery('''
        SELECT a.*, s.name AS surah_name
        FROM quran_ayahs a
        JOIN quran_surahs s ON s.number = a.surah_number
        WHERE $where
        ORDER BY a.surah_number, a.ayah
        ''', args);
      for (final Map<String, Object?> row in directRows) {
        final QuranVerse verse = _verseFromRow(row);
        if (seen.add(verse.id)) {
          crossMatches.add(localize(verse));
        }
      }
    }
    final List<Map<String, Object?>> allRows = await database.rawQuery('''
      SELECT a.*, s.name AS surah_name
      FROM quran_ayahs a
      JOIN quran_surahs s ON s.number = a.surah_number
      ORDER BY a.surah_number, a.ayah
    ''');
    for (final Map<String, Object?> row in allRows) {
      final String id = row['id'] as String;
      if (!seen.add(id)) {
        continue;
      }
      final String arabic = row['arabic'] as String;
      final String translationId = row['translation'] as String;
      if (QuranCrossLanguageSearch.matchesVerse(
        terms: expanded,
        rawNeedle: needle,
        arabic: arabic,
        translationId: translationId,
        translationEn: enMap?[id],
      )) {
        crossMatches.add(localize(_verseFromRow(row)));
      }
    }
    final int crossTotal = crossMatches.length;
    final int crossPageCount = crossTotal == 0
        ? 1
        : ((crossTotal + safePageSize - 1) ~/ safePageSize);
    final int crossSafe = safePage.clamp(1, crossPageCount);
    return QuranSearchPage(
      verses: _slice(
        crossMatches,
        limit: safePageSize,
        offset: (crossSafe - 1) * safePageSize,
      ),
      total: crossTotal,
      page: crossSafe,
      pageSize: safePageSize,
    );
  }

  /// Normalisasi "1:1"/" 1 : 1 " menjadi id ayat kanonik, atau null bila
  /// bukan rujukan surah:ayat yang valid. Rentang surah/ayat dibatasi agar
  /// kueri ekstrem tidak menjadi SQL tak terduga.
  static String? _referenceId(String needle) {
    final RegExpMatch? match = RegExp(r'^(\d{1,3})\s*:\s*(\d{1,3})$')
        .firstMatch(needle);
    if (match == null) {
      return null;
    }
    final int surah = int.parse(match.group(1)!);
    final int ayah = int.parse(match.group(2)!);
    if (surah < 1 ||
        surah > expectedSurahs ||
        ayah < 1 ||
        ayah > expectedAyahCounts[surah - 1]) {
      return null;
    }
    return '$surah:$ayah';
  }

  Future<int> totalVerses() async {
    final Database? database = db;
    if (database == null) {
      final _QuranCorpusData? mem = _full ? _activeMemoryCorpus : null;
      if (mem != null) {
        return mem.totalAyahs;
      }
      return QFlowCorpus.verses.length;
    }
    if (!_full) {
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
    final int start = offset == null || offset < 0 ? 0 : offset;
    if (start >= values.length) {
      return <QuranVerse>[];
    }
    if (limit == null) {
      return values.sublist(start);
    }
    if (limit <= 0) {
      return <QuranVerse>[];
    }
    return values.sublist(start, (start + limit).clamp(0, values.length));
  }

  static String _limitClause({int? limit, int? offset}) {
    // SQLite memperlakukan LIMIT negatif sebagai "tanpa batas"; samakan di
    // sini agar hasil fallback dan hasil SQL tidak berbeda diam-diam.
    final int? safeLimit = (limit == null || limit < 0) ? null : limit;
    final int safeOffset = (offset == null || offset < 0) ? 0 : offset;
    if (safeLimit == null && safeOffset == 0) {
      return '';
    }
    return 'LIMIT ${safeLimit ?? -1} OFFSET $safeOffset';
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
