import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/backup_repository_impl.dart';
import 'package:q_flow/data/repositories/study_repository_impl.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../widget/db_test_utils.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Database db;
  late BackupRepositoryImpl backup;
  late StudyRepositoryImpl repo;

  setUp(() async {
    db = await openTestDatabase();
    backup = BackupRepositoryImpl(db);
    repo = StudyRepositoryImpl(db);
    await insertDeck(db, id: 'deck-keep', name: 'Keep', totalCards: 0);
    await repo.recordSession(
      kind: 'quran',
      contentKey: '1:1',
      title: 'Al-Fatihah : 1',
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
    final List<Map<String, Object?>> sessions = await db.query(
      'study_sessions',
    );
    expect(sessions.single['title'], 'Al-Fatihah : 1');
    expect(await repo.getRecentSessions(limit: 5), hasLength(1));
  }

  test(
    'session without kind is rejected before touching active data',
    () async {
      final Map<String, dynamic> data = await exportedData();
      final Map<String, dynamic> session = Map<String, dynamic>.from(
        (data['study_sessions'] as List<dynamic>).single
            as Map<String, dynamic>,
      );
      session.remove('kind');
      data['study_sessions'] = <dynamic>[session];

      await expectRejectedPreservingData(
        jsonEncode(<String, dynamic>{
          'app': 'Q-Flow',
          'format': BackupRepositoryImpl.formatName,
          'version': BackupRepositoryImpl.formatVersion,
          'data': data,
        }),
      );
    },
  );

  test('session with corrupt created_at cannot poison history reads', () async {
    final Map<String, dynamic> data = await exportedData();
    final Map<String, dynamic> session = Map<String, dynamic>.from(
      (data['study_sessions'] as List<dynamic>).single as Map<String, dynamic>,
    );
    session['created_at'] = 'bukan-tanggal';
    data['study_sessions'] = <dynamic>[session];

    await expectRejectedPreservingData(
      jsonEncode(<String, dynamic>{
        'app': 'Q-Flow',
        'format': BackupRepositoryImpl.formatName,
        'version': BackupRepositoryImpl.formatVersion,
        'data': data,
      }),
    );
  });

  test('session with wrong optional field type is rejected', () async {
    final Map<String, dynamic> data = await exportedData();
    final Map<String, dynamic> session = Map<String, dynamic>.from(
      (data['study_sessions'] as List<dynamic>).single as Map<String, dynamic>,
    );
    session['juz'] = 'satu';
    data['study_sessions'] = <dynamic>[session];

    await expectRejectedPreservingData(
      jsonEncode(<String, dynamic>{
        'app': 'Q-Flow',
        'format': BackupRepositoryImpl.formatName,
        'version': BackupRepositoryImpl.formatVersion,
        'data': data,
      }),
    );
  });

  test(
    'study deck with corrupt timestamp is rejected and deck stays readable',
    () async {
      await db.insert('study_decks', <String, Object?>{
        'id': 'deck-murojaah',
        'user_id': 'default-user',
        'name': 'Murojaah',
        'verse_id': '1:1',
        'created_at': DateTime(2026, 11, 28).toIso8601String(),
        'created_at_unix': 1764288000,
      });
      final Map<String, dynamic> data = await exportedData();
      final Map<String, dynamic> deck = Map<String, dynamic>.from(
        (data['study_decks'] as List<dynamic>).single as Map<String, dynamic>,
      );
      deck['created_at'] = 'rusak';
      data['study_decks'] = <dynamic>[deck];

      await expectLater(
        backup.restoreFromJson(
          jsonEncode(<String, dynamic>{
            'app': 'Q-Flow',
            'format': BackupRepositoryImpl.formatName,
            'version': BackupRepositoryImpl.formatVersion,
            'data': data,
          }),
        ),
        throwsA(isA<BackupValidationException>()),
      );
      final List<StudyDeckEntry> decks = await repo.getDecks();
      expect(decks.single.id, 'deck-murojaah');
    },
  );
}
