import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/quran_corpus_repository.dart';

/// Konsistensi pencarian rujukan `surah:ayah` antara korpus sampel (fallback)
/// dan korpus penuh: kueri yang sama tidak boleh berubah arti hanya karena
/// aset korpus penuh belum termuat.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late QuranCorpusRepository repository;

  setUp(() {
    repository = QuranCorpusRepository(db: null);
  });

  test('sample corpus resolves a normalized 1:1 reference', () async {
    for (final String query in <String>['1:1', ' 1 : 1 ', '  1:1  ']) {
      final QuranSearchPage page = await repository.searchPage(query);
      expect(page.total, 1, reason: 'kueri "$query"');
      expect(page.verses.single.audioKey, '1:1');
      expect(page.page, 1);
      expect(page.pageCount, 1);
    }
  });

  test('sample corpus keeps out-of-scope and blank queries empty', () async {
    for (final String query in <String>['114:6', '999:1', '1:0', '   ']) {
      final QuranSearchPage page = await repository.searchPage(query);
      expect(page.total, 0, reason: 'kueri "$query"');
      expect(page.verses, isEmpty);
      expect(page.page, 1);
      expect(page.pageCount, 1);
    }
  });

  test('reference query still respects pagination bounds', () async {
    final QuranSearchPage page = await repository.searchPage(
      '1:1',
      page: 9,
      pageSize: 6,
    );
    expect(page.total, 1);
    expect(page.page, 1, reason: 'halaman di luar batas dikembalikan ke 1');
    expect(page.verses.single.audioKey, '1:1');

    final QuranSearchPage zeroSize = await repository.searchPage(
      '1:1',
      pageSize: 0,
    );
    expect(zeroSize.pageSize, 1);
    expect(zeroSize.verses.single.audioKey, '1:1');
  });
}
