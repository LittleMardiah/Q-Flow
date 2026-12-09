import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../../../services/device_info_service.dart';
import '../../audio/qari_profiles.dart';
import 'database_client.dart';

class DatabaseInit {
  static const String _databaseName = 'q_flow.db';
  static const String _schemaPath = 'migrations/V001_initial_schema.sql';

  static const String _defaultUserId = 'default-user';
  static const String _defaultUserName = 'Pengguna Q-Flow';

  static Database? _database;

  /// Future pembukaan yang sedang berjalan.
  ///
  /// Sebelum audit putaran 59 jalur ini hanya memeriksa `_database != null`
  /// lalu meng-`await` pembukaan. Dua pemanggil bersamaan (main + splash,
  /// atau splash dibuka ulang cepat) sama-sama melihat `null`, lalu
  /// mengeksekusi `openDatabase`, PRAGMA, `integrity_check`, dan seeding
  /// default user/deck DUA kali. Memo future membuatnya single-flight.
  static Future<Database>? _opening;

  /// Kunci operasi buka/tutup agar tidak pernah tumpang-tindih.
  ///
  /// `closeDatabase()` saat pembukaan masih berjalan dulu menunggu kunci ini
  /// lepas; tanpa itu koneksi bisa ditutup di tengah seeding.
  static Completer<void>? _lock;

  /// Error pembukaan terakhir (null bila sukses). Dipakai layar/pengujian
  /// untuk membedakan "belum dibuka" dari "gagal dibuka".
  static Object? _lastOpenError;

  static Object? get lastOpenError => _lastOpenError;

  /// Koneksi yang benar-benar masih terbuka.
  static Database? get current {
    final Database? db = _database;
    return (db != null && db.isOpen) ? db : null;
  }

  static bool get isOpen => current != null;

  /// Membuka database sekali saja, walaupun dipanggil bersamaan.
  ///
  /// [databasePath] hanya dipakai pengujian (file sementara) supaya tidak
  /// menyentuh database produksi; jalur aplikasi selalu memakai default.
  static Future<Database> initDatabase({String? databasePath}) {
    final Database? open = current;
    if (open != null) {
      return Future<Database>.value(open);
    }
    final Future<Database>? inFlight = _opening;
    if (inFlight != null) {
      return inFlight;
    }
    final Completer<Database> completer = Completer<Database>();
    // Didaftarkan sebelum pembukaan dimulai supaya pemanggil bersamaan
    // langsung memakai future yang sama.
    _opening = completer.future;
    _startOpen(completer, databasePath);
    return completer.future;
  }

  /// Menutup koneksi. Idempotent dan aman dipanggil saat pembukaan berjalan.
  static Future<void> closeDatabase() {
    return _serialized<void>(_closeLocked);
  }

  /// Menutup lalu membuka ulang dalam satu operasi berurutan.
  ///
  /// Dipakai setelah kondisi yang memaksa koneksi dihentikan (mis. database
  /// dikunci proses lain) agar tidak ada celah bagi pembukaan lain untuk
  /// menyelip di antara close dan open.
  static Future<Database> reopenDatabase({String? databasePath}) {
    final Completer<Database> completer = Completer<Database>();
    _opening = completer.future;
    _startOpen(completer, databasePath, closeFirst: true);
    return completer.future;
  }

  /// Menjalankan [action] pada koneksi hidup.
  ///
  /// Bila koneksi ternyata sudah tertutup (skenario sqflite menutup koneksi
  /// sendiri setelah error fatal), koneksi dibuka ulang SEKALI lalu aksi
  /// diulang. Error lain tetap diteruskan agar bug tidak tersembunyi.
  static Future<T> withDatabase<T>(
    Future<T> Function(Database db) action, {
    String? databasePath,
  }) async {
    Database db = await initDatabase(databasePath: databasePath);
    if (!db.isOpen) {
      db = await reopenDatabase(databasePath: databasePath);
    }
    try {
      return await action(db);
    } on DatabaseException catch (error) {
      if (!error.isDatabaseClosedError()) {
        rethrow;
      }
      final Database reopened = await reopenDatabase(
        databasePath: databasePath,
      );
      return action(reopened);
    }
  }

  /// Menjalankan [action] secara eksklusif. Bila operasi lain sedang berjalan,
  /// pemanggil menunggu sampai kunci dilepas.
  ///
  /// Kunci dilepas di `finally` pada zona async yang sama; tidak ada rantai
  /// future statis yang bisa tertinggal antar-siklus hidup aplikasi/pengujian.
  static Future<T> _serialized<T>(Future<T> Function() action) async {
    while (_lock != null) {
      final Completer<void> held = _lock!;
      try {
        await held.future;
      } catch (_) {
        // Kunci selalu dilepas; kegagalan pemegang sebelumnya diabaikan.
      }
    }
    final Completer<void> lock = Completer<void>();
    _lock = lock;
    try {
      return await action();
    } finally {
      if (identical(_lock, lock)) {
        _lock = null;
      }
      if (!lock.isCompleted) {
        lock.complete();
      }
    }
  }

  static void _startOpen(
    Completer<Database> completer,
    String? databasePath, {
    bool closeFirst = false,
  }) {
    _serialized<Database>(() async {
      if (closeFirst) {
        await _closeLocked();
      }
      return _openLocked(databasePath);
    }).then<void>(
      (Database db) {
        if (identical(_opening, completer.future)) {
          _opening = null;
        }
        if (!completer.isCompleted) {
          completer.complete(db);
        }
      },
      onError: (Object error, StackTrace stack) {
        if (identical(_opening, completer.future)) {
          _opening = null;
        }
        if (!completer.isCompleted) {
          completer.completeError(error, stack);
        }
      },
    );
  }

  static Future<void> _closeLocked() async {
    final Database? db = _database;
    _database = null;
    if (db == null || !db.isOpen) {
      return;
    }
    try {
      await db.close();
    } catch (error) {
      // Menutup koneksi yang sudah rusak tidak boleh menjatuhkan aplikasi.
      debugPrint('DatabaseInit: close diabaikan: $error');
    }
  }

  static Future<Database> _openLocked(String? databasePath) async {
    final Database? cached = current;
    if (cached != null) {
      return cached;
    }

    Database? opened;
    try {
      final String dbPath =
          databasePath ?? join(await getDatabasesPath(), _databaseName);

      final Database db = await openDatabase(
        dbPath,
        version: 1,
        onCreate: _onCreate,
      );
      opened = db;

      // Fase 1 Day 3-4: PRAGMA per device tier WAJIB diterapkan di jalur
      // produksi. Sebelum audit 2026-11-20 jalur ini tidak pernah memanggil
      // DatabaseClient, sehingga WAL/cache/busy_timeout tidak aktif walau
      // didokumentasikan (TD-QF-006).
      final String deviceTier = await DeviceInfoService.detectDeviceTier();
      debugPrint('Detected device tier: $deviceTier');
      final DatabaseClient client = DatabaseClient(db);
      await client.applyPragma(deviceTier);
      // Idempotent (IF NOT EXISTS). Schema V001 sudah membuat indeks, tetapi
      // jalur ini menjaga DB lama yang dibuat sebelum indeks lengkap.
      await client.createIndexes();

      await db.execute('PRAGMA foreign_keys = ON');

      // F015: kolom first_run_completed diperkenalkan setelah V001 dirilis.
      // Bagi DB lama (tanpa kolom) tambahkan lewat ALTER TABLE idempotent.
      await _ensureSettingsFirstRunColumn(db);
      await _ensureStudyDisplayColumns(db);

      final List<Map<String, Object?>> result = await db.rawQuery(
        'PRAGMA integrity_check',
      );
      debugPrint('PRAGMA integrity_check: ${result.first.values.first}');

      await createDefaultUser(db, deviceTier);
      await createSampleDeck(db);
      await createDefaultSettings(db);
      await ensureCanonicalQaris(db);

      _database = db;
      _lastOpenError = null;
      return db;
    } catch (error) {
      // Jangan tinggalkan koneksi setengah jadi: bila PRAGMA/seeding gagal,
      // koneksi ditutup agar percobaan berikutnya benar-benar fresh.
      if (opened != null && opened.isOpen) {
        try {
          await opened.close();
        } catch (_) {}
      }
      _database = null;
      _lastOpenError = error;
      rethrow;
    }
  }

  /// F015: pastikan kolom `first_run_completed` ada di tabel settings.
  ///
  /// DB fresh mendapatkan kolom dari V001_initial_schema.sql; DB yang dibuat
  /// sebelum F015 perlu ALTER TABLE. Idempotent: cek pragma_table_info dulu.
  static Future<void> _ensureSettingsFirstRunColumn(Database db) async {
    final List<Map<String, Object?>> columns = await db.rawQuery(
      "SELECT name FROM pragma_table_info('settings') "
      "WHERE name = 'first_run_completed'",
    );
    if (columns.isNotEmpty) {
      return;
    }
    await db.execute(
      'ALTER TABLE settings '
      'ADD COLUMN first_run_completed INTEGER NOT NULL DEFAULT 0',
    );
    debugPrint('F015: added settings.first_run_completed via ALTER TABLE');
  }

  /// Kolom preferensi tampilan Study untuk DB lama. Idempotent.
  static Future<void> _ensureStudyDisplayColumns(Database db) async {
    const Map<String, String> columns = <String, String>{
      'show_translation': 'INTEGER NOT NULL DEFAULT 1',
      'smooth_center_scroll': 'INTEGER NOT NULL DEFAULT 1',
      'hide_arabic_font_controls': 'INTEGER NOT NULL DEFAULT 0',
      'hide_secondary_shortcuts': 'INTEGER NOT NULL DEFAULT 0',
      'calm_mushaf_mode': 'INTEGER NOT NULL DEFAULT 0',
      'arabic_font_size': 'REAL NOT NULL DEFAULT 28',
      'translation_font_size': 'REAL NOT NULL DEFAULT 14',
    };
    for (final MapEntry<String, String> entry in columns.entries) {
      final List<Map<String, Object?>> found = await db.rawQuery(
        "SELECT name FROM pragma_table_info('settings') WHERE name = ?",
        <Object?>[entry.key],
      );
      if (found.isEmpty) {
        await db.execute(
          'ALTER TABLE settings ADD COLUMN ${entry.key} ${entry.value}',
        );
        debugPrint('Study display: added settings.${entry.key}');
      }
    }
  }

  /// Menambahkan Qari resmi (Alafasy & Maher) secara aditif dan idempotent.
  ///
  /// Skema V001 hanya membawa tiga Qari legacy; dua Qari prioritas audio
  /// didaftarkan di sini agar pemilih Qari yang ada langsung mengenalinya
  /// tanpa migrasi skema. `ConflictAlgorithm.ignore` membuat pemanggilan
  /// berulang aman dan tidak menimpa metadata yang sudah ada.
  static Future<void> ensureCanonicalQaris(Database db) async {
    final String nowIso = DateTime.now().toIso8601String();
    final int nowUnix = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    for (final QariProfile profile in QariProfiles.official) {
      await db.insert(
        'qaris',
        profile.toDatabaseRow(nowIso: nowIso, nowUnix: nowUnix),
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }
  }

  static Future<void> _onCreate(Database db, int version) async {
    final String schemaSql = await _readSchema();
    await db.execute(schemaSql);
  }

  static Future<String> _readSchema() async {
    return rootBundle.loadString(_schemaPath);
  }

  static Future<void> createDefaultUser(Database db, String deviceTier) async {
    final List<Map<String, Object?>> existing = await db.query(
      'users',
      columns: const <String>['id'],
      where: 'id = ?',
      whereArgs: <Object?>[_defaultUserId],
      limit: 1,
    );

    if (existing.isNotEmpty) {
      return;
    }

    final DateTime now = DateTime.now();
    final String nowIso = now.toIso8601String();
    final int nowUnix = now.millisecondsSinceEpoch ~/ 1000;

    await db.insert('users', <String, Object?>{
      'id': _defaultUserId,
      'name': _defaultUserName,
      'language_code': 'id',
      'theme_mode': 'light',
      'device_tier': deviceTier,
      'fsrs_retention_threshold': 0.9,
      'recording_bitrate_kbps': 64,
      'autoplay_qari_audio': 1,
      'waveform_display_enabled': 1,
      'created_at': nowIso,
      'updated_at': nowIso,
      'created_at_unix': nowUnix,
      'updated_at_unix': nowUnix,
    });
  }

  static Future<void> createDefaultSettings(Database db) async {
    final List<Map<String, Object?>> existing = await db.query(
      'settings',
      columns: const <String>['id'],
      where: 'user_id = ?',
      whereArgs: <Object?>[_defaultUserId],
      limit: 1,
    );

    if (existing.isNotEmpty) {
      return;
    }

    final DateTime now = DateTime.now();
    final String nowIso = now.toIso8601String();
    final int nowUnix = now.millisecondsSinceEpoch ~/ 1000;

    await db.insert('settings', <String, Object?>{
      'id': const Uuid().v4(),
      'user_id': _defaultUserId,
      'autoplay_qari_audio': 1,
      'fsrs_target_retention': 0.9,
      'recording_quality': 'normal',
      'theme_mode': 'light',
      'language_code': 'id',
      'created_at': nowIso,
      'updated_at': nowIso,
      'created_at_unix': nowUnix,
      'updated_at_unix': nowUnix,
    });
  }

  /// F015: Buat sample deck "Vocabulary" (5 cards Quranic) pada first run.
  ///
  /// Idempotent: hanya dibuat bila belum ada deck aktif bernama "Vocabulary"
  /// untuk default user. Dipanggil dari [initDatabase] setelah
  /// [createDefaultUser].
  static Future<void> createSampleDeck(Database db) async {
    final List<Map<String, Object?>> existing = await db.query(
      'decks',
      columns: const <String>['id'],
      // Tanpa filter is_deleted: deck sample yang sudah dihapus user tidak
      // boleh dibuat ulang otomatis pada setiap start aplikasi.
      where: 'user_id = ? AND name = ?',
      whereArgs: const <Object?>[_defaultUserId, 'Vocabulary'],
      limit: 1,
    );

    if (existing.isNotEmpty) {
      return;
    }

    final DateTime now = DateTime.now();
    final String nowIso = now.toIso8601String();
    final int nowUnix = now.millisecondsSinceEpoch ~/ 1000;
    final String deckId = const Uuid().v4();

    const List<Map<String, Object>> sampleCards = <Map<String, Object>>[
      <String, Object>{
        'front': 'بِسْمِ اللَّهِ الرَّحْمَنِ الرَّحِيمِ',
        'back': 'In the name of Allah, the Entirely Merciful, the Especially Merciful',
        'qari_id': 'qari-001',
        'harakat_preserved': 1,
      },
      <String, Object>{
        'front': 'الْحَمْدُ لِلَّهِ رَبِّ الْعَالَمِينَ',
        'back': 'All praise is due to Allah, Lord of the worlds',
        'qari_id': 'qari-001',
        'harakat_preserved': 1,
      },
      <String, Object>{
        'front': 'الرَّحْمَنِ',
        'back': 'The Entirely Merciful',
        'qari_id': 'qari-001',
        'harakat_preserved': 1,
      },
      <String, Object>{
        'front': 'الرَّحِيمِ',
        'back': 'The Especially Merciful',
        'qari_id': 'qari-001',
        'harakat_preserved': 1,
      },
      <String, Object>{
        'front': 'مَالِكِ يَوْمِ الدِّينِ',
        'back': 'Master of the Day of Judgment',
        'qari_id': 'qari-001',
        'harakat_preserved': 1,
      },
    ];

    await db.transaction((Transaction txn) async {
      await txn.insert('decks', <String, Object?>{
        'id': deckId,
        'user_id': _defaultUserId,
        'name': 'Vocabulary',
        'description': 'Sample deck untuk berlatih kosa kata Al-Quran.',
        'category': 'vocabulary',
        'color_hex': '#3498DB',
        'icon_emoji': '📚',
        'total_cards': sampleCards.length,
        'due_cards': sampleCards.length,
        'new_cards': sampleCards.length,
        'cards_reviewed_today': 0,
        'daily_limit_cards': 20,
        'fsrs_request_retention': 0.9,
        'fsrs_max_increase': 1.5,
        'deck_version': 1,
        'source_format': 'json',
        'id_sync_status': 'local',
        'created_at': nowIso,
        'updated_at': nowIso,
        'created_at_unix': nowUnix,
        'updated_at_unix': nowUnix,
        'is_deleted': 0,
      });

      final Batch batch = txn.batch();
      for (final Map<String, Object> card in sampleCards) {
        batch.insert('cards', <String, Object?>{
          'id': const Uuid().v4(),
          'deck_id': deckId,
          'user_id': _defaultUserId,
          'front_text': card['front'],
          'back_text': card['back'],
          'qari_id': card['qari_id'],
          'harakat_preserved': card['harakat_preserved'],
          'fsrs_stability_days': 1.0,
          'fsrs_difficulty': 0.5,
          'fsrs_retention_prob': 0.95,
          'fsrs_reps': 0,
          'fsrs_lapses': 0,
          'is_new': 1,
          'is_suspended': 0,
          'is_buried': 0,
          'next_review_at': nowIso,
          'next_review_at_unix': nowUnix,
          'id_sync_status': 'local',
          'created_at': nowIso,
          'updated_at': nowIso,
          'created_at_unix': nowUnix,
          'updated_at_unix': nowUnix,
          'is_deleted': 0,
        });
      }
      await batch.commit(noResult: true);
    });
  }
}
