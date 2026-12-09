import 'dart:async';
import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import 'quran_memorization_store.dart';
import 'settings_repository_impl.dart';
import 'study_repository_impl.dart';

class BackupRestoreResult {
  final int decks;
  final int cards;
  final int reviews;
  final int studySessions;
  final int studyDecks;
  final int memoryMarks;
  final int verseNotes;
  final int focusVerses;
  final int lastPositions;
  final int bookmarks;
  final DateTime restoredAt;

  const BackupRestoreResult({
    required this.decks,
    required this.cards,
    required this.reviews,
    required this.studySessions,
    required this.studyDecks,
    required this.restoredAt,
    this.memoryMarks = 0,
    this.verseNotes = 0,
    this.focusVerses = 0,
    this.lastPositions = 0,
    this.bookmarks = 0,
  });
}

class BackupValidationException implements Exception {
  final String message;

  const BackupValidationException(this.message);

  @override
  String toString() => 'BackupValidationException: $message';
}

/// Backup penuh data pengguna (deck, kartu, jadwal, review, statistik,
/// preferensi, dan progres Study) ke JSON.
///
/// Prinsip keamanan restore:
///   - seluruh isi file divalidasi SEBELUM database diubah;
///   - penggantian data berjalan dalam satu transaksi, sehingga kegagalan
///     apa pun me-rollback dan data lama tetap utuh.
class BackupRepositoryImpl {
  static const String formatName = 'qflow-backup';
  static const int formatVersion = 2;
  static const List<String> requiredLists = <String>[
    'users',
    'settings',
    'decks',
    'cards',
    'reviews',
  ];
  static const List<String> optionalLists = <String>[
    'statistics',
    'audio_files',
    'waveforms',
    'study_sessions',
    'study_decks',
    'quran_memorization',
    'quran_verse_notes',
    'quran_focus_verses',
    'quran_last_positions',
    'quran_verse_bookmarks',
  ];

  final Database _db;

  /// Ekspor dan restore pada database yang sama dijalankan berurutan.
  /// Tanpa ini, validasi skema yang asinkron dapat membuat ekspor menyela di
  /// antara dua restore dan menghasilkan snapshot yang bukan kondisi akhir.
  static final Expando<Future<void>> _locks = Expando<Future<void>>();

  BackupRepositoryImpl(this._db);

  Future<T> _serialized<T>(Future<T> Function() action) {
    final Future<void> previous = _locks[_db] ?? Future<void>.value();
    final Completer<void> gate = Completer<void>();
    _locks[_db] = gate.future;
    return previous.then((_) => action()).whenComplete(() {
      if (!gate.isCompleted) {
        gate.complete();
      }
    });
  }

  Future<String> exportBackupJson() {
    return _serialized(_exportBackupJson);
  }

  Future<String> _exportBackupJson() async {
    // Tabel progres Study bersifat aditif; pastikan ada sebelum membaca agar
    // backup tetap berhasil pada database yang baru dibuka/uji.
    await StudyRepositoryImpl(_db).ensureSchema();
    // Tabel hafalan/catatan juga aditif; pastikan ada agar backup pertama
    // pada DB baru tetap memuat array kosong, bukan gagal.
    await QuranMemorizationStore(_db).ensureSchema();
    await SettingsRepositoryImpl(_db).ensureSchema();
    final Map<String, Object?> data = <String, Object?>{};
    for (final String table in <String>[...requiredLists, ...optionalLists]) {
      // Sesi Study memakai rowid sebagai tie-break detik yang sama. Simpan
      // urutan kronologis agar restore tidak membalik riwayat same-second.
      data[table] = table == 'study_sessions'
          ? await _db.query(table, orderBy: 'created_at_unix ASC, rowid ASC')
          : await _db.query(table);
    }
    final Map<String, Object?> payload = <String, Object?>{
      'app': 'Q-Flow',
      'format': formatName,
      'version': formatVersion,
      'schema_version': 1,
      'exported_at': DateTime.now().toIso8601String(),
      'data': data,
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  Future<BackupRestoreResult> restoreFromJson(String jsonString) {
    return _serialized(() => _restoreFromJson(jsonString));
  }

  Future<BackupRestoreResult> _restoreFromJson(String jsonString) async {
    await StudyRepositoryImpl(_db).ensureSchema();
    await QuranMemorizationStore(_db).ensureSchema();
    await SettingsRepositoryImpl(_db).ensureSchema();
    final Map<String, dynamic> payload = _decodeAndValidate(jsonString);
    final Map<String, dynamic> data = payload['data'] as Map<String, dynamic>;
    // Bentuk kolom diverifikasi terhadap skema nyata sebelum satu baris pun
    // dihapus/ditulis. Tanpa ini, kolom asing atau NOT NULL yang hilang baru
    // meledak di tengah transaksi (rollback memang aman, tetapi pesannya
    // bukan penolakan backup yang bersih).
    await _validateTableShape(data);

    // Backup lama (format 2 sebelum fitur hafalan) tidak memuat kunci ini.
    // Dalam kasus itu data lokal tidak dihapus; hanya backup yang benar-benar
    // membawa bagian tersebut yang mengganti isinya, sehingga restore file
    // lama tidak diam-diam menghapus penanda/catatan pengguna.
    final bool replaceMemory = data.containsKey('quran_memorization');
    final bool replaceNotes = data.containsKey('quran_verse_notes');
    final bool replaceFocus = data.containsKey('quran_focus_verses');
    final bool replacePositions = data.containsKey('quran_last_positions');
    final bool replaceBookmarks = data.containsKey('quran_verse_bookmarks');

    final List<Map<String, dynamic>> users = _rows(data, 'users');
    final List<Map<String, dynamic>> settings = _rows(data, 'settings');
    final List<Map<String, dynamic>> decks = _rows(data, 'decks');
    final List<Map<String, dynamic>> cards = _rows(data, 'cards');
    final List<Map<String, dynamic>> reviews = _rows(data, 'reviews');
    final List<Map<String, dynamic>> statistics = _rows(data, 'statistics');
    final List<Map<String, dynamic>> audioFiles = _rows(data, 'audio_files');
    final List<Map<String, dynamic>> waveforms = _rows(data, 'waveforms');
    final List<Map<String, dynamic>> sessions = _rows(data, 'study_sessions');
    final List<Map<String, dynamic>> studyDecks = _rows(data, 'study_decks');
    final List<Map<String, dynamic>> memoryMarks = _rows(
      data,
      'quran_memorization',
    );
    final List<Map<String, dynamic>> verseNotes = _rows(
      data,
      'quran_verse_notes',
    );
    final List<Map<String, dynamic>> focusVerses = _rows(
      data,
      'quran_focus_verses',
    );
    final List<Map<String, dynamic>> lastPositions = _rows(
      data,
      'quran_last_positions',
    );
    final List<Map<String, dynamic>> bookmarks = _rows(
      data,
      'quran_verse_bookmarks',
    );

    _validateRows(users, settings, decks, cards, reviews, sessions, studyDecks);
    _validateMemoryRows(
      memoryMarks,
      verseNotes,
      focusVerses,
      lastPositions,
      bookmarks,
    );
    final List<Map<String, dynamic>> orderedSessions = _chronologicalSessions(
      sessions,
    );

    final DateTime now = DateTime.now();
    await _db.transaction((Transaction txn) async {
      for (final String table in <String>[
        'waveforms',
        'audio_files',
        'reviews',
        'statistics',
        'study_sessions',
        'study_decks',
        'cards',
        'decks',
        'settings',
        'users',
        if (replaceMemory) 'quran_memorization',
        if (replaceNotes) 'quran_verse_notes',
        if (replaceFocus) 'quran_focus_verses',
        if (replacePositions) 'quran_last_positions',
        if (replaceBookmarks) 'quran_verse_bookmarks',
      ]) {
        await txn.delete(table);
      }

      await _insertAll(txn, 'users', users);
      await _insertAll(txn, 'settings', settings);
      await _insertAll(txn, 'decks', decks);
      await _insertAll(txn, 'cards', cards);
      await _insertAll(txn, 'reviews', reviews);
      await _insertAll(txn, 'statistics', statistics);
      await _insertAll(txn, 'audio_files', audioFiles);
      await _insertAll(txn, 'waveforms', waveforms);
      await _insertAll(txn, 'study_sessions', orderedSessions);
      await _insertAll(txn, 'study_decks', studyDecks);
      if (replaceMemory) {
        await _insertAll(txn, 'quran_memorization', memoryMarks);
      }
      if (replaceNotes) {
        await _insertAll(txn, 'quran_verse_notes', verseNotes);
      }
      if (replaceFocus) {
        await _insertAll(txn, 'quran_focus_verses', focusVerses);
      }
      if (replacePositions) {
        await _insertAll(txn, 'quran_last_positions', lastPositions);
      }
      if (replaceBookmarks) {
        await _insertAll(txn, 'quran_verse_bookmarks', bookmarks);
      }
    });

    return BackupRestoreResult(
      decks: decks.length,
      cards: cards.length,
      reviews: reviews.length,
      studySessions: sessions.length,
      studyDecks: studyDecks.length,
      memoryMarks: memoryMarks.length,
      verseNotes: verseNotes.length,
      focusVerses: focusVerses.length,
      lastPositions: lastPositions.length,
      bookmarks: bookmarks.length,
      restoredAt: now,
    );
  }

  Map<String, dynamic> _decodeAndValidate(String jsonString) {
    if (jsonString.trim().isEmpty) {
      throw const BackupValidationException('File backup kosong.');
    }
    final Object? decoded;
    try {
      decoded = jsonDecode(jsonString);
    } on FormatException {
      throw const BackupValidationException('File bukan JSON yang valid.');
    }
    if (decoded is! Map<String, dynamic>) {
      throw const BackupValidationException('Akar JSON harus berupa objek.');
    }
    if (decoded['app'] != 'Q-Flow' || decoded['format'] != formatName) {
      throw const BackupValidationException(
        'File bukan backup Q-Flow yang dikenali.',
      );
    }
    if (decoded['version'] != formatVersion) {
      throw BackupValidationException(
        'Versi backup tidak didukung '
        '(ditemukan ${decoded['version']}, didukung $formatVersion).',
      );
    }
    final Object? dataValue = decoded['data'];
    if (dataValue is! Map<String, dynamic>) {
      throw const BackupValidationException(
        'Bagian "data" tidak ditemukan atau rusak.',
      );
    }
    for (final String key in requiredLists) {
      if (dataValue[key] is! List) {
        throw BackupValidationException('Bagian data.$key wajib berupa array.');
      }
    }
    for (final String key in optionalLists) {
      if (dataValue.containsKey(key) && dataValue[key] is! List) {
        throw BackupValidationException('Bagian data.$key tidak valid.');
      }
    }
    if ((dataValue['users'] as List<dynamic>).isEmpty) {
      throw const BackupValidationException('Backup tidak berisi user.');
    }
    if ((dataValue['settings'] as List<dynamic>).isEmpty) {
      throw const BackupValidationException('Backup tidak berisi settings.');
    }
    return decoded;
  }

  /// Urutkan sesi lama->baru dengan tie-break stabil. Rowid hasil restore
  /// mengikuti urutan ini, sehingga `created_at_unix DESC, rowid DESC` pada
  /// riwayat tetap sama dengan urutan sebelum backup—termasuk detik sama.
  static List<Map<String, dynamic>> _chronologicalSessions(
    List<Map<String, dynamic>> rows,
  ) {
    final List<(int, Map<String, dynamic>)> indexed = rows.indexed.toList();
    indexed.sort((
      (int, Map<String, dynamic>) a,
      (int, Map<String, dynamic>) b,
    ) {
      final int aUnix = (a.$2['created_at_unix'] as num?)?.toInt() ?? 0;
      final int bUnix = (b.$2['created_at_unix'] as num?)?.toInt() ?? 0;
      final int byUnix = aUnix.compareTo(bUnix);
      if (byUnix != 0) {
        return byUnix;
      }
      final String aText = a.$2['created_at'] as String? ?? '';
      final String bText = b.$2['created_at'] as String? ?? '';
      final int byText = aText.compareTo(bText);
      if (byText != 0) {
        return byText;
      }
      return a.$1.compareTo(b.$1);
    });
    return indexed
        .map(((int, Map<String, dynamic>) row) => row.$2)
        .toList(growable: false);
  }

  static List<Map<String, dynamic>> _rows(
    Map<String, dynamic> data,
    String key,
  ) {
    final Object? value = data[key];
    if (value is! List) {
      return <Map<String, dynamic>>[];
    }
    final List<Map<String, dynamic>> rows = <Map<String, dynamic>>[];
    for (final Object? item in value) {
      if (item is! Map<String, dynamic>) {
        throw BackupValidationException('Baris data.$key tidak valid.');
      }
      rows.add(item);
    }
    return rows;
  }

  void _validateRows(
    List<Map<String, dynamic>> users,
    List<Map<String, dynamic>> settings,
    List<Map<String, dynamic>> decks,
    List<Map<String, dynamic>> cards,
    List<Map<String, dynamic>> reviews,
    List<Map<String, dynamic>> sessions,
    List<Map<String, dynamic>> studyDecks,
  ) {
    _requireUniqueIds(users, 'id', 'users');
    final Set<String> userIds = <String>{};
    for (final Map<String, dynamic> row in users) {
      _requireString(row, 'id', 'users');
      userIds.add(row['id'] as String);
    }

    _requireUniqueIds(settings, 'id', 'settings');
    _requireUniqueIds(settings, 'user_id', 'settings');
    for (final Map<String, dynamic> row in settings) {
      _requireString(row, 'id', 'settings');
      _requireString(row, 'user_id', 'settings');
      if (!userIds.contains(row['user_id'])) {
        throw const BackupValidationException(
          'Settings merujuk user yang tidak ada di backup.',
        );
      }
    }

    _requireUniqueIds(decks, 'id', 'decks');
    final Set<String> deckIds = <String>{};
    for (final Map<String, dynamic> row in decks) {
      _requireString(row, 'id', 'decks');
      _requireString(row, 'user_id', 'decks');
      _requireString(row, 'name', 'decks');
      if (!userIds.contains(row['user_id'])) {
        throw const BackupValidationException(
          'Deck merujuk user yang tidak ada di backup.',
        );
      }
      deckIds.add(row['id'] as String);
    }

    _requireUniqueIds(cards, 'id', 'cards');
    final Set<String> cardIds = <String>{};
    for (final Map<String, dynamic> row in cards) {
      _requireString(row, 'id', 'cards');
      _requireString(row, 'deck_id', 'cards');
      _requireString(row, 'user_id', 'cards');
      _requireString(row, 'front_text', 'cards');
      _requireString(row, 'back_text', 'cards');
      if (!deckIds.contains(row['deck_id'])) {
        throw const BackupValidationException(
          'Kartu merujuk deck yang tidak ada di backup.',
        );
      }
      if (!userIds.contains(row['user_id'])) {
        throw const BackupValidationException(
          'Kartu merujuk user yang tidak ada di backup.',
        );
      }
      // Jadwal kartu diparse UI/Review; tanggal rusak tidak boleh masuk lalu
      // membuat antrean tampak kosong atau melempar saat dibaca.
      for (final String key in <String>[
        'next_review_at',
        'last_review_at',
        'frozen_until',
      ]) {
        if (row[key] != null) {
          _requireDate(row, key, 'cards', allowTime: true);
        }
      }
      cardIds.add(row['id'] as String);
    }

    _requireUniqueIds(reviews, 'id', 'reviews');
    for (final Map<String, dynamic> row in reviews) {
      _requireString(row, 'id', 'reviews');
      _requireString(row, 'card_id', 'reviews');
      _requireString(row, 'deck_id', 'reviews');
      _requireString(row, 'user_id', 'reviews');
      // Review streak/retensi membaca tanggal ini; teks bertipe benar tetapi
      // tidak bisa diparse akan menghasilkan label grafik kosong.
      _requireDate(row, 'review_date', 'reviews', allowTime: true);
      _requireDate(row, 'review_datetime', 'reviews', allowTime: true);
      if (_asInt(row['review_datetime_unix']) == null) {
        throw const BackupValidationException(
          'Waktu Unix review.review_datetime_unix tidak valid.',
        );
      }
      final Object? timeTaken = row['time_taken_ms'];
      if (timeTaken != null &&
          (_asInt(timeTaken) == null || _asInt(timeTaken)! < 0)) {
        throw const BackupValidationException(
          'Durasi review.time_taken_ms tidak valid.',
        );
      }
      if (!cardIds.contains(row['card_id']) ||
          !deckIds.contains(row['deck_id'])) {
        throw const BackupValidationException(
          'Review merujuk kartu/deck yang tidak ada di backup.',
        );
      }
      if (!userIds.contains(row['user_id'])) {
        throw const BackupValidationException(
          'Review merujuk user yang tidak ada di backup.',
        );
      }
      final int? score = _asInt(row['score']);
      if (score == null || score < 0 || score > 5) {
        throw const BackupValidationException('Skor review di luar 0..5.');
      }
    }

    _requireUniqueIds(sessions, 'id', 'study_sessions');
    for (final Map<String, dynamic> row in sessions) {
      _requireString(row, 'id', 'study_sessions');
      _requireString(row, 'user_id', 'study_sessions');
      _requireString(row, 'kind', 'study_sessions');
      _requireString(row, 'content_key', 'study_sessions');
      _requireString(row, 'title', 'study_sessions');
      if (!userIds.contains(row['user_id'])) {
        throw const BackupValidationException(
          'Sesi Study merujuk user yang tidak ada di backup.',
        );
      }
      final String kind = row['kind'] as String;
      if (!StudyRepositoryImpl.sessionKinds.contains(kind)) {
        throw BackupValidationException(
          'Jenis sesi Study tidak dikenal: $kind.',
        );
      }
      final String contentKey = row['content_key'] as String;
      if (contentKey.trim().isEmpty ||
          contentKey.trim().length > StudyRepositoryImpl.maxContentKeyLength) {
        throw const BackupValidationException(
          'Kunci sesi Study harus teks 1..256 karakter.',
        );
      }
      final String title = row['title'] as String;
      if (title.trim().isEmpty ||
          title.trim().length > StudyRepositoryImpl.maxTitleLength) {
        throw const BackupValidationException(
          'Judul sesi Study harus teks 1..1000 karakter.',
        );
      }
      final int? score = _asInt(row['score']);
      if (score == null || score < 1 || score > 3) {
        throw const BackupValidationException('Skor sesi Study di luar 1..3.');
      }
      if (row['juz'] != null) {
        final int? juz = _asInt(row['juz']);
        if (juz == null || juz < 1 || juz > 30) {
          throw const BackupValidationException(
            'Juz sesi Study di luar 1..30.',
          );
        }
      }
      if (row['surah'] != null) {
        final Object? surah = row['surah'];
        if (surah is! String ||
            surah.trim().isEmpty ||
            surah.trim().length > StudyRepositoryImpl.maxSurahLength) {
          throw const BackupValidationException(
            'Surah sesi Study tidak valid.',
          );
        }
      }
      if (row['ayah'] != null) {
        final int? ayah = _asInt(row['ayah']);
        if (ayah == null || ayah < 1) {
          throw const BackupValidationException('Ayah sesi Study tidak valid.');
        }
      }
      _requireTimestamp(row, 'study_sessions');
    }

    _requireUniqueIds(studyDecks, 'id', 'study_decks');
    _requireUniqueIds(studyDecks, 'verse_id', 'study_decks');
    for (final Map<String, dynamic> row in studyDecks) {
      _requireString(row, 'id', 'study_decks');
      _requireString(row, 'user_id', 'study_decks');
      _requireString(row, 'name', 'study_decks');
      _requireString(row, 'verse_id', 'study_decks');
      final String deckName = row['name'] as String;
      final String verseId = row['verse_id'] as String;
      if (deckName.trim().isEmpty ||
          deckName.trim().length > StudyRepositoryImpl.maxTitleLength ||
          verseId.trim().isEmpty ||
          verseId.trim().length > StudyRepositoryImpl.maxContentKeyLength) {
        throw const BackupValidationException(
          'Nama/ayat deck murojaah tidak valid.',
        );
      }
      if (!userIds.contains(row['user_id'])) {
        throw const BackupValidationException(
          'Deck murojaah merujuk user yang tidak ada di backup.',
        );
      }
      _requireTimestamp(row, 'study_decks');
    }
  }

  /// Riwayat sesi dan deck murojaah diparse menjadi DateTime oleh UI. Tanpa
  /// validasi ini, payload yang lolos NOT NULL tetapi berisi teks waktu rusak
  /// baru meledak saat Home/History/Quran membacanya.
  static void _requireTimestamp(Map<String, dynamic> row, String table) {
    final Object? createdAt = row['created_at'];
    if (createdAt is! String || DateTime.tryParse(createdAt) == null) {
      throw BackupValidationException('Waktu $table.created_at tidak valid.');
    }
    if (row['created_at_unix'] is! num) {
      throw BackupValidationException(
        'Waktu Unix $table.created_at_unix tidak valid.',
      );
    }
  }

  void _validateMemoryRows(
    List<Map<String, dynamic>> marks,
    List<Map<String, dynamic>> notes,
    List<Map<String, dynamic>> focusVerses,
    List<Map<String, dynamic>> lastPositions,
    List<Map<String, dynamic>> bookmarks,
  ) {
    _requireUniqueIds(marks, 'verse_id', 'quran_memorization');
    for (final Map<String, dynamic> row in marks) {
      _requireString(row, 'verse_id', 'quran_memorization');
      final String verseId = row['verse_id'] as String;
      if (verseId.trim().isEmpty ||
          verseId.trim().length > StudyRepositoryImpl.maxContentKeyLength) {
        throw const BackupValidationException(
          'Id ayat penanda hafalan tidak valid.',
        );
      }
      final int? status = _asInt(row['status']);
      if (status == null || status < 0 || status > 2) {
        throw const BackupValidationException(
          'Status hafalan harus bernilai 0..2.',
        );
      }
      if (_asInt(row['updated_at_unix']) == null) {
        throw const BackupValidationException(
          'Waktu penanda hafalan tidak valid.',
        );
      }
    }

    _requireUniqueIds(notes, 'verse_id', 'quran_verse_notes');
    for (final Map<String, dynamic> row in notes) {
      _requireString(row, 'verse_id', 'quran_verse_notes');
      final String verseId = row['verse_id'] as String;
      if (verseId.trim().isEmpty ||
          verseId.trim().length > StudyRepositoryImpl.maxContentKeyLength) {
        throw const BackupValidationException('Id ayat catatan tidak valid.');
      }
      final Object? note = row['note'];
      if (note is! String || note.trim().isEmpty || note.trim().length > 2000) {
        throw const BackupValidationException(
          'Catatan ayat harus berupa teks 1..2000 karakter.',
        );
      }
      if (_asInt(row['updated_at_unix']) == null) {
        throw const BackupValidationException(
          'Waktu catatan ayat tidak valid.',
        );
      }
    }

    _requireUniqueIds(focusVerses, 'verse_id', 'quran_focus_verses');
    for (final Map<String, dynamic> row in focusVerses) {
      _requireString(row, 'verse_id', 'quran_focus_verses');
      final String verseId = row['verse_id'] as String;
      if (verseId.trim().isEmpty ||
          verseId.trim().length > StudyRepositoryImpl.maxContentKeyLength) {
        throw const BackupValidationException(
          'Id ayat penanda penting tidak valid.',
        );
      }
      if (_asInt(row['updated_at_unix']) == null) {
        throw const BackupValidationException(
          'Waktu penanda ayat penting tidak valid.',
        );
      }
    }

    _requireUniqueIds(lastPositions, 'scope', 'quran_last_positions');
    for (final Map<String, dynamic> row in lastPositions) {
      _requireString(row, 'scope', 'quran_last_positions');
      _requireString(row, 'verse_id', 'quran_last_positions');
      final Object? rawLabel = row['label'];
      if (rawLabel is! String) {
        throw const BackupValidationException(
          'Label posisi terakhir baca harus berupa teks.',
        );
      }
      final String scope = row['scope'] as String;
      final String verseId = row['verse_id'] as String;
      final String label = rawLabel;
      if (scope.trim().isEmpty ||
          scope.trim().length > StudyRepositoryImpl.maxContentKeyLength ||
          verseId.trim().isEmpty ||
          verseId.trim().length > StudyRepositoryImpl.maxContentKeyLength ||
          label.length > QuranMemorizationStore.maxPositionLabelLength) {
        throw const BackupValidationException(
          'Posisi terakhir baca tidak valid.',
        );
      }
      if (_asInt(row['updated_at_unix']) == null) {
        throw const BackupValidationException(
          'Waktu posisi terakhir baca tidak valid.',
        );
      }
    }

    _requireUniqueIds(bookmarks, 'verse_id', 'quran_verse_bookmarks');
    for (final Map<String, dynamic> row in bookmarks) {
      _requireString(row, 'verse_id', 'quran_verse_bookmarks');
      final String verseId = row['verse_id'] as String;
      if (verseId.trim().isEmpty ||
          verseId.trim().length > StudyRepositoryImpl.maxContentKeyLength) {
        throw const BackupValidationException(
          'Id ayat penanda bacaan tidak valid.',
        );
      }
      if (_asInt(row['updated_at_unix']) == null) {
        throw const BackupValidationException(
          'Waktu penanda bacaan tidak valid.',
        );
      }
    }
  }

  static int? _asInt(Object? value) => value is num ? value.toInt() : null;

  static void _requireDate(
    Map<String, dynamic> row,
    String key,
    String table, {
    required bool allowTime,
  }) {
    final Object? value = row[key];
    if (value is! String || value.trim().isEmpty) {
      throw BackupValidationException('Tanggal $table.$key wajib berupa teks.');
    }
    final String text = value.trim();
    if (!allowTime && !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(text)) {
      throw BackupValidationException(
        'Tanggal $table.$key harus berformat YYYY-MM-DD.',
      );
    }
    if (DateTime.tryParse(text) == null) {
      throw BackupValidationException('Tanggal $table.$key tidak valid.');
    }
  }

  /// Validasi generik terhadap `PRAGMA table_info`: kolom asing, kolom wajib
  /// yang hilang, tipe deklarasi yang tidak cocok, dan nilai non-skalar atau
  /// non-finite ditolak sebelum transaksi. Tabel opsional ikut diaudit agar
  /// `statistics`/`audio_files`/`waveforms` tidak menjadi celah.
  Future<void> _validateTableShape(Map<String, dynamic> data) async {
    for (final String table in <String>[...requiredLists, ...optionalLists]) {
      final Object? raw = data[table];
      if (raw is! List) {
        continue;
      }
      final List<Map<String, Object?>> columns = await _db.rawQuery(
        'PRAGMA table_info($table)',
      );
      if (columns.isEmpty) {
        throw BackupValidationException('Tabel $table tidak dikenal.');
      }
      final Map<String, _ColumnShape> shape = <String, _ColumnShape>{
        for (final Map<String, Object?> column in columns)
          column['name'] as String: _ColumnShape(
            name: column['name'] as String,
            type: (column['type'] as String? ?? '').trim(),
            required:
                ((column['notnull'] as num?)?.toInt() ?? 0) == 1 ||
                ((column['pk'] as num?)?.toInt() ?? 0) == 1,
            hasDefault: column['dflt_value'] != null,
          ),
      };
      for (final Object? item in raw) {
        if (item is! Map<String, dynamic>) {
          // Dilempar oleh _rows dengan pesan yang lebih spesifik.
          continue;
        }
        for (final MapEntry<String, dynamic> entry in item.entries) {
          final _ColumnShape? column = shape[entry.key];
          if (column == null) {
            throw BackupValidationException(
              'Kolom $table.${entry.key} tidak dikenal oleh skema.',
            );
          }
          final Object? value = entry.value;
          if (value is Map || value is List) {
            throw BackupValidationException(
              'Nilai $table.${entry.key} harus skalar.',
            );
          }
          if (value is num && !value.isFinite) {
            throw BackupValidationException(
              'Nilai $table.${entry.key} harus angka finite.',
            );
          }
          if (value != null && !column.accepts(value)) {
            throw BackupValidationException(
              'Tipe nilai $table.${entry.key} tidak cocok dengan skema.',
            );
          }
        }
        for (final _ColumnShape column in shape.values) {
          if (!column.required || column.hasDefault) {
            continue;
          }
          if (!item.containsKey(column.name) || item[column.name] == null) {
            throw BackupValidationException(
              'Kolom wajib $table.${column.name} tidak boleh kosong.',
            );
          }
        }
      }
    }
  }

  static void _requireUniqueIds(
    List<Map<String, dynamic>> rows,
    String key,
    String table,
  ) {
    final Set<String> seen = <String>{};
    for (final Map<String, dynamic> row in rows) {
      final Object? value = row[key];
      if (value is! String || value.isEmpty) {
        continue;
      }
      if (!seen.add(value)) {
        throw BackupValidationException(
          'Backup memuat $table.$key duplikat: $value.',
        );
      }
    }
  }

  static void _requireString(
    Map<String, dynamic> row,
    String key,
    String table,
  ) {
    final Object? value = row[key];
    if (value is! String || value.isEmpty) {
      throw BackupValidationException(
        'Kolom $table.$key wajib berupa teks tidak kosong.',
      );
    }
  }

  static Future<void> _insertAll(
    Transaction txn,
    String table,
    List<Map<String, dynamic>> rows,
  ) async {
    if (rows.isEmpty) {
      return;
    }
    final Batch batch = txn.batch();
    for (final Map<String, dynamic> row in rows) {
      batch.insert(table, row, conflictAlgorithm: ConflictAlgorithm.replace);
    }
    await batch.commit(noResult: true);
  }
}

/// Bentuk kolom dari `PRAGMA table_info` untuk validasi payload.
class _ColumnShape {
  final String name;
  final String type;
  final bool required;
  final bool hasDefault;

  const _ColumnShape({
    required this.name,
    required this.type,
    required this.required,
    required this.hasDefault,
  });

  /// Cocokkan nilai JSON dengan tipe deklarasi SQLite. Afinitas NUMERIC
  /// diperlakukan sebagai angka agar kolom REAL/INTEGER tidak menerima teks
  /// yang nanti gagal di-cast oleh Dart.
  bool accepts(Object value) {
    final String t = type.toUpperCase();
    if (t.contains('INT') ||
        t.contains('REAL') ||
        t.contains('FLOA') ||
        t.contains('DOUB') ||
        t.contains('NUM') ||
        t.contains('DEC')) {
      return value is num;
    }
    if (t.contains('TEXT') || t.contains('CHAR') || t.contains('CLOB')) {
      return value is String;
    }
    if (t.contains('BLOB')) {
      return value is List<int>;
    }
    return false;
  }
}
