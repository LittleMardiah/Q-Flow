import 'package:sqflite/sqflite.dart';

/// Status hafalan lokal per ayat. Disimpan hanya di perangkat, tanpa jaringan.
enum QuranMemoryStatus {
  /// Belum pernah dievaluasi atau penanda sudah dihapus.
  none,

  /// Terakhir dievaluasi dan perlu diulang.
  needsReview,

  /// Terakhir dievaluasi dan sudah dihafal.
  memorized,
}

extension QuranMemoryStatusLabel on QuranMemoryStatus {
  String get label {
    switch (this) {
      case QuranMemoryStatus.memorized:
        return 'Hafal';
      case QuranMemoryStatus.needsReview:
        return 'Perlu diulang';
      case QuranMemoryStatus.none:
        return 'Belum ditandai';
    }
  }

  int get code {
    switch (this) {
      case QuranMemoryStatus.memorized:
        return 2;
      case QuranMemoryStatus.needsReview:
        return 1;
      case QuranMemoryStatus.none:
        return 0;
    }
  }

  static QuranMemoryStatus fromCode(int code) {
    switch (code) {
      case 2:
        return QuranMemoryStatus.memorized;
      case 1:
        return QuranMemoryStatus.needsReview;
      default:
        return QuranMemoryStatus.none;
    }
  }
}

/// Penyimpanan status hafalan ayat di SQLite lokal.
///
/// Tabel dibuat secara aditif saat pertama dipakai (`CREATE TABLE IF NOT
/// EXISTS`), sehingga DB pengguna lama maupun DB uji in-memory tetap dapat
/// memakai fitur ini tanpa migrasi versi skema. Tabel sengaja tidak memakai
/// foreign key ke `quran_ayahs` agar data uji/sampel (yang memakai id seperti
/// `fatihah-1`) tetap dapat menyimpan status.
class QuranMemorizationStore {
  static const String tableName = 'quran_memorization';

  final Database? _db;

  const QuranMemorizationStore(this._db);

  bool get isAvailable => _db != null;

  Future<void> ensureSchema() async {
    final Database? db = _db;
    if (db == null) {
      return;
    }
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableName (
        verse_id TEXT PRIMARY KEY,
        status INTEGER NOT NULL,
        updated_at_unix INTEGER NOT NULL
      )
    ''');
  }

  /// Status untuk kumpulan id ayat. Id tanpa baris tidak dimasukkan ke map.
  Future<Map<String, QuranMemoryStatus>> statusesFor(
    Iterable<String> verseIds,
  ) async {
    final Database? db = _db;
    if (db == null) {
      return <String, QuranMemoryStatus>{};
    }
    final List<String> ids = verseIds.toSet().toList(growable: false);
    if (ids.isEmpty) {
      return <String, QuranMemoryStatus>{};
    }
    await ensureSchema();
    final Map<String, QuranMemoryStatus> result = <String, QuranMemoryStatus>{};
    // Pecah agar batas variabel SQLite (999) tidak terlampaui pada surah
    // panjang atau rentang juz.
    const int chunkSize = 400;
    for (int start = 0; start < ids.length; start += chunkSize) {
      final List<String> chunk = ids.sublist(
        start,
        start + chunkSize > ids.length ? ids.length : start + chunkSize,
      );
      final String placeholders = List<String>.filled(
        chunk.length,
        '?',
      ).join(',');
      final List<Map<String, Object?>> rows = await db.query(
        tableName,
        columns: const <String>['verse_id', 'status'],
        where: 'verse_id IN ($placeholders)',
        whereArgs: chunk,
      );
      for (final Map<String, Object?> row in rows) {
        final String id = row['verse_id'] as String? ?? '';
        final int code = (row['status'] as num?)?.toInt() ?? 0;
        final QuranMemoryStatus status = QuranMemoryStatusLabel.fromCode(code);
        if (id.isNotEmpty && status != QuranMemoryStatus.none) {
          result[id] = status;
        }
      }
    }
    return result;
  }

  /// Menyimpan status terbaru; status [QuranMemoryStatus.none] menghapus baris.
  Future<void> setStatus(String verseId, QuranMemoryStatus status) async {
    final Database? db = _db;
    if (db == null) {
      return;
    }
    await ensureSchema();
    if (status == QuranMemoryStatus.none) {
      await db.delete(
        tableName,
        where: 'verse_id = ?',
        whereArgs: <Object?>[verseId],
      );
      return;
    }
    await db.insert(tableName, <String, Object?>{
      'verse_id': verseId,
      'status': status.code,
      'updated_at_unix': DateTime.now().millisecondsSinceEpoch ~/ 1000,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  /// Jumlah ayat bertanda perlu diulang pada kumpulan id tertentu.
  Future<int> countNeedingReview(Iterable<String> verseIds) async {
    final Map<String, QuranMemoryStatus> marks = await statusesFor(verseIds);
    return marks.values
        .where(
          (QuranMemoryStatus status) => status == QuranMemoryStatus.needsReview,
        )
        .length;
  }
}
