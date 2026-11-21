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
  final String title;
  final String? surah;
  final int? ayah;
  final DateTime lastReviewedAt;

  const StudyWeakItem({
    required this.contentKey,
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
    final DateTime now = DateTime.now();
    final String id = const Uuid().v4();
    await _db.insert(_sessionsTable, <String, Object?>{
      'id': id,
      'user_id': defaultUserId,
      'kind': kind,
      'content_key': contentKey,
      'title': title,
      'score': score,
      'juz': juz,
      'surah': surah,
      'ayah': ayah,
      'created_at': now.toIso8601String(),
      'created_at_unix': now.millisecondsSinceEpoch ~/ 1000,
    });
    return StudySessionEntry(
      id: id,
      kind: kind,
      contentKey: contentKey,
      title: title,
      score: score,
      surah: surah,
      ayah: ayah,
      createdAt: now,
    );
  }

  Future<List<StudySessionEntry>> getRecentSessions({int limit = 8}) async {
    await ensureSchema();
    final List<Map<String, Object?>> rows = await _db.query(
      _sessionsTable,
      orderBy: 'created_at_unix DESC, rowid DESC',
      limit: limit,
    );
    return rows.map(_sessionFromRow).toList();
  }

  Future<StudyProgressStats> getStats() async {
    await ensureSchema();
    final List<Map<String, Object?>> rows = await _db.query(
      _sessionsTable,
      orderBy: 'created_at_unix DESC, rowid DESC',
      limit: 500,
    );
    final List<StudySessionEntry> sessions = rows.map(_sessionFromRow).toList();

    int veryStrong = 0;
    int fairlyStrong = 0;
    int notRemembered = 0;
    final Set<String> activeDayKeys = <String>{};
    final Map<String, StudySessionEntry> latestPerItem =
        <String, StudySessionEntry>{};
    for (final StudySessionEntry session in sessions) {
      switch (session.score) {
        case 3:
          veryStrong++;
          break;
        case 2:
          fairlyStrong++;
          break;
        default:
          notRemembered++;
      }
      activeDayKeys.add(
        '${session.createdAt.year}-${session.createdAt.month}-'
        '${session.createdAt.day}',
      );
      latestPerItem.putIfAbsent(session.contentKey, () => session);
    }

    final List<StudyWeakItem> weak = latestPerItem.values
        .where((StudySessionEntry session) => session.score == 1)
        .map(
          (StudySessionEntry session) => StudyWeakItem(
            contentKey: session.contentKey,
            title: session.title,
            surah: session.surah,
            ayah: session.ayah,
            lastReviewedAt: session.createdAt,
          ),
        )
        .toList();

    return StudyProgressStats(
      totalSessions: sessions.length,
      veryStrong: veryStrong,
      fairlyStrong: fairlyStrong,
      notRemembered: notRemembered,
      activeDays: activeDayKeys.length,
      weakItems: weak,
      // Simpan semua sesi yang dipakai untuk statistik (maksimal 500) agar
      // grafik frekuensi 7 hari tidak hanya menghitung 14 sesi terakhir.
      recentSessions: sessions,
    );
  }

  Future<List<StudyDeckEntry>> getDecks() async {
    await ensureSchema();
    final List<Map<String, Object?>> rows = await _db.query(
      _decksTable,
      orderBy: 'created_at_unix DESC',
    );
    return rows
        .map(
          (Map<String, Object?> row) => StudyDeckEntry(
            id: row['id'] as String,
            name: row['name'] as String,
            verseId: row['verse_id'] as String,
            createdAt: DateTime.parse(row['created_at'] as String),
          ),
        )
        .toList();
  }

  /// Simpan ayat hasil pencarian sebagai deck murojaah. Idempotent per ayat.
  Future<StudyDeckEntry> addVerseAsDeck(QuranVerse verse) async {
    await ensureSchema();
    final List<Map<String, Object?>> existing = await _db.query(
      _decksTable,
      where: 'verse_id = ?',
      whereArgs: <Object?>[verse.id],
      limit: 1,
    );
    if (existing.isNotEmpty) {
      final Map<String, Object?> row = existing.first;
      return StudyDeckEntry(
        id: row['id'] as String,
        name: row['name'] as String,
        verseId: row['verse_id'] as String,
        createdAt: DateTime.parse(row['created_at'] as String),
      );
    }

    final DateTime now = DateTime.now();
    final StudyDeckEntry deck = StudyDeckEntry(
      id: const Uuid().v4(),
      name: 'Murojaah ${verse.reference}',
      verseId: verse.id,
      createdAt: now,
    );
    await _db.insert(_decksTable, <String, Object?>{
      'id': deck.id,
      'user_id': defaultUserId,
      'name': deck.name,
      'verse_id': deck.verseId,
      'created_at': now.toIso8601String(),
      'created_at_unix': now.millisecondsSinceEpoch ~/ 1000,
    });
    return deck;
  }

  Future<void> deleteDeck(String deckId) async {
    await ensureSchema();
    await _db.delete(
      _decksTable,
      where: 'id = ?',
      whereArgs: <Object?>[deckId],
    );
  }

  static StudySessionEntry _sessionFromRow(Map<String, Object?> row) {
    return StudySessionEntry(
      id: row['id'] as String,
      kind: row['kind'] as String? ?? 'quran',
      contentKey: row['content_key'] as String,
      title: row['title'] as String? ?? '',
      score: (row['score'] as num?)?.toInt() ?? 1,
      surah: row['surah'] as String?,
      ayah: row['ayah'] as int?,
      createdAt: DateTime.parse(row['created_at'] as String),
    );
  }
}
