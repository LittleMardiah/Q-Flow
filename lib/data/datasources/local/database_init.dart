import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../../../services/device_info_service.dart';
import 'database_client.dart';

class DatabaseInit {
  static const String _databaseName = 'q_flow.db';
  static const String _schemaPath = 'migrations/V001_initial_schema.sql';

  static const String _defaultUserId = 'default-user';
  static const String _defaultUserName = 'Pengguna Q-Flow';

  static Database? _database;

  static Future<Database> initDatabase() async {
    if (_database != null) {
      return _database!;
    }

    final String databasesPath = await getDatabasesPath();
    final String dbPath = join(databasesPath, _databaseName);

    final Database db = await openDatabase(
      dbPath,
      version: 1,
      onCreate: _onCreate,
    );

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

    _database = db;
    return db;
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
