import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/study_repository_impl.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../widget/db_test_utils.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Database db;
  late StudyRepositoryImpl repo;

  setUp(() async {
    db = await openTestDatabase();
    repo = StudyRepositoryImpl(db);
    await repo.ensureSchema();
  });

  tearDown(() async {
    await db.close();
  });

  test(
    'dense same-second answers paginate and filter deterministically',
    () async {
      const int unix = 1764289000;
      final String created = DateTime.fromMillisecondsSinceEpoch(unix * 1000)
          .toIso8601String();
      final Batch batch = db.batch();
      for (int i = 0; i < 75; i++) {
        batch.insert('study_sessions', <String, Object?>{
          'id': 'dense-$i',
          'user_id': 'default-user',
          'kind': <String>['quran', 'tajwid', 'vocabulary'][i % 3],
          'content_key': 'dense:item-$i',
          'title': i == 74
              ? 'Teks panjang — ${'لَآ إِلَٰهَ ' * 80}akhir'
              : 'Sesi $i',
          'score': (i % 3) + 1,
          'created_at': created,
          'created_at_unix': unix,
        });
      }
      await batch.commit(noResult: true);

      Future<List<String>> page(int offset) async {
        final List<StudySessionEntry> rows = await repo.getSessionHistory(
          limit: 30,
          offset: offset,
        );
        return rows.map((StudySessionEntry e) => e.id).toList();
      }

      final List<String> first = await page(0);
      final List<String> second = await page(30);
      final List<String> third = await page(60);
      final List<String> all = <String>[...first, ...second, ...third];

      expect(first, hasLength(30));
      expect(second, hasLength(30));
      expect(third, hasLength(15));
      expect(all.toSet(), hasLength(75));
      expect(all.first, 'dense-74');
      expect(all.last, 'dense-0');
      expect(first.toSet().intersection(second.toSet()), isEmpty);
      expect(second.toSet().intersection(third.toSet()), isEmpty);

      // Query ulang harus memberi urutan identik (tidak bergantung timing).
      expect(await page(0), first);
      expect(await page(30), second);
      expect(await page(60), third);
      expect(
        (await repo.getSessionHistory()).first.title,
        contains('Teks panjang'),
      );
      expect(
        (await repo.getSessionHistory()).first.createdAt,
        DateTime.parse(created),
      );

      expect(
        await repo.getSessionHistory(kind: 'quran', limit: 30),
        hasLength(25),
      );
      expect(
        await repo.getSessionHistory(kind: 'tajwid', limit: 30),
        hasLength(25),
      );
      expect(
        await repo.getSessionHistory(kind: 'vocabulary', limit: 30),
        hasLength(25),
      );

      final StudyProgressStats stats = await repo.getStats();
      expect(stats.totalSessions, 75);
      expect(stats.recentSessions, hasLength(75));
      expect(stats.weakItems, hasLength(25));
    },
  );
}
