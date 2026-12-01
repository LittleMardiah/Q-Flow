import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/corpus/qflow_corpus.dart';
import 'package:q_flow/data/repositories/quran_corpus_repository.dart';
import 'package:q_flow/data/repositories/quran_memorization_store.dart';
import 'package:q_flow/data/repositories/study_repository_impl.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/domain/usecases/quran_global_memorized_review.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../widget/db_test_utils.dart';

/// Putaran 66 — boundary korpus/SQLite: id ber-spasi harus menunjuk ayat yang
/// sama, dan mutasi status bertubi-tubi harus menyisakan satu kondisi akhir
/// yang konsisten dengan ringkasan Study/Home.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('lookup korpus tanpa database', () {
    test(
      'id ber-spasi menemukan ayat yang sama pada fallback sampel',
      () async {
        final QuranCorpusRepository corpus = QuranCorpusRepository();
        await corpus.initialize();
        expect(corpus.hasFullCorpus, isFalse);

        final QuranVerse verse = QFlowCorpus.verses.first;
        final QuranVerse? padded = await corpus.verseById('  ${verse.id}  ');
        expect(padded?.id, verse.id);
        expect(await corpus.verseById('   '), isNull);
        expect(
          await corpus.versesByIds(<String>[' ${verse.id} ', verse.id]),
          hasLength(1),
        );
      },
    );
  });

  group('review global', () {
    test('id ber-spasi dan duplikat tidak dihitung missing', () {
      final QuranVerse verse = QFlowCorpus.verses.first;
      final QuranGlobalMemorizedReview? review =
          QuranGlobalMemorizedReview.from(
            verseIds: <String>[' ${verse.id} ', verse.id, '   '],
            loadedVerses: <QuranVerse>[verse],
          );

      expect(review, isNotNull);
      expect(review!.verses.map((QuranVerse item) => item.id), <String>[
        verse.id,
      ]);
      expect(review.missing, 0);
    });

    test('id yang benar-benar tidak ada tetap dilaporkan missing', () {
      final QuranVerse verse = QFlowCorpus.verses.first;
      final QuranGlobalMemorizedReview? review =
          QuranGlobalMemorizedReview.from(
            verseIds: <String>[verse.id, '999:999'],
            loadedVerses: <QuranVerse>[verse],
          );

      expect(review, isNotNull);
      expect(review!.missing, 1);
    });
  });

  group('mutasi status bertubi-tubi', () {
    late Database db;
    late QuranMemorizationStore store;
    late StudyRepositoryImpl study;

    setUp(() async {
      db = await openTestDatabase();
      store = QuranMemorizationStore(db);
      study = StudyRepositoryImpl(db);
    });

    tearDown(() async {
      await db.close();
    });

    test('status/note/focus akhir konsisten dengan ringkasan', () async {
      for (int i = 0; i < 21; i++) {
        await store.setStatus(
          '1:1',
          i.isEven
              ? QuranMemoryStatus.memorized
              : QuranMemoryStatus.needsReview,
        );
      }
      await store.setNote('1:1', ' catatan akhir ');
      await store.setNote('1:2', '   ');
      for (int i = 0; i < 7; i++) {
        await store.setFocused('1:3', i.isEven);
      }
      await store.setFocused('1:3', true);

      final QuranMemorySummary summary = await store.summary();
      expect(summary.memorized, 1);
      expect(summary.needsReview, 0);
      expect(summary.notes, 1);
      expect(summary.focused, 1);
      expect(summary.marked, 1);

      expect(
        await store.statusesFor(<String>['1:1']),
        <String, QuranMemoryStatus>{'1:1': QuranMemoryStatus.memorized},
      );
      expect(await store.notesFor(<String>['1:1', '1:2']), <String, String>{
        '1:1': 'catatan akhir',
      });
      expect(await store.focusVerseIds(<String>['1:3']), <String>{'1:3'});
      expect(await store.latestMark(), isNotNull);
    });

    test(
      'skor terbaru menentukan item lemah dan total tetap all-time',
      () async {
        for (int i = 0; i < 5; i++) {
          await study.recordSession(
            kind: 'vocabulary',
            contentKey: 'kata-a',
            title: 'Kata A',
            score: 1,
          );
        }
        StudyProgressStats stats = await study.getStats();
        expect(stats.totalSessions, 5);
        expect(
          stats.weakItems.map((StudyWeakItem item) => item.contentKey),
          contains('kata-a'),
        );

        for (int i = 0; i < 3; i++) {
          await study.recordSession(
            kind: 'vocabulary',
            contentKey: 'kata-a',
            title: 'Kata A',
            score: 3,
          );
        }
        stats = await study.getStats();
        expect(stats.totalSessions, 8);
        expect(stats.veryStrong, 3);
        expect(stats.notRemembered, 5);
        expect(stats.percentOf(stats.veryStrong), 38);
        expect(
          stats.weakItems.map((StudyWeakItem item) => item.contentKey),
          isNot(contains('kata-a')),
          reason: 'evaluasi terbaru sudah kuat, bukan item lemah lagi',
        );
        expect(stats.percentOf(0), lessThanOrEqualTo(100));
      },
    );
  });
}
