import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/quran_memorization_store.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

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

  test(
    'blank verse ids never create orphan notes, marks, or focus rows',
    () async {
      await store.setNote('', 'catatan tanpa ayat');
      await store.setNote('   ', 'spasi');
      await store.setStatus('', QuranMemoryStatus.memorized);
      await store.setStatus('  ', QuranMemoryStatus.needsReview);
      await store.setFocused('', true);

      final QuranMemorySummary summary = await store.summary();
      expect(summary.memorized, 0);
      expect(summary.needsReview, 0);
      expect(summary.notes, 0);
      expect(summary.focused, 0);
      expect(await store.allNoteVerseIds(), isEmpty);
      expect(await store.allFocusVerseIds(), isEmpty);
      expect(await store.memorizedVerseIds(), isEmpty);
      expect(await store.needsReviewVerseIds(), isEmpty);
    },
  );

  test(
    'rapid note writes keep the last text and delete leaves no row',
    () async {
      await store.setNote('1:1', 'pertama');
      await store.setNote('1:1', 'kedua');
      expect(await store.notesFor(<String>['1:1']), <String, String>{
        '1:1': 'kedua',
      });

      await store.setNote('1:1', '   ');
      expect(await store.notesFor(<String>['1:1']), isEmpty);
      expect(await store.allNoteVerseIds(), isEmpty);
      expect((await store.summary()).notes, 0);
      expect(
        await db.query('quran_verse_notes'),
        isEmpty,
        reason:
            'catatan kosong harus menghapus baris, bukan menyimpan teks kosong',
      );
    },
  );

  test('repeated status changes always resolve to the latest value', () async {
    await store.setStatus('2:255', QuranMemoryStatus.needsReview);
    await store.setStatus('2:255', QuranMemoryStatus.memorized);
    await store.setStatus('2:255', QuranMemoryStatus.needsReview);
    await store.setStatus('2:255', QuranMemoryStatus.memorized);

    expect(await store.statusesFor(<String>['2:255']), <String, Object>{
      '2:255': QuranMemoryStatus.memorized,
    });
    expect(await store.memorizedVerseIds(), <String>['2:255']);
    expect(await store.needsReviewVerseIds(), isEmpty);
    final QuranMemorySummary summary = await store.summary();
    expect(summary.memorized, 1);
    expect(summary.needsReview, 0);

    await store.setStatus('2:255', QuranMemoryStatus.none);
    expect(await store.statusesFor(<String>['2:255']), isEmpty);
    expect(await store.memorizedVerseIds(), isEmpty);
  });

  test('focus toggles are idempotent and deletes are scoped', () async {
    await store.setFocused('1:1', true);
    await store.setFocused('1:1', true);
    await store.setFocused('1:2', true);

    expect(await store.focusVerseIds(<String>['1:1', '1:2']), <String>{
      '1:1',
      '1:2',
    });
    expect(await store.allFocusVerseIds(), <String>['1:1', '1:2']);
    expect((await store.summary()).focused, 2);

    await store.setFocused('1:1', false);
    await store.setFocused('1:1', false);
    expect(await store.allFocusVerseIds(), <String>['1:2']);
    expect(
      await db.query('quran_focus_verses'),
      hasLength(1),
      reason: 'menghapus dua kali tidak boleh menyentuh penanda ayat lain',
    );
  });

  test('bulk reads deduplicate ids and tolerate blank entries', () async {
    await store.setNote('1:1', 'satu');
    await store.setStatus('1:1', QuranMemoryStatus.memorized);
    await store.setFocused('1:1', true);

    final List<String> ids = <String>['1:1', '1:1', '', '   '];
    expect(await store.notesFor(ids), <String, String>{'1:1': 'satu'});
    expect(await store.statusesFor(ids), <String, Object>{
      '1:1': QuranMemoryStatus.memorized,
    });
    expect(await store.focusVerseIds(ids), <String>{'1:1'});
  });
}
