import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/quran_memorization_store.dart';
import 'package:sqflite/sqflite.dart';

import '../../widget/db_test_utils.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Database db;
  late QuranMemorizationStore store;

  setUp(() async {
    db = await openTestDatabase();
    store = QuranMemorizationStore(db);
  });

  tearDown(() async {
    await db.close();
  });

  test('schema is created lazily and starts empty', () async {
    expect(store.isAvailable, isTrue);
    expect(await store.statusesFor(<String>['1:1', '1:2']), isEmpty);

    final List<Map<String, Object?>> tables = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type='table' AND name=?",
      <Object?>[QuranMemorizationStore.tableName],
    );
    expect(
      tables,
      hasLength(1),
      reason: 'tabel aditif dibuat saat pertama dipakai',
    );
  });

  test('status roundtrips per verse and does not leak to others', () async {
    await store.setStatus('1:1', QuranMemoryStatus.memorized);
    await store.setStatus('1:2', QuranMemoryStatus.needsReview);

    expect(
      await store.statusesFor(<String>['1:1', '1:2', '1:3']),
      <String, Object>{
        '1:1': QuranMemoryStatus.memorized,
        '1:2': QuranMemoryStatus.needsReview,
      },
    );
    expect(await store.countNeedingReview(<String>['1:1', '1:2']), 1);
  });

  test('updating keeps one row per verse; none deletes it', () async {
    await store.setStatus('2:255', QuranMemoryStatus.needsReview);
    await store.setStatus('2:255', QuranMemoryStatus.memorized);
    expect(await store.statusesFor(<String>['2:255']), <String, Object>{
      '2:255': QuranMemoryStatus.memorized,
    });

    await store.setStatus('2:255', QuranMemoryStatus.none);
    expect(await store.statusesFor(<String>['2:255']), isEmpty);
    expect(await store.countNeedingReview(<String>['2:255']), 0);

    final int rows = Sqflite.firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM quran_memorization'),
    )!;
    expect(rows, 0);
  });

  test('chunked lookup handles long verse id lists', () async {
    const int total = 950;
    for (int i = 1; i <= total; i++) {
      await store.setStatus('$i:1', QuranMemoryStatus.needsReview);
    }
    final List<String> ids = <String>[for (int i = 1; i <= total; i++) '$i:1'];
    final Map<String, QuranMemoryStatus> marks = await store.statusesFor(ids);
    expect(marks, hasLength(total));
    expect(await store.countNeedingReview(ids), total);
  });

  test('unavailable store is a safe no-op', () async {
    const QuranMemorizationStore offline = QuranMemorizationStore(null);
    expect(offline.isAvailable, isFalse);
    await offline.setStatus('1:1', QuranMemoryStatus.memorized);
    expect(await offline.statusesFor(<String>['1:1']), isEmpty);
    expect(await offline.countNeedingReview(<String>['1:1']), 0);
  });
}
