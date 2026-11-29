import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../../domain/entities/qflow_content.dart';

class StudySessionEntry {
  final String id;
  final String kind;
  final String contentKey;
  final String title;
  final int score;
  final String? surah;
  final int? ayah;
  final DateTime createdAt;

  const StudySessionEntry({
    required this.id,
    required this.kind,
    required this.contentKey,
    required this.title,
    required this.score,
    this.surah,
    this.ayah,
    required this.createdAt,
  });

  String get kindLabel {
    switch (kind) {
      case 'tajwid':
        return 'Tajwid';
      case 'vocabulary':
        return 'Vocabulary';
      default:
        return 'Quran';
    }
  }

  String get scoreLabel {
    switch (score) {
      case 3:
        return 'Sangat Ingat';
      case 2:
        return 'Cukup Ingat';
      default:
        return 'Masih Tidak Ingat';
    }
  }
}

class StudyDeckEntry {
  final String id;
  final String name;
  final String verseId;
  final DateTime createdAt;

  const StudyDeckEntry({
    required this.id,
    required this.name,
    required this.verseId,
    required this.createdAt,
  });
}

class StudyWeakItem {
  final String contentKey;
  final String kind;
  final String title;
  final String? surah;
  final int? ayah;
  final DateTime lastReviewedAt;

  const StudyWeakItem({
    required this.contentKey,
    required this.kind,
    required this.title,
    this.surah,
    this.ayah,
    required this.lastReviewedAt,
  });
}

class StudyProgressStats {
  final int totalSessions;
  final int veryStrong;
  final int fairlyStrong;
  final int notRemembered;
  final int activeDays;
  final List<StudyWeakItem> weakItems;
  final List<StudySessionEntry> recentSessions;

  const StudyProgressStats({
    required this.totalSessions,
    required this.veryStrong,
    required this.fairlyStrong,
    required this.notRemembered,
    required this.activeDays,
    required this.weakItems,
    required this.recentSessions,
  });

  int percentOf(int value) {
    if (totalSessions == 0) {
      return 0;
    }
    return ((value / totalSessions) * 100).round();
  }
}

/// Persistensi progres alur Study.
///
/// Tabel dibuat aditif dan idempotent (`CREATE TABLE IF NOT EXISTS`) agar
/// database V001 lama maupun database uji tetap dapat memakai alur ini tanpa
/// migrasi yang merusak. Tabel ini tidak mengubah skema review/FSRS.
class StudyRepositoryImpl {
  static const String defaultUserId = 'default-user';
  static const Set<String> sessionKinds = <String>{
    'quran',
    'tajwid',
    'vocabulary',
  };
  static const int maxContentKeyLength = 256;
  static const int maxTitleLength = 1000;
  static const int maxSurahLength = 120;
  static const String _sessionsTable = 'study_sessions';
  static const String _decksTable = 'study_decks';

  final Database _db;

  const StudyRepositoryImpl(this._db);

  Future<void> ensureSchema() async {
    await _db.execute('''
      CREATE TABLE IF NOT EXISTS $_sessionsTable (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        kind TEXT NOT NULL,
        content_key TEXT NOT NULL,
        title TEXT NOT NULL,
        score INTEGER NOT NULL,
        juz INTEGER,
        surah TEXT,
        ayah INTEGER,
        created_at TEXT NOT NULL,
        created_at_unix INTEGER NOT NULL
      )
    ''');
    await _db.execute(
      'CREATE INDEX IF NOT EXISTS idx_study_sessions_created '
      'ON $_sessionsTable(created_at_unix DESC)',
    );
    await _db.execute(
      'CREATE INDEX IF NOT EXISTS idx_study_sessions_item '
      'ON $_sessionsTable(content_key, created_at_unix DESC)',
    );
    await _db.execute('''
      CREATE TABLE IF NOT EXISTS $_decksTable (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        name TEXT NOT NULL,
        verse_id TEXT NOT NULL,
        created_at TEXT NOT NULL,
        created_at_unix INTEGER NOT NULL
      )
    ''');
    await _db.execute(
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_study_decks_verse '
      'ON $_decksTable(verse_id)',
    );
  }

  Future<StudySessionEntry> recordSession({
    required String kind,
    required String contentKey,
    required String title,
    required int score,
    String? surah,
    int? ayah,
    int? juz,
  }) async {
    await ensureSchema();
    if (score < 1 || score > 3) {
      throw ArgumentError.value(score, 'score', 'Must be 1, 2, or 3.');
    }
    final String normalizedKind = kind.trim();
    if (!sessionKinds.contains(normalizedKind)) {
      throw ArgumentError.value(
        kind,
        'kind',
        'Must be quran, tajwid, or vocabulary.',
      );
    }
    final String normalizedKey = contentKey.trim();
    if (normalizedKey.isEmpty) {
      throw ArgumentError.value(contentKey, 'contentKey', 'Must not be empty.');
    }
    if (normalizedKey.length > maxContentKeyLength) {
      throw ArgumentError.value(
        contentKey,
        'contentKey',
        'Must be at most $maxContentKeyLength characters.',
      );
    }
    final String normalizedTitle = title.trim();
    if (normalizedTitle.isEmpty) {
      throw ArgumentError.value(title, 'title', 'Must not be empty.');
    }
    if (normalizedTitle.length > maxTitleLength) {
      throw ArgumentError.value(
        title,
        'title',
        'Must be at most $maxTitleLength characters.',
      );
    }
    final String? normalizedSurah = surah?.trim();
    if (normalizedSurah != null && normalizedSurah.length > maxSurahLength) {
      throw ArgumentError.value(
        surah,
        'surah',
        'Must be at most $maxSurahLength characters.',
      );
    }
    if (juz != null && (juz < 1 || juz > 30)) {
      throw ArgumentError.value(juz, 'juz', 'Must be between 1 and 30.');
    }
    if (ayah != null && ayah < 1) {
      throw ArgumentError.value(ayah, 'ayah', 'Must be positive.');
    }
    final DateTime now = DateTime.now();
    final String id = const Uuid().v4();
    await _db.insert(_sessionsTable, <String, Object?>{
      'id': id,
      'user_id': defaultUserId,
      'kind': normalizedKind,
      'content_key': normalizedKey,
      'title': normalizedTitle,
      'score': score,
      'juz': juz,
      'surah': normalizedSurah,
      'ayah': ayah,
      'created_at': now.toIso8601String(),
      'created_at_unix': now.millisecondsSinceEpoch ~/ 1000,
    });
    return StudySessionEntry(
      id: id,
      kind: normalizedKind,
      contentKey: normalizedKey,
      title: normalizedTitle,
      score: score,
      surah: normalizedSurah,
      ayah: ayah,
      createdAt: now,
    );
  }

  Future<List<StudySessionEntry>> getRecentSessions({int limit = 8}) async {
    if (limit < 1 || limit > 200) {
      throw ArgumentError.value(limit, 'limit', 'Must be between 1 and 200.');
    }
    await ensureSchema();
    final List<Map<String, Object?>> rows = await _db.query(
      _sessionsTable,
      orderBy: 'created_at_unix DESC, rowid DESC',
      limit: limit,
    );
    return rows.map(_sessionFromRow).toList();
  }

  /// Statistik all-time + jendela sesi terbaru untuk grafik.
  ///
  /// Total, distribusi skor, hari aktif, dan item lemah dihitung dari seluruh
  /// tabel memakai agregasi SQL. [recentLimit] membatasi baris yang didekode
  /// ke Dart: Stats memakai 500 untuk chart 7 hari, Home hanya 3, dan hub
  /// Study hanya 1. [includeWeakItems] dapat dimatikan oleh Home yang tidak
  /// menampilkan item lemah agar subquery evaluasi terakhir tidak dijalankan.
  Future<StudyProgressStats> getStats({
    int recentLimit = 500,
    bool includeWeakItems = true,
  }) async {
    if (recentLimit < 1 || recentLimit > 500) {
      throw ArgumentError.value(
        recentLimit,
        'recentLimit',
        'Must be between 1 and 500.',
      );
    }
    await ensureSchema();
    final List<Map<String, Object?>> summaryRows = await _db.rawQuery('''
      SELECT
        COUNT(*) AS total,
        COALESCE(SUM(CASE WHEN score = 3 THEN 1 ELSE 0 END), 0)
          AS very_strong,
        COALESCE(SUM(CASE WHEN score = 2 THEN 1 ELSE 0 END), 0)
          AS fairly_strong,
        COALESCE(SUM(CASE WHEN score = 1 THEN 1 ELSE 0 END), 0)
          AS not_remembered,
        COUNT(DISTINCT substr(created_at, 1, 10)) AS active_days
      FROM $_sessionsTable
    ''');
    final Map<String, Object?> summary = summaryRows.first;

    final List<Map<String, Object?>> rows = await _db.query(
      _sessionsTable,
      orderBy: 'created_at_unix DESC, rowid DESC',
      limit: recentLimit,
    );
    final List<StudySessionEntry> sessions = rows.map(_sessionFromRow).toList();

    List<StudyWeakItem> weakItems = const <StudyWeakItem>[];
    if (includeWeakItems) {
      // Ambil evaluasi terakhir per item dari SELURUH riwayat. Subquery memakai
      // index (content_key, created_at_unix) dan tidak menarik semua sesi ke
      // Dart. Bila dua evaluasi punya detik yang sama, urutan rowid terbaru
      // menang dan duplikat di-dedupe lewat putIfAbsent.
      final List<Map<String, Object?>> weakRows = await _db.rawQuery('''
        SELECT s.content_key, s.kind, s.title, s.surah, s.ayah, s.created_at,
               s.created_at_unix
        FROM $_sessionsTable s
        WHERE s.score = 1
          AND s.rowid = (
            SELECT latest.rowid
            FROM $_sessionsTable latest
            WHERE latest.content_key = s.content_key
            ORDER BY latest.created_at_unix DESC, latest.rowid DESC
            LIMIT 1
          )
        ORDER BY s.created_at_unix DESC, s.rowid DESC
      ''');
      final Map<String, StudyWeakItem> weakByKey = <String, StudyWeakItem>{};
      for (final Map<String, Object?> row in weakRows) {
        // Baris tanpa content_key tidak dapat dipetakan ke korpus; bila tidak
        // dilewati, semua baris rusak akan menyatu pada satu kunci kosong dan
        // menampilkan item lemah palsu.
        final String contentKey = (row['content_key'] as String? ?? '').trim();
        if (contentKey.isEmpty) {
          continue;
        }
        final String rawKind = (row['kind'] as String? ?? '').trim();
        final int unix = (row['created_at_unix'] as num?)?.toInt() ?? 0;
        final DateTime created =
            DateTime.tryParse(row['created_at'] as String? ?? '') ??
            DateTime.fromMillisecondsSinceEpoch(unix * 1000);
        final StudyWeakItem item = StudyWeakItem(
          contentKey: contentKey,
          kind: rawKind.isEmpty ? 'quran' : rawKind,
          title: row['title'] as String? ?? '',
          surah: row['surah'] as String?,
          ayah: (row['ayah'] as num?)?.toInt(),
          lastReviewedAt: created,
        );
        weakByKey.putIfAbsent(item.contentKey, () => item);
      }
      weakItems = List<StudyWeakItem>.unmodifiable(weakByKey.values);
    }

    return StudyProgressStats(
      totalSessions: (summary['total'] as num?)?.toInt() ?? 0,
      veryStrong: (summary['very_strong'] as num?)?.toInt() ?? 0,
      fairlyStrong: (summary['fairly_strong'] as num?)?.toInt() ?? 0,
      notRemembered: (summary['not_remembered'] as num?)?.toInt() ?? 0,
      activeDays: (summary['active_days'] as num?)?.toInt() ?? 0,
      weakItems: weakItems,
      // Jendela terbatas untuk grafik/riwayat ringkas; total tetap all-time.
      recentSessions: sessions,
    );
  }

  /// Riwayat sesi bertahap untuk sheet “Riwayat Belajar”.
  ///
  /// Query hanya dijalankan saat sheet dibuka atau memuat halaman berikutnya,
  /// sehingga Home tetap ringan. [kind] membatasi ke jenis tertentu; null
  /// berarti semua jenis. Offset + limit memakai urutan terbaru yang sama
  /// dengan recentSessions.
  Future<List<StudySessionEntry>> getSessionHistory({
    String? kind,
    int limit = 30,
    int offset = 0,
  }) async {
    if (limit < 1 || limit > 200) {
      throw ArgumentError.value(limit, 'limit', 'Must be between 1 and 200.');
    }
    if (offset < 0) {
      throw ArgumentError.value(offset, 'offset', 'Must be >= 0.');
    }
    await ensureSchema();
    final String? normalizedKind = kind?.trim();
    final List<Map<String, Object?>> rows = await _db.query(
      _sessionsTable,
      where: normalizedKind == null || normalizedKind.isEmpty
          ? null
          : 'kind = ?',
      whereArgs: normalizedKind == null || normalizedKind.isEmpty
          ? null
          : <Object?>[normalizedKind],
      orderBy: 'created_at_unix DESC, rowid DESC',
      limit: limit,
      offset: offset,
    );
    return rows.map(_sessionFromRow).toList();
  }

  /// Deck murojaah terbaru lebih dulu, dengan tie-break rowid agar dua deck
  /// yang dibuat pada detik yang sama tidak bertukar urutan antar query.
  Future<List<StudyDeckEntry>> getDecks() async {
    await ensureSchema();
    final List<Map<String, Object?>> rows = await _db.query(
      _decksTable,
      orderBy: 'created_at_unix DESC, rowid DESC',
    );
    return rows
        .map(_deckFromRow)
        .whereType<StudyDeckEntry>()
        .toList(growable: false);
  }

  /// Simpan ayat hasil pencarian sebagai deck murojaah. Idempotent per ayat.
  ///
  /// Cek-lalu-tulis dapat dilalui dua permintaan paralel; indeks unik
  /// `verse_id` menjadi penjaga terakhir. Bila insert kalah balapan, baris yang
  /// sudah ada dikembalikan (atau diperbaiki bila rusak) agar pemanggil tidak
  /// menerima exception untuk deck yang sebenarnya sudah dibuat.
  Future<StudyDeckEntry> addVerseAsDeck(QuranVerse verse) async {
    final String verseId = verse.id.trim();
    if (verseId.isEmpty) {
      throw ArgumentError.value(verse.id, 'verse.id', 'Must not be empty.');
    }
    await ensureSchema();
    final StudyDeckEntry? existing = await _deckByVerseId(verseId);
    if (existing != null) {
      return existing;
    }

    final DateTime now = DateTime.now();
    final StudyDeckEntry deck = StudyDeckEntry(
      id: const Uuid().v4(),
      name: 'Murojaah ${verse.reference}',
      verseId: verseId,
      createdAt: now,
    );
    final Map<String, Object?> row = <String, Object?>{
      'id': deck.id,
      'user_id': defaultUserId,
      'name': deck.name,
      'verse_id': deck.verseId,
      'created_at': now.toIso8601String(),
      'created_at_unix': now.millisecondsSinceEpoch ~/ 1000,
    };
    try {
      await _db.insert(_decksTable, row);
    } on DatabaseException catch (error) {
      if (!error.isUniqueConstraintError()) {
        rethrow;
      }
      final StudyDeckEntry? raced = await _deckByVerseId(verseId);
      if (raced != null) {
        return raced;
      }
      // Baris lama ada tetapi tidak dapat dipetakan (mis. id kosong). Perbaiki
      // di tempat agar ayat ini tetap punya deck yang dapat dibuka.
      await _db.update(
        _decksTable,
        row,
        where: 'verse_id = ?',
        whereArgs: <Object?>[verseId],
      );
    }
    return deck;
  }

  Future<StudyDeckEntry?> _deckByVerseId(String verseId) async {
    final List<Map<String, Object?>> rows = await _db.query(
      _decksTable,
      where: 'verse_id = ?',
      whereArgs: <Object?>[verseId],
      limit: 1,
    );
    if (rows.isEmpty) {
      return null;
    }
    return _deckFromRow(rows.first);
  }

  Future<void> deleteDeck(String deckId) async {
    await ensureSchema();
    await _db.delete(
      _decksTable,
      where: 'id = ?',
      whereArgs: <Object?>[deckId],
    );
  }

  /// Baris deck yang rusak (id/ayat kosong atau tanggal tak terbaca) tidak
  /// boleh menggagalkan seluruh daftar. Tanggal jatuh ke created_at_unix; baris
  /// tanpa id/ayat dilewati karena tidak dapat dipetakan kembali ke korpus.
  static StudyDeckEntry? _deckFromRow(Map<String, Object?> row) {
    final String id = row['id'] as String? ?? '';
    final String verseId = row['verse_id'] as String? ?? '';
    if (id.trim().isEmpty || verseId.trim().isEmpty) {
      return null;
    }
    final int unix = (row['created_at_unix'] as num?)?.toInt() ?? 0;
    final DateTime created =
        DateTime.tryParse(row['created_at'] as String? ?? '') ??
        DateTime.fromMillisecondsSinceEpoch(unix * 1000);
    return StudyDeckEntry(
      id: id,
      name: (row['name'] as String? ?? '').trim().isEmpty
          ? 'Murojaah $verseId'
          : row['name'] as String,
      verseId: verseId,
      createdAt: created,
    );
  }

  static StudySessionEntry _sessionFromRow(Map<String, Object?> row) {
    final String kind = row['kind'] as String? ?? 'quran';
    final int unix = (row['created_at_unix'] as num?)?.toInt() ?? 0;
    // Baris valid selalu punya ISO; jatuh ke Unix agar riwayat lama/terdampak
    // korupsi eksternal tidak membuat Home/History gagal total dibaca.
    final DateTime created =
        DateTime.tryParse(row['created_at'] as String? ?? '') ??
        DateTime.fromMillisecondsSinceEpoch(unix * 1000);
    final int rawScore = (row['score'] as num?)?.toInt() ?? 1;
    return StudySessionEntry(
      id: row['id'] as String? ?? '',
      kind: kind.isEmpty ? 'quran' : kind,
      contentKey: row['content_key'] as String? ?? '',
      title: row['title'] as String? ?? '',
      score: rawScore.clamp(1, 3).toInt(),
      surah: row['surah'] as String?,
      ayah: (row['ayah'] as num?)?.toInt(),
      createdAt: created,
    );
  }
}
