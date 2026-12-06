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

/// Penanda hafalan terakhir yang disimpan, dipakai untuk tombol "Lanjutkan".
class QuranMemoryMark {
  final String verseId;
  final QuranMemoryStatus status;
  final DateTime updatedAt;

  const QuranMemoryMark({
    required this.verseId,
    required this.status,
    required this.updatedAt,
  });
}

/// Posisi ayat terakhir yang benar-benar dibuka pengguna.
///
/// Berbeda dari [QuranMemoryMark] yang hanya tersimpan setelah evaluasi,
/// posisi ini juga mencakup ayat yang sedang dibaca/dilompati sehingga tombol
/// "Lanjutkan" tetap dekat dengan bacaan terakhir saat waktu singkat.
class QuranLastPosition {
  final String verseId;
  final String label;
  final DateTime updatedAt;

  const QuranLastPosition({
    required this.verseId,
    required this.label,
    required this.updatedAt,
  });
}

/// Ringkasan seluruh data hafalan lokal (bukan hanya satu surah).
class QuranMemorySummary {
  final int memorized;
  final int needsReview;
  final int notes;
  final int focused;

  const QuranMemorySummary({
    this.memorized = 0,
    this.needsReview = 0,
    this.notes = 0,
    this.focused = 0,
  });

  int get marked => memorized + needsReview;

  bool get isEmpty => marked == 0 && notes == 0 && focused == 0;
}

/// Penyimpanan status hafalan dan catatan singkat ayat di SQLite lokal.
///
/// Kedua tabel dibuat secara aditif saat pertama dipakai (`CREATE TABLE IF NOT
/// EXISTS`), sehingga DB pengguna lama maupun DB uji in-memory tetap dapat
/// memakai fitur ini tanpa migrasi versi skema. Tabel sengaja tidak memakai
/// foreign key ke `quran_ayahs` agar data uji/sampel (yang memakai id seperti
/// `fatihah-1`) tetap dapat menyimpan status.
class QuranMemorizationStore {
  static const String tableName = 'quran_memorization';
  static const String notesTableName = 'quran_verse_notes';
  static const String focusTableName = 'quran_focus_verses';
  static const String positionsTableName = 'quran_last_positions';
  static const String bookmarksTableName = 'quran_verse_bookmarks';

  /// Label deck/rentang dipakai sebagai konteks tampilan, bukan kunci.
  static const int maxPositionLabelLength = 120;

  /// Batas panjang catatan yang disarankan untuk UI; backup menerima lebih
  /// panjang selama masih wajar (lihat validasi backup).
  static const int maxNoteLength = 200;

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
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $notesTableName (
        verse_id TEXT PRIMARY KEY,
        note TEXT NOT NULL,
        updated_at_unix INTEGER NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $focusTableName (
        verse_id TEXT PRIMARY KEY,
        updated_at_unix INTEGER NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $positionsTableName (
        scope TEXT PRIMARY KEY,
        verse_id TEXT NOT NULL,
        label TEXT NOT NULL,
        updated_at_unix INTEGER NOT NULL
      )
    ''');
    // Penanda ayat ringan: satu baris per ayat, tanpa tabel/database baru.
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $bookmarksTableName (
        verse_id TEXT PRIMARY KEY,
        updated_at_unix INTEGER NOT NULL
      )
    ''');
  }

  /// Menyimpan posisi ayat yang sedang aktif. Satu baris per [scope] agar
  /// masuk kembali ke alur selalu membuka bacaan paling akhir, bukan ayat
  /// pertama yang kebetulan dievaluasi lebih dulu.
  Future<void> saveLastPosition(
    String verseId, {
    String label = '',
    String scope = 'quran',
  }) async {
    final Database? db = _db;
    final String id = verseId.trim();
    if (db == null || id.isEmpty) {
      return;
    }
    await ensureSchema();
    String trimmedLabel = label.trim();
    if (trimmedLabel.length > maxPositionLabelLength) {
      trimmedLabel = trimmedLabel.substring(0, maxPositionLabelLength);
    }
    await db.insert(positionsTableName, <String, Object?>{
      'scope': scope.trim().isEmpty ? 'quran' : scope.trim(),
      'verse_id': id,
      'label': trimmedLabel,
      'updated_at_unix': _nowUnix(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  /// Posisi terakhir pada [scope], atau null bila belum pernah disimpan.
  Future<QuranLastPosition?> lastPosition({String scope = 'quran'}) async {
    final Database? db = _db;
    if (db == null) {
      return null;
    }
    await ensureSchema();
    final List<Map<String, Object?>> rows = await db.query(
      positionsTableName,
      columns: const <String>['verse_id', 'label', 'updated_at_unix'],
      where: 'scope = ?',
      whereArgs: <Object?>[scope.trim().isEmpty ? 'quran' : scope.trim()],
      limit: 1,
    );
    if (rows.isEmpty) {
      return null;
    }
    final Map<String, Object?> row = rows.first;
    final String id = row['verse_id'] as String? ?? '';
    if (id.isEmpty) {
      return null;
    }
    final int unix = (row['updated_at_unix'] as num?)?.toInt() ?? 0;
    return QuranLastPosition(
      verseId: id,
      label: row['label'] as String? ?? '',
      updatedAt: DateTime.fromMillisecondsSinceEpoch(unix * 1000),
    );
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
    for (final List<String> chunk in _chunks(ids)) {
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
  /// Id kosong diabaikan agar ringkasan tidak menghitung baris orphan yang
  /// tidak pernah bisa dipetakan kembali ke korpus.
  Future<void> setStatus(String verseId, QuranMemoryStatus status) async {
    final Database? db = _db;
    if (db == null || verseId.trim().isEmpty) {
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
      'updated_at_unix': _nowUnix(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  /// Seluruh id ayat bertanda perlu diulang lintas korpus.
  Future<List<String>> needsReviewVerseIds() async {
    final Database? db = _db;
    if (db == null) {
      return const <String>[];
    }
    await ensureSchema();
    final List<Map<String, Object?>> rows = await db.query(
      tableName,
      columns: const <String>['verse_id'],
      where: 'status = ?',
      whereArgs: <Object?>[QuranMemoryStatus.needsReview.code],
      orderBy: 'verse_id',
    );
    return rows
        .map((Map<String, Object?> row) => row['verse_id'] as String? ?? '')
        .where((String id) => id.isNotEmpty)
        .toList(growable: false);
  }

  /// Seluruh id ayat berstatus terhafal lintas korpus.
  Future<List<String>> memorizedVerseIds() async {
    final Database? db = _db;
    if (db == null) {
      return const <String>[];
    }
    await ensureSchema();
    final List<Map<String, Object?>> rows = await db.query(
      tableName,
      columns: const <String>['verse_id'],
      where: 'status = ?',
      whereArgs: <Object?>[QuranMemoryStatus.memorized.code],
      orderBy: 'verse_id',
    );
    return rows
        .map((Map<String, Object?> row) => row['verse_id'] as String? ?? '')
        .where((String id) => id.isNotEmpty)
        .toList(growable: false);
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

  /// Catatan singkat per ayat. Ayat tanpa catatan tidak masuk ke map.
  Future<Map<String, String>> notesFor(Iterable<String> verseIds) async {
    final Database? db = _db;
    if (db == null) {
      return <String, String>{};
    }
    final List<String> ids = verseIds.toSet().toList(growable: false);
    if (ids.isEmpty) {
      return <String, String>{};
    }
    await ensureSchema();
    final Map<String, String> result = <String, String>{};
    for (final List<String> chunk in _chunks(ids)) {
      final String placeholders = List<String>.filled(
        chunk.length,
        '?',
      ).join(',');
      final List<Map<String, Object?>> rows = await db.query(
        notesTableName,
        columns: const <String>['verse_id', 'note'],
        where: 'verse_id IN ($placeholders)',
        whereArgs: chunk,
      );
      for (final Map<String, Object?> row in rows) {
        final String id = row['verse_id'] as String? ?? '';
        final String note = (row['note'] as String? ?? '').trim();
        if (id.isNotEmpty && note.isNotEmpty) {
          result[id] = note;
        }
      }
    }
    return result;
  }

  /// Menyimpan catatan; teks kosong menghapus catatan ayat tersebut.
  /// Id kosong diabaikan; catatan tanpa ayat tidak boleh masuk ringkasan.
  Future<void> setNote(String verseId, String note) async {
    final Database? db = _db;
    if (db == null || verseId.trim().isEmpty) {
      return;
    }
    await ensureSchema();
    final String trimmed = note.trim();
    if (trimmed.isEmpty) {
      await db.delete(
        notesTableName,
        where: 'verse_id = ?',
        whereArgs: <Object?>[verseId],
      );
      return;
    }
    await db.insert(notesTableName, <String, Object?>{
      'verse_id': verseId,
      'note': trimmed,
      'updated_at_unix': _nowUnix(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  /// Kumpulan id ayat yang ditandai penting pada perangkat ini.
  Future<Set<String>> focusVerseIds(Iterable<String> verseIds) async {
    final Database? db = _db;
    if (db == null) {
      return <String>{};
    }
    final List<String> ids = verseIds.toSet().toList(growable: false);
    if (ids.isEmpty) {
      return <String>{};
    }
    await ensureSchema();
    final Set<String> result = <String>{};
    for (final List<String> chunk in _chunks(ids)) {
      final String placeholders = List<String>.filled(
        chunk.length,
        '?',
      ).join(',');
      final List<Map<String, Object?>> rows = await db.query(
        focusTableName,
        columns: const <String>['verse_id'],
        where: 'verse_id IN ($placeholders)',
        whereArgs: chunk,
      );
      for (final Map<String, Object?> row in rows) {
        final String id = row['verse_id'] as String? ?? '';
        if (id.isNotEmpty) {
          result.add(id);
        }
      }
    }
    return result;
  }

  /// Seluruh id ayat bertanda penting lintas korpus, terurut id kanonik.
  Future<List<String>> allFocusVerseIds() async {
    final Database? db = _db;
    if (db == null) {
      return const <String>[];
    }
    await ensureSchema();
    final List<Map<String, Object?>> rows = await db.query(
      focusTableName,
      columns: const <String>['verse_id'],
      orderBy: 'verse_id',
    );
    return rows
        .map((Map<String, Object?> row) => row['verse_id'] as String? ?? '')
        .where((String id) => id.isNotEmpty)
        .toList(growable: false);
  }

  /// Seluruh id ayat yang memiliki catatan tidak kosong, terurut id.
  ///
  /// Pemanggil tetap harus memetakan id ke korpus aktif; id lama yang tidak
  /// ditemukan tidak boleh menggagalkan sesi.
  Future<List<String>> allNoteVerseIds() async {
    final Database? db = _db;
    if (db == null) {
      return const <String>[];
    }
    await ensureSchema();
    final List<Map<String, Object?>> rows = await db.query(
      notesTableName,
      columns: const <String>['verse_id', 'note'],
      orderBy: 'verse_id',
    );
    return rows
        .where(
          (Map<String, Object?> row) =>
              (row['note'] as String? ?? '').trim().isNotEmpty,
        )
        .map((Map<String, Object?> row) => row['verse_id'] as String? ?? '')
        .where((String id) => id.isNotEmpty)
        .toList(growable: false);
  }

  /// Menambah/menghapus penanda penting untuk satu ayat. Id kosong diabaikan.
  Future<void> setFocused(String verseId, bool focused) async {
    final Database? db = _db;
    if (db == null || verseId.trim().isEmpty) {
      return;
    }
    await ensureSchema();
    if (!focused) {
      await db.delete(
        focusTableName,
        where: 'verse_id = ?',
        whereArgs: <Object?>[verseId],
      );
      return;
    }
    await db.insert(focusTableName, <String, Object?>{
      'verse_id': verseId,
      'updated_at_unix': _nowUnix(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  /// Apakah satu ayat ditandai pengguna pada perangkat ini.
  Future<bool> isBookmarked(String verseId) async {
    final Database? db = _db;
    final String id = verseId.trim();
    if (db == null || id.isEmpty) {
      return false;
    }
    await ensureSchema();
    final List<Map<String, Object?>> rows = await db.query(
      bookmarksTableName,
      columns: const <String>['verse_id'],
      where: 'verse_id = ?',
      whereArgs: <Object?>[id],
      limit: 1,
    );
    return rows.isNotEmpty;
  }

  /// Menambah/menghapus penanda ayat. Id kosong diabaikan.
  Future<void> setBookmarked(String verseId, bool bookmarked) async {
    final Database? db = _db;
    if (db == null || verseId.trim().isEmpty) {
      return;
    }
    await ensureSchema();
    if (!bookmarked) {
      await db.delete(
        bookmarksTableName,
        where: 'verse_id = ?',
        whereArgs: <Object?>[verseId],
      );
      return;
    }
    await db.insert(bookmarksTableName, <String, Object?>{
      'verse_id': verseId,
      'updated_at_unix': _nowUnix(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  /// Id ayat bertanda pada kumpulan id tertentu.
  Future<Set<String>> bookmarkedIds(Iterable<String> verseIds) async {
    final Database? db = _db;
    if (db == null) {
      return <String>{};
    }
    final List<String> ids = verseIds.toSet().toList(growable: false);
    if (ids.isEmpty) {
      return <String>{};
    }
    await ensureSchema();
    final Set<String> result = <String>{};
    for (final List<String> chunk in _chunks(ids)) {
      final String placeholders = List<String>.filled(
        chunk.length,
        '?',
      ).join(',');
      final List<Map<String, Object?>> rows = await db.query(
        bookmarksTableName,
        columns: const <String>['verse_id'],
        where: 'verse_id IN ($placeholders)',
        whereArgs: chunk,
      );
      for (final Map<String, Object?> row in rows) {
        final String id = row['verse_id'] as String? ?? '';
        if (id.isNotEmpty) {
          result.add(id);
        }
      }
    }
    return result;
  }

  /// Seluruh id ayat bertanda, terbaru lebih dulu.
  Future<List<String>> allBookmarkVerseIds() async {
    final Database? db = _db;
    if (db == null) {
      return const <String>[];
    }
    await ensureSchema();
    final List<Map<String, Object?>> rows = await db.query(
      bookmarksTableName,
      columns: const <String>['verse_id'],
      orderBy: 'updated_at_unix DESC, verse_id ASC',
    );
    return rows
        .map((Map<String, Object?> row) => row['verse_id'] as String? ?? '')
        .where((String id) => id.isNotEmpty)
        .toList(growable: false);
  }

  /// Penanda terbaru untuk melanjutkan sesi. Null bila belum ada penanda.
  Future<QuranMemoryMark?> latestMark() async {
    final Database? db = _db;
    if (db == null) {
      return null;
    }
    await ensureSchema();
    final List<Map<String, Object?>> rows = await db.query(
      tableName,
      columns: const <String>['verse_id', 'status', 'updated_at_unix'],
      orderBy: 'updated_at_unix DESC, rowid DESC',
      limit: 1,
    );
    if (rows.isEmpty) {
      return null;
    }
    final Map<String, Object?> row = rows.first;
    final String id = row['verse_id'] as String? ?? '';
    final int code = (row['status'] as num?)?.toInt() ?? 0;
    final int unix = (row['updated_at_unix'] as num?)?.toInt() ?? 0;
    final QuranMemoryStatus status = QuranMemoryStatusLabel.fromCode(code);
    if (id.isEmpty || status == QuranMemoryStatus.none) {
      return null;
    }
    return QuranMemoryMark(
      verseId: id,
      status: status,
      updatedAt: DateTime.fromMillisecondsSinceEpoch(unix * 1000),
    );
  }

  /// Ringkasan seluruh penanda dan catatan pada perangkat ini.
  Future<QuranMemorySummary> summary() async {
    final Database? db = _db;
    if (db == null) {
      return const QuranMemorySummary();
    }
    await ensureSchema();
    int memorized = 0;
    int needsReview = 0;
    final List<Map<String, Object?>> rows = await db.rawQuery(
      'SELECT status, COUNT(*) AS total FROM $tableName GROUP BY status',
    );
    for (final Map<String, Object?> row in rows) {
      final int code = (row['status'] as num?)?.toInt() ?? 0;
      final int total = (row['total'] as num?)?.toInt() ?? 0;
      if (code == QuranMemoryStatus.memorized.code) {
        memorized = total;
      } else if (code == QuranMemoryStatus.needsReview.code) {
        needsReview = total;
      }
    }
    final int notes =
        Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM $notesTableName'),
        ) ??
        0;
    final int focused =
        Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM $focusTableName'),
        ) ??
        0;
    return QuranMemorySummary(
      memorized: memorized,
      needsReview: needsReview,
      notes: notes,
      focused: focused,
    );
  }

  static Iterable<List<String>> _chunks(List<String> ids) sync* {
    const int chunkSize = 400;
    for (int start = 0; start < ids.length; start += chunkSize) {
      yield ids.sublist(
        start,
        start + chunkSize > ids.length ? ids.length : start + chunkSize,
      );
    }
  }

  static int _nowUnix() => DateTime.now().millisecondsSinceEpoch ~/ 1000;
}
