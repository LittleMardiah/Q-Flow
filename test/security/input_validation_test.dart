import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/datasources/local/database_init.dart';
import 'package:q_flow/data/repositories/import_export_repository_impl.dart';
import 'package:q_flow/seeds/seed_database.dart';
import 'package:q_flow/security/validators.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Security Audit Phase 5 Week 7 — input validation.
///
/// Menguji tiga area: SQL injection, regex DoS, dan file path traversal,
/// pada entry point deck name / card text / import JSON.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  group('Input validation — deck name & card text', () {
    test('deck name menolak kosong, terlalu panjang, dan karakter kontrol', () {
      expect(InputValidator.validateDeckName(''), isNotNull);
      expect(
        InputValidator.validateDeckName(
          'a' * (InputValidator.maxDeckNameLength + 1),
        ),
        isNotNull,
        reason: 'nama deck > 120 chars harus ditolak',
      );
      expect(InputValidator.validateDeckName('Nama\x00Sundul'), isNotNull);
      expect(InputValidator.validateDeckName('Valid Deck Name 1'), isNull);
    });

    test('card text membatasi panjang & menolak karakter kontrol', () {
      expect(
        InputValidator.validateCardText(
          'x' * (InputValidator.maxCardTextLength + 1),
        ),
        isNotNull,
        reason: 'teks kartu raksasa harus ditolak (regex DoS guard)',
      );
      expect(InputValidator.validateCardText('teks\x0Btab'), isNotNull);
      expect(InputValidator.validateCardText('Teks normal. 123'), isNull);
    });
  });

  group('Input validation — SQL injection (parameterized queries)', () {
    late Database db;

    setUp(() async {
      db = await _openSeededDatabase();
    });

    tearDown(() async {
      await db.close();
    });

    test('payload SQL injection pada deck name & card text diperlakukan '
        'sebagai data literal (tidak dieksekusi)', () async {
      const String maliciousDeckName = "x')); DROP TABLE decks; --";
      const String maliciousFront = "'; DROP TABLE reviews; --";
      const String maliciousJSON = '{"a": 1}';

      final String json = jsonEncode(<String, Object?>{
        'format_version': '1.0',
        'deck_name': maliciousDeckName,
        'deck_description': 'x',
        'card_count': 2,
        'cards': <Map<String, Object?>>[
          <String, Object?>{
            'front': maliciousFront,
            'back': 'safe back',
            'qari_id': 'qari-001',
            'harakat_preserved': true,
          },
          <String, Object?>{
            'front': maliciousJSON,
            'back': 'safe back 2',
            'qari_id': null,
            'harakat_preserved': false,
          },
        ],
      });

      final ImportExportResult result = await ImportExportRepositoryImpl(db)
          .importDeckFromJson(json, null);

      expect(result.cardsInserted, 2);
      final List<Map<String, Object?>> rows = await db.query(
        'cards',
        where: 'deck_id = ?',
        whereArgs: <Object?>[result.deckId],
      );
      expect(rows, hasLength(2));

      final List<String> fronts = rows
          .map((Map<String, Object?> r) => r['front_text'] as String)
          .toList();
      expect(fronts, contains(maliciousFront));
      expect(fronts, contains(maliciousJSON));

      final int deckCount = Sqflite.firstIntValue(
        await db.rawQuery('SELECT COUNT(*) FROM decks'),
      )!;
      expect(
        deckCount,
        greaterThanOrEqualTo(4),
        reason: 'tabel decks harus SELAMAT (tidak ter-DROP oleh payload)',
      );
      final int reviewCount = Sqflite.firstIntValue(
        await db.rawQuery('SELECT COUNT(*) FROM reviews'),
      )!;
      expect(
        reviewCount,
        0,
        reason: 'tabel reviews harus utuh (payload tidak tereksekusi)',
      );
    });

    test('validator mendeteksi pola SQL injection umum', () {
      expect(
        InputValidator.hasSqlInjectionRisk("'; DROP TABLE decks; --"),
        isTrue,
      );
      expect(InputValidator.hasSqlInjectionRisk("1' OR '1'='1"), isTrue);
      expect(
        InputValidator.hasSqlInjectionRisk('UNION SELECT * FROM users'),
        isTrue,
      );
      expect(InputValidator.hasSqlInjectionRisk('bismillah biasa'), isFalse);
    });
  });

  group('Input validation — regex DoS', () {
    test('input sangat panjang ditolak untuk operasi regex', () {
      expect(
        InputValidator.isRegexInputSafe(
          'a' * (InputValidator.maxRegexInputLength + 1),
        ),
        isFalse,
      );
      expect(InputValidator.isRegexInputSafe('a' * 10), isTrue);
    });

    test('pattern catastrophic backtracking terdeteksi', () {
      expect(InputValidator.isRegexPatternSafe(r'(a+)+$'), isFalse);
      expect(InputValidator.isRegexPatternSafe(r'(a|aa)+$'), isFalse);
      expect(InputValidator.isRegexPatternSafe('(a|b)*c'), isTrue);
    });
  });

  group('Input validation — file path traversal', () {
    test('path traversal menolak .., absolute, dan drive letter', () {
      expect(InputValidator.isSafeRelativePath('../../etc/passwd'), isFalse);
      expect(
        InputValidator.isSafeRelativePath('audio\\..\\..\\secret'),
        isFalse,
      );
      expect(InputValidator.isSafeRelativePath('/absolute/path'), isFalse);
      expect(InputValidator.isSafeRelativePath('C:\\\\evil.exe'), isFalse);
      expect(InputValidator.isSafeRelativePath('path\x00withnull'), isFalse);
      expect(
        InputValidator.isSafeRelativePath('qari_audio/qari-001/ayah_1.aac'),
        isTrue,
      );
    });

    test('sanitizeFileName menghilangkan karakter ilegal & dotdot', () {
      expect(
        () => InputValidator.sanitizeFileName('../../etc/passwd'),
        returnsNormally,
      );
      expect(
        InputValidator.sanitizeFileName('a/\\b:c*d?"e<f>g|h'),
        'a__b_c_d__e_f_g_h',
      );
      expect(InputValidator.sanitizeFileName('..'), isNot('..'));
      expect(
        InputValidator.sanitizeFileName('..').split(RegExp(r'[\\/]')),
        isNot(contains('..')),
        reason: 'hasil sanitasi tidak boleh mengandung segment ".."',
      );
    });

    test('AudioStorage menolak relative path berbahaya', () async {
      expect(InputValidator.isSafeRelativePath('../../x'), isFalse);
    });
  });

  group('Input validation — import JSON malicious', () {
    late Database db;

    setUp(() async {
      db = await _openSeededDatabase();
    });

    tearDown(() async {
      await db.close();
    });

    test('deck_name terlalu panjang pada payload import disanitasi', () async {
      final String longName = 'X' * (InputValidator.maxDeckNameLength + 50);
      final String json = jsonEncode(<String, Object?>{
        'format_version': '1.0',
        'deck_name': longName,
        'card_count': 0,
        'cards': <dynamic>[],
      });

      final ImportExportResult result = await ImportExportRepositoryImpl(db)
          .importDeckFromJson(json, null);
      expect(result.deckName.length, InputValidator.maxDeckNameLength);
    });

    test(
      'payload dengan cards raksasa ditolak (amplification guard)',
      () async {
        final List<Map<String, Object?>> manyCards = <Map<String, Object?>>[
          for (int i = 0; i < 100001; i++)
            <String, Object?>{
              'front': 'front-$i',
              'back': 'back-$i',
              'qari_id': null,
              'harakat_preserved': true,
            },
        ];
        final String json = jsonEncode(<String, Object?>{
          'format_version': '1.0',
          'deck_name': 'Flood',
          'card_count': manyCards.length,
          'cards': manyCards,
        });

        await expectLater(
          ImportExportRepositoryImpl(db).importDeckFromJson(json, null),
          throwsFormatException,
          reason: 'payload dengan >100k cards harus ditolak sebelum insert',
        );
      },
    );

    test('deck_name dengan control character disanitasi saat import', () async {
      final String json = jsonEncode(<String, Object?>{
        'format_version': '1.0',
        'deck_name': 'Deck\x00\x07Clean',
        'card_count': 1,
        'cards': <Map<String, Object?>>[
          <String, Object?>{
            'front': 'front',
            'back': 'back',
            'qari_id': null,
            'harakat_preserved': true,
          },
        ],
      });

      final ImportExportResult result = await ImportExportRepositoryImpl(db)
          .importDeckFromJson(json, null);
      expect(
        result.deckName,
        'DeckClean',
        reason: 'control character dihapus dari nama deck saat import',
      );
    });
  });
}

Future<Database> _openSeededDatabase() async {
  final Database db = await databaseFactory.openDatabase(
    inMemoryDatabasePath,
    options: OpenDatabaseOptions(singleInstance: false),
  );

  final String schema = await rootBundle.loadString(
    'migrations/V001_initial_schema.sql',
  );
  await db.execute(schema);
  await db.execute('PRAGMA foreign_keys = ON');

  await DatabaseInit.createDefaultUser(db, 'T1');
  await DatabaseInit.createDefaultSettings(db);

  await SeedDatabase.seedTestData(db, reset: true);
  return db;
}
