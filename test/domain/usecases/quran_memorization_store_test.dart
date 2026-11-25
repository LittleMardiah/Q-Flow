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
    final List<Map<String, Object?>> focusTables = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type='table' AND name=?",
      <Object?>[QuranMemorizationStore.focusTableName],
    );
    expect(focusTables, hasLength(1));
  });

  test('focus flags are additive, scoped, and included in summary', () async {
    await store.setFocused('1:1', true);
    await store.setFocused('1:2', true);
    await store.setFocused('1:1', true);

    expect(await store.focusVerseIds(<String>['1:1', '1:2', '1:3']), <String>{
      '1:1',
      '1:2',
    });
    expect(await store.allFocusVerseIds(), <String>['1:1', '1:2']);
    expect((await store.summary()).focused, 2);
    expect((await store.summary()).isEmpty, isFalse);

    await store.setFocused('1:1', false);
    expect(await store.focusVerseIds(<String>['1:1', '1:2']), <String>{'1:2'});
    expect(await store.allFocusVerseIds(), <String>['1:2']);
    expect((await store.summary()).focused, 1);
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

  test('notes roundtrip, trim, and empty text deletes them', () async {
    await store.setNote('2:1', '  perlu latihan mad  ');
    await store.setNote('2:2', 'ulang wasal');
    expect(
      await store.notesFor(<String>['2:1', '2:2', '2:3']),
      <String, String>{'2:1': 'perlu latihan mad', '2:2': 'ulang wasal'},
    );

    await store.setNote('2:1', '   ');
    expect(await store.notesFor(<String>['2:1', '2:2']), <String, String>{
      '2:2': 'ulang wasal',
    });
  });

  test(
    'summary counts marks and notes, latest mark points to last update',
    () async {
      expect((await store.summary()).isEmpty, isTrue);
      await store.setStatus('1:1', QuranMemoryStatus.memorized);
      await store.setStatus('1:2', QuranMemoryStatus.needsReview);
      await store.setStatus('1:3', QuranMemoryStatus.needsReview);
      await store.setNote('1:2', 'catatan');

      final QuranMemorySummary summary = await store.summary();
      expect(summary.memorized, 1);
      expect(summary.needsReview, 2);
      expect(summary.marked, 3);
      expect(summary.notes, 1);
      expect(summary.isEmpty, isFalse);

      final QuranMemoryMark? latest = await store.latestMark();
      expect(latest, isNotNull);
      expect(latest!.verseId, '1:3');
      expect(latest.status, QuranMemoryStatus.needsReview);
    },
  );

  test('needs-review ids are global and exclude memorized marks', () async {
    await store.setStatus('1:1', QuranMemoryStatus.needsReview);
    await store.setStatus('1:2', QuranMemoryStatus.memorized);
    await store.setStatus('2:255', QuranMemoryStatus.needsReview);
    await store.setStatus('114:6', QuranMemoryStatus.needsReview);

    expect(
      await store.needsReviewVerseIds(),
      unorderedEquals(<String>['1:1', '114:6', '2:255']),
    );
    expect(
      await const QuranMemorizationStore(null).needsReviewVerseIds(),
      isEmpty,
    );
  });

  test('memorized ids are global and exclude review marks', () async {
    await store.setStatus('2:255', QuranMemoryStatus.memorized);
    await store.setStatus('1:1', QuranMemoryStatus.memorized);
    await store.setStatus('1:2', QuranMemoryStatus.needsReview);

    expect(await store.memorizedVerseIds(), <String>[
      '1:1',
      '2:255',
    ], reason: 'hanya status terhafal, terurut id stabil');
    expect(
      await const QuranMemorizationStore(null).memorizedVerseIds(),
      isEmpty,
    );
  });

  test(
    'notes table is additive and unavailable store is a safe no-op',
    () async {
      await store.notesFor(<String>['1:1']);
      final List<Map<String, Object?>> tables = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type='table' AND name=?",
        <Object?>[QuranMemorizationStore.notesTableName],
      );
      expect(tables, hasLength(1));

      const QuranMemorizationStore offline = QuranMemorizationStore(null);
      expect(offline.isAvailable, isFalse);
      await offline.setStatus('1:1', QuranMemoryStatus.memorized);
      await offline.setNote('1:1', 'x');
      await offline.setFocused('1:1', true);
      expect(await offline.statusesFor(<String>['1:1']), isEmpty);
      expect(await offline.notesFor(<String>['1:1']), isEmpty);
      expect(await offline.focusVerseIds(<String>['1:1']), isEmpty);
      expect(await offline.allFocusVerseIds(), isEmpty);
      expect(await offline.memorizedVerseIds(), isEmpty);
      expect(await offline.countNeedingReview(<String>['1:1']), 0);
      expect(await offline.latestMark(), isNull);
      expect((await offline.summary()).isEmpty, isTrue);
    },
  );
}
