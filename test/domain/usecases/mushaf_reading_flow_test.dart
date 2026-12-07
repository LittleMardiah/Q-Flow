import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/presentation/pages/quran_mushaf_page.dart';

/// Unit test Putaran 84 — logika urutan murottal (lanjut ayat -> ayat 1 surah
/// berikutnya) dan perkiraan offset gulir Center Focus.
void main() {
  group('nextMushafTarget', () {
    test('ayat tengah surah lanjut ke ayat berikutnya di surah yang sama', () {
      expect(
        nextMushafTarget(surah: 1, ayah: 2, lastAyah: 7),
        const MushafAdvanceTarget(1, 3),
      );
      expect(
        nextMushafTarget(surah: 2, ayah: 100, lastAyah: 286),
        const MushafAdvanceTarget(2, 101),
      );
    });

    test(
      'ayat terakhir surah lanjut ke ayat 1 surah berikutnya (bukan berhenti)',
      () {
        expect(
          nextMushafTarget(surah: 1, ayah: 7, lastAyah: 7),
          const MushafAdvanceTarget(2, 1),
        );
        expect(
          nextMushafTarget(surah: 113, ayah: 5, lastAyah: 5),
          const MushafAdvanceTarget(114, 1),
        );
      },
    );

    test('ayat terakhir surah 114 mengembalikan null (batas aman)', () {
      expect(nextMushafTarget(surah: 114, ayah: 6, lastAyah: 6), isNull);
    });

    test('surah 114 yang belum di ayat terakhir tetap maju satu ayat', () {
      expect(
        nextMushafTarget(surah: 114, ayah: 4, lastAyah: 6),
        const MushafAdvanceTarget(114, 5),
      );
    });
  });

  group('estimatedVerseScrollOffset', () {
    test('memberi offset proporsional untuk ayat yang belum dibangun', () {
      expect(
        estimatedVerseScrollOffset(
          index: 0,
          itemCount: 286,
          maxScrollExtent: 11400,
        ),
        0,
      );
      expect(
        estimatedVerseScrollOffset(
          index: 285,
          itemCount: 286,
          maxScrollExtent: 11400,
        ),
        11400,
      );
      expect(
        estimatedVerseScrollOffset(
          index: 142,
          itemCount: 286,
          maxScrollExtent: 11400,
        ),
        closeTo(5680, 0.01),
      );
    });

    test('daftar kosong/tidak dapat digulir jatuh ke offset 0', () {
      expect(
        estimatedVerseScrollOffset(
          index: 5,
          itemCount: 1,
          maxScrollExtent: 200,
        ),
        0,
      );
      expect(
        estimatedVerseScrollOffset(index: 5, itemCount: 10, maxScrollExtent: 0),
        0,
      );
    });
  });
}
