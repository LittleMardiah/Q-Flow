import 'dart:math' show Random;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import '../../../services/device_info_service.dart';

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

    await db.execute('PRAGMA foreign_keys = ON');

    final List<Map<String, Object?>> result =
        await db.rawQuery('PRAGMA integrity_check');
    debugPrint('PRAGMA integrity_check: ${result.first.values.first}');

    final String deviceTier = await DeviceInfoService.detectDeviceTier();
    debugPrint('Detected device tier: $deviceTier');

    await createDefaultUser(db, deviceTier);
    await createDefaultSettings(db);

    _database = db;
    return db;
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
      'id': _generateUuid(),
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

  static String _generateUuid() {
    final Random random = Random.secure();
    final List<int> data =
        List<int>.generate(16, (_) => random.nextInt(256));
    data[6] = (data[6] & 0x0f) | 0x40;
    data[8] = (data[8] & 0x3f) | 0x80;
    final String hex =
        data.map((int b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-${hex.substring(16, 20)}-'
        '${hex.substring(20)}';
  }
}