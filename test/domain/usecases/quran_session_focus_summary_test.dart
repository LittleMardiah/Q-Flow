import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/domain/usecases/quran_session_focus_summary.dart';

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
  group('QuranSessionFocusSummary', () {
    test('counts only focused verses inside the active session', () {
      final QuranSessionFocusSummary summary =
          QuranSessionFocusSummary.fromVerses(
            verses: <QuranVerse>[_verse('1:1'), _verse('1:2'), _verse('1:3')],
            focusedIds: <String>{'1:2', '2:255'},
          );

      expect(summary.focused, 1);
      expect(summary.total, 3);
      expect(summary.isEmpty, isFalse);
      expect(summary.label, '1 ayat fokus');
      expect(
        summary.detailLabel,
        '1 dari 3 ayat pada sesi ini bertanda fokus.',
      );
    });

    test('deduplicates verse ids and reports an empty focus state', () {
      final QuranSessionFocusSummary summary =
          QuranSessionFocusSummary.fromVerses(
            verses: <QuranVerse>[_verse('1:1'), _verse('1:1')],
            focusedIds: const <String>{'1:2'},
          );

      expect(summary.focused, 0);
      expect(summary.total, 1);
      expect(summary.isEmpty, isTrue);
      expect(summary.label, '0 ayat fokus');
      expect(
        summary.detailLabel,
        'Belum ada ayat bertanda fokus pada sesi ini.',
      );
    });
  });
}
