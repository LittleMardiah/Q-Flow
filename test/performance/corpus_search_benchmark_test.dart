import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/quran_corpus_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../widget/db_test_utils.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'full-corpus search p95 stays bounded and pagination is stable',
    () async {
      final Database db = await openTestDatabase();
      final QuranCorpusRepository repo = QuranCorpusRepository(db: db);
      await repo.initialize();
      expect(repo.hasFullCorpus, isTrue);

      final List<double> samples = <double>[];
      for (int i = 0; i < 7; i++) {
        final Stopwatch sw = Stopwatch()..start();
        final QuranSearchPage page = await repo.searchPage(
          'Allah',
          page: i + 1,
          pageSize: 6,
        );
        sw.stop();
        samples.add(sw.elapsedMicroseconds / 1000);
        expect(page.total, greaterThan(100));
        expect(page.verses, hasLength(6));
        expect(page.page, i + 1);
      }

      samples.sort();
      final double p95 = samples[(0.95 * (samples.length - 1)).floor()];
      final double max = samples.last;
      debugPrint(
        'Corpus search benchmark: n=7 pages, p95=${p95.toStringAsFixed(2)}ms, '
        'max=${max.toStringAsFixed(2)}ms (target p95 < 500ms on host)',
      );
      expect(p95, lessThan(500.0));

      final QuranSearchPage arabic = await repo.searchPage(
        'ٱلرَّحۡمَٰن',
        pageSize: 20,
      );
      expect(arabic.total, greaterThan(0));
      expect(arabic.verses, isNotEmpty);
      expect(arabic.pageCount, greaterThanOrEqualTo(1));

      await db.close();
    },
  );
}
