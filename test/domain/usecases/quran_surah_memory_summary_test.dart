import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/quran_memorization_store.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/domain/usecases/quran_surah_memory_summary.dart';

QuranVerse verse(String id, {int ayah = 1}) {
  return QuranVerse(
    id: id,
    juz: 1,
    surah: 'Al-Fatihah',
    ayah: ayah,
    arabic: 'بِسْمِ اللَّهِ',
    translation: 'Dengan nama Allah',
  );
}

void main() {
  group('QuranSurahMemorySummary', () {
    test('counts status and independent focus markers per unique verse', () {
      final List<QuranVerse> verses = <QuranVerse>[
        verse('1:1', ayah: 1),
        verse('1:2', ayah: 2),
        verse('1:3', ayah: 3),
        verse('1:4', ayah: 4),
        verse('1:1', ayah: 1),
      ];
      final QuranSurahMemorySummary summary = QuranSurahMemorySummary.from(
        surah: 'Al-Fatihah',
        verses: verses,
        marks: <String, QuranMemoryStatus>{
          '1:1': QuranMemoryStatus.memorized,
          '1:2': QuranMemoryStatus.memorized,
          '1:3': QuranMemoryStatus.needsReview,
        },
        focusedIds: <String>{'1:1', '1:3', '9:1'},
      );

      expect(summary.total, 4);
      expect(summary.memorized, 2);
      expect(summary.needsReview, 1);
      expect(summary.focused, 2, reason: 'fokus di luar surah diabaikan');
      expect(summary.rated, 3);
      expect(summary.unrated, 1);
      expect(summary.isEmpty, isFalse);
      expect(summary.hasPriority, isTrue);
      expect(summary.memorizedRatio, 0.5);
      expect(summary.headline, 'Al-Fatihah · 4 ayat');
      expect(summary.summaryLabel, '2 terhafal · 1 perlu diulang · 2 fokus');
    });

    test('counts saved notes for unique verses in the active surah', () {
      final List<QuranVerse> verses = <QuranVerse>[
        verse('1:1', ayah: 1),
        verse('1:2', ayah: 2),
        verse('1:1', ayah: 1),
      ];
      final QuranSurahMemorySummary summary = QuranSurahMemorySummary.from(
        surah: 'Al-Fatihah',
        verses: verses,
        notes: <String, String>{
          '1:1': 'perhatikan mad',
          '1:2': '  ',
          '9:1': 'di luar surah',
        },
      );

      expect(summary.notes, 1);
      expect(summary.isEmpty, isFalse);
      expect(summary.notesLabel, '1 ayat memiliki catatan tersimpan');
      expect(
        summary.planningHint,
        'Belum ada status baru; 1 catatan tersimpan siap ditinjau.',
      );
    });

    test('an empty surah reports zero counts without negative values', () {
      final QuranSurahMemorySummary summary = QuranSurahMemorySummary.from(
        surah: 'Al-Fatihah',
        verses: const <QuranVerse>[],
      );

      expect(summary.total, 0);
      expect(summary.unrated, 0);
      expect(summary.memorizedRatio, 0);
      expect(summary.isEmpty, isTrue);
      expect(summary.hasPriority, isFalse);
      expect(
        summary.planningHint,
        'Pilih surah untuk melihat ringkasan hafalan.',
      );
    });

    test(
      'memorized quick selection keeps unique verses in ascending order',
      () {
        final List<QuranVerse> verses = <QuranVerse>[
          verse('1:3', ayah: 3),
          verse('1:2', ayah: 2),
          verse('1:1', ayah: 1),
          verse('1:2', ayah: 2),
          verse('1:4', ayah: 4),
        ];
        final List<QuranVerse> selected = selectMemorizedSurahVerses(
          verses: verses,
          marks: <String, QuranMemoryStatus>{
            '1:3': QuranMemoryStatus.memorized,
            '1:2': QuranMemoryStatus.memorized,
            '1:1': QuranMemoryStatus.memorized,
            '1:4': QuranMemoryStatus.needsReview,
          },
        );

        expect(selected.map((QuranVerse item) => item.id), <String>[
          '1:1',
          '1:2',
          '1:3',
        ]);
        expect(selected.map((QuranVerse item) => item.ayah), <int>[1, 2, 3]);
        expect(selected, hasLength(3));
        expect(
          selectMemorizedSurahVerses(
            verses: verses,
            marks: const <String, QuranMemoryStatus>{},
          ),
          isEmpty,
        );
      },
    );

    test('planning hint prioritises review, then focus, then unrated', () {
      expect(
        const QuranSurahMemorySummary(
          surah: 'Al-Fatihah',
          total: 7,
          memorized: 2,
          needsReview: 3,
          focused: 1,
        ).planningHint,
        'Mulai dari 3 ayat perlu diulang, lalu 1 ayat fokus.',
      );
      expect(
        const QuranSurahMemorySummary(
          surah: 'Al-Fatihah',
          total: 7,
          memorized: 2,
          focused: 2,
        ).planningHint,
        'Belum ada status perlu diulang; murojaah 2 ayat fokus.',
      );
      expect(
        const QuranSurahMemorySummary(
          surah: 'Al-Fatihah',
          total: 7,
          memorized: 2,
        ).planningHint,
        'Semua status tersimpan aman; lanjutkan ayat yang belum dinilai '
        '(5 ayat).',
      );
      expect(
        const QuranSurahMemorySummary(
          surah: 'Al-Fatihah',
          total: 7,
        ).planningHint,
        'Belum ada status pada surah ini. Evaluasi sesi akan mengisi '
        'ringkasan.',
      );
    });
  });
}
