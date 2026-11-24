import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/domain/services/vocabulary_quiz.dart';
import 'package:q_flow/domain/usecases/vocabulary_quiz_hint.dart';

VocabularyItem item({String root = 'ك ت ب'}) {
  return VocabularyItem(
    id: 'v1',
    word: 'Menulis',
    arabic: 'يَكْتُبُ',
    category: 'Aktivitas',
    exampleArabic: 'يَكْتُبُ الطَّالِبُ',
    exampleTranslation: 'Siswa itu menulis',
    root: root,
  );
}

void main() {
  group('VocabularyQuizHint', () {
    test('supports only the two direction modes, never root or sentence', () {
      expect(
        VocabularyQuizHint.supportsMode(VocabularyQuizMode.wordToMeaning),
        isTrue,
      );
      expect(
        VocabularyQuizHint.supportsMode(VocabularyQuizMode.meaningToWord),
        isTrue,
      );
      expect(
        VocabularyQuizHint.supportsMode(VocabularyQuizMode.root),
        isFalse,
        reason: 'menampilkan akar pada mode akar membocorkan jawaban',
      );
      expect(
        VocabularyQuizHint.supportsMode(VocabularyQuizMode.sentenceMeaning),
        isFalse,
      );
    });

    test('lines contain root and category but never the meaning or answer', () {
      final VocabularyQuizHint hint = VocabularyQuizHint(item: item());

      expect(hint.hasRoot, isTrue);
      expect(hint.rootLabel, 'Akar kata: ك ت ب');
      expect(hint.categoryLabel, 'Kategori: Aktivitas');
      expect(hint.lines, <String>['Akar kata: ك ت ب', 'Kategori: Aktivitas']);
      expect(hint.lines.join(' '), isNot(contains('Menulis')));
    });

    test('a missing root is explicit instead of an empty hint line', () {
      final VocabularyQuizHint hint = VocabularyQuizHint(item: item(root: ' '));

      expect(hint.hasRoot, isFalse);
      expect(hint.rootLabel, 'Akar kata belum tersedia untuk kata ini.');
    });
  });
}
