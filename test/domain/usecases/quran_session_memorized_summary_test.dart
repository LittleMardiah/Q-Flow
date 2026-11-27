import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/quran_memorization_store.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/domain/usecases/quran_session_memorized_summary.dart';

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
  group('QuranSessionMemorizedSummary', () {
    test('counts only memorized verses inside the active session', () {
      final QuranSessionMemorizedSummary summary =
          QuranSessionMemorizedSummary.fromVerses(
            verses: <QuranVerse>[_verse('1:1'), _verse('1:2'), _verse('1:3')],
            marks: const <String, QuranMemoryStatus>{
              '1:1': QuranMemoryStatus.memorized,
              '1:2': QuranMemoryStatus.memorized,
              '1:3': QuranMemoryStatus.needsReview,
              '2:255': QuranMemoryStatus.memorized,
            },
          );

      expect(summary.memorized, 2);
      expect(summary.total, 3);
      expect(summary.isEmpty, isFalse);
      expect(summary.label, '2 terhafal');
      expect(
        summary.detailLabel,
        '2 dari 3 ayat pada sesi ini sudah terhafal.',
      );
    });

    test('deduplicates ids and handles an empty memorized state', () {
      final QuranSessionMemorizedSummary summary =
          QuranSessionMemorizedSummary.fromVerses(
            verses: <QuranVerse>[_verse('1:1'), _verse('1:1')],
            marks: const <String, QuranMemoryStatus>{
              '1:1': QuranMemoryStatus.needsReview,
            },
          );

      expect(summary.memorized, 0);
      expect(summary.total, 1);
      expect(summary.isEmpty, isTrue);
      expect(summary.label, '0 terhafal');
      expect(summary.detailLabel, 'Belum ada ayat terhafal pada sesi ini.');
    });
  });
}
