import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/corpus/tajwid_browse_index.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';

void main() {
  test('Tajwid browse index groups 6.220 items by juz and surah', () {
    const int itemCount = 6220;
    final List<TajwidItem> items = <TajwidItem>[];
    final Map<String, QuranVerse> verses = <String, QuranVerse>{};
    for (int i = 0; i < itemCount; i++) {
      final int juz = (i % 30) + 1;
      final int surahNumber = (i % 114) + 1;
      final int ayah = (i ~/ 114) + 1;
      final String id = '$surahNumber:$ayah';
      final String surah = 'Surah $surahNumber';
      items.add(
        TajwidItem(
          id: 'tajwid-$i',
          law: 'Ghunnah',
          summary: 'ringkas',
          note: 'catatan',
          verseId: id,
        ),
      );
      verses[id] = QuranVerse(
        id: id,
        juz: juz,
        surah: surah,
        surahNumber: surahNumber,
        ayah: ayah,
        arabic: 'نص',
        translation: 'teks',
      );
    }

    final Stopwatch buildWatch = Stopwatch()..start();
    final TajwidBrowseIndex index = TajwidBrowseIndex.build(items, verses);
    buildWatch.stop();
    expect(index.juzOptions, hasLength(30));
    expect(
      index.juzOptions.fold<int>(
        0,
        (int total, int juz) => total + index.surahsForJuz(juz).length,
      ),
      greaterThan(0),
    );
    expect(
      index.juzOptions.fold<int>(
        0,
        (int total, int juz) =>
            total +
            index
                .surahsForJuz(juz)
                .fold<int>(
                  0,
                  (int sum, String surah) =>
                      sum + index.itemsFor(juz, surah).length,
                ),
      ),
      itemCount,
    );
    expect(index.itemsFor(999, 'Surah 1'), isEmpty);
    expect(index.itemsFor(1, null), isEmpty);

    final Stopwatch lookupWatch = Stopwatch()..start();
    int touched = 0;
    for (int i = 0; i < 20000; i++) {
      final int juz = (i % 30) + 1;
      final List<String> surahs = index.surahsForJuz(juz);
      if (surahs.isNotEmpty) {
        touched += index.itemsFor(juz, surahs[i % surahs.length]).length;
      }
    }
    lookupWatch.stop();
    expect(touched, greaterThan(0));
    expect(lookupWatch.elapsedMilliseconds, lessThan(500));
    debugPrint(
      'Tajwid browse index: build=${buildWatch.elapsedMilliseconds}ms, '
      '20k lookups=${lookupWatch.elapsedMilliseconds}ms',
    );
  });
}
