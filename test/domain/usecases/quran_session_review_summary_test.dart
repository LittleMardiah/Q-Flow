import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/quran_memorization_store.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/domain/usecases/quran_session_review_summary.dart';

QuranVerse _verse(String id) {
  final List<String> parts = id.split(':');
  return QuranVerse(
    id: id,
    juz: 1,
    surah: 'Al-Fatihah',
    surahNumber: int.parse(parts.first),
    ayah: int.parse(parts.last),
    arabic: 'آية $id',
    translation: 'ayat $id',
  );
}

void main() {
  group('QuranSessionReviewSummary', () {
    test('counts only needs-review verses inside the active session', () {
      final QuranSessionReviewSummary summary =
          QuranSessionReviewSummary.fromVerses(
            verses: <QuranVerse>[_verse('1:1'), _verse('1:2'), _verse('1:3')],
            marks: const <String, QuranMemoryStatus>{
              '1:1': QuranMemoryStatus.memorized,
              '1:2': QuranMemoryStatus.needsReview,
              '1:3': QuranMemoryStatus.needsReview,
              '2:255': QuranMemoryStatus.needsReview,
            },
          );

      expect(summary.needsReview, 2);
      expect(summary.total, 3);
      expect(summary.isEmpty, isFalse);
      expect(summary.label, '2 perlu diulang');
      expect(summary.detailLabel, '2 dari 3 ayat pada sesi ini perlu diulang.');
    });

    test('deduplicates verse ids and handles an empty review state', () {
      final QuranSessionReviewSummary summary =
          QuranSessionReviewSummary.fromVerses(
            verses: <QuranVerse>[_verse('1:1'), _verse('1:1')],
            marks: const <String, QuranMemoryStatus>{
              '1:1': QuranMemoryStatus.memorized,
            },
          );

      expect(summary.needsReview, 0);
      expect(summary.total, 1);
      expect(summary.isEmpty, isTrue);
      expect(summary.label, '0 perlu diulang');
      expect(
        summary.detailLabel,
        'Belum ada ayat perlu diulang pada sesi ini.',
      );
    });
  });
}
