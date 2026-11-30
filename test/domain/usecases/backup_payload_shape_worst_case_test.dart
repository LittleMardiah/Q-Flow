import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/backup_repository_impl.dart';
import 'package:q_flow/data/repositories/study_repository_impl.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../widget/db_test_utils.dart';

/// Payload backup yang tipenya tidak cocok dengan skema harus ditolak sebelum
/// transaksi, sehingga data aktif tetap utuh dan pesannya jelas.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Database db;
  late BackupRepositoryImpl backup;

  setUp(() async {
    db = await openTestDatabase();
    backup = BackupRepositoryImpl(db);
    await insertDeck(db, id: 'deck-keep', name: 'Keep', totalCards: 1);
    await insertCard(
      db,
      id: 'card-keep',
      deckId: 'deck-keep',
      frontText: 'الفجر',
      backText: 'fajar',
    );
    await StudyRepositoryImpl(db).recordSession(
      kind: 'quran',
      contentKey: '1:1',
      title: 'Sesi Lama',
      score: 3,
    );
  });

  tearDown(() async {
    await db.close();
  });

  Future<Map<String, dynamic>> exportedData() async {
    final Map<String, dynamic> payload =
        jsonDecode(await backup.exportBackupJson()) as Map<String, dynamic>;
    return payload['data'] as Map<String, dynamic>;
  }

  Future<void> expectRejectedPreservingData(String json) async {
    await expectLater(
      backup.restoreFromJson(json),
      throwsA(isA<BackupValidationException>()),
    );
    final List<Map<String, Object?>> decks = await db.query('decks');
    expect(decks.single['id'], 'deck-keep');
    final List<Map<String, Object?>> cards = await db.query('cards');
    expect(cards.single['id'], 'card-keep');
    final List<Map<String, Object?>> sessions = await db.query(
      'study_sessions',
    );
    expect(sessions.single['title'], 'Sesi Lama');
  }

  String wrap(Map<String, dynamic> data) {
    return jsonEncode(<String, dynamic>{
      'app': 'Q-Flow',
      'format': BackupRepositoryImpl.formatName,
      'version': BackupRepositoryImpl.formatVersion,
      'data': data,
    });
  }

  test('unknown column is rejected before mutation', () async {
    final Map<String, dynamic> data = await exportedData();
    final Map<String, dynamic> card = Map<String, dynamic>.from(
      (data['cards'] as List<dynamic>).single as Map<String, dynamic>,
    );
    card['kolom_masa_depan'] = 'x';
    data['cards'] = <dynamic>[card];

    await expectRejectedPreservingData(wrap(data));
  });

  test('wrong declared type for card FSRS is rejected cleanly', () async {
    final Map<String, dynamic> data = await exportedData();
    final Map<String, dynamic> card = Map<String, dynamic>.from(
      (data['cards'] as List<dynamic>).single as Map<String, dynamic>,
    );
    card['fsrs_stability_days'] = 'tinggi';
    data['cards'] = <dynamic>[card];

    await expectRejectedPreservingData(wrap(data));
  });

  test('missing NOT NULL column in optional table is rejected', () async {
    final Map<String, dynamic> data = await exportedData();
    // stats_date dan stats_date_unix wajib NOT NULL tanpa default.
    data['statistics'] = <dynamic>[
      <String, dynamic>{'id': 'stat-1', 'user_id': 'default-user'},
    ];

    await expectRejectedPreservingData(wrap(data));
  });

  test('non-scalar and non-finite values are rejected', () async {
    final Map<String, dynamic> data = await exportedData();
    final String now = DateTime.now().toIso8601String();
    data['waveforms'] = <dynamic>[
      <String, dynamic>{
        'id': 'wave-1',
        'audio_file_id': 'audio-1',
        'bin_count': 1,
        'sample_width_ms': 10,
        'peak_heights': <double>[0.1, 0.2],
        'computed_at': now,
        'computed_at_unix': 1,
        'created_at': now,
        'updated_at': now,
        'created_at_unix': 1,
        'updated_at_unix': 1,
      },
    ];
    await expectRejectedPreservingData(wrap(data));

    final Map<String, dynamic> second = await exportedData();
    final String json = jsonEncode(<String, dynamic>{
      'app': 'Q-Flow',
      'format': BackupRepositoryImpl.formatName,
      'version': BackupRepositoryImpl.formatVersion,
      'data': second,
    }).replaceFirst('"fsrs_stability_days":1.0', '"fsrs_stability_days":1e999');
    expect(json, contains('1e999'));
    await expectRejectedPreservingData(json);
  });

  test('corrupt review date and duration types are rejected', () async {
    final Map<String, dynamic> first = await exportedData();
    first['reviews'] = <dynamic>[
      <String, dynamic>{
        'id': 'review-1',
        'card_id': 'card-keep',
        'deck_id': 'deck-keep',
        'user_id': 'default-user',
        'review_date': 'bukan-tanggal',
        'review_datetime': DateTime.now().toIso8601String(),
        'review_datetime_unix': DateTime.now().millisecondsSinceEpoch ~/ 1000,
        'score': 3,
      },
    ];
    await expectRejectedPreservingData(wrap(first));

    final Map<String, dynamic> second = await exportedData();
    second['reviews'] = <dynamic>[
      <String, dynamic>{
        'id': 'review-2',
        'card_id': 'card-keep',
        'deck_id': 'deck-keep',
        'user_id': 'default-user',
        'review_date': '2026-11-30',
        'review_datetime': DateTime.now().toIso8601String(),
        'review_datetime_unix': DateTime.now().millisecondsSinceEpoch ~/ 1000,
        'score': 3,
        'time_taken_ms': 'lama',
      },
    ];
    await expectRejectedPreservingData(wrap(second));
  });

  test('valid payload with real duration is still accepted', () async {
    final Map<String, dynamic> data = await exportedData();
    data['reviews'] = <dynamic>[
      <String, dynamic>{
        'id': 'review-ok',
        'card_id': 'card-keep',
        'deck_id': 'deck-keep',
        'user_id': 'default-user',
        'review_date': '2026-11-30',
        'review_datetime': '2026-11-30T08:00:00.000',
        'review_datetime_unix': DateTime.now().millisecondsSinceEpoch ~/ 1000,
        'score': 3,
        'time_taken_ms': 1500.5,
        'created_at': '2026-11-30T08:00:00.000',
        'updated_at': '2026-11-30T08:00:00.000',
        'created_at_unix': DateTime.now().millisecondsSinceEpoch ~/ 1000,
        'updated_at_unix': DateTime.now().millisecondsSinceEpoch ~/ 1000,
      },
    ];

    final BackupRestoreResult result = await backup.restoreFromJson(wrap(data));
    expect(result.reviews, 1);
    expect((await db.query('reviews')).single['id'], 'review-ok');
    expect((await db.query('decks')).single['id'], 'deck-keep');
  });
}
