import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/corpus/tajwid_catalog.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/domain/services/vocabulary_quiz.dart';
import 'package:q_flow/domain/usecases/tajwid_quiz_builder.dart';

VocabularyItem _item(
  String id,
  String word, {
  String category = 'Ibadah',
  String root = 'ك ل م',
}) {
  return VocabularyItem(
    id: id,
    word: word,
    arabic: 'كَلِمَة$id',
    category: category,
    exampleArabic: 'هَذِهِ كَلِمَة$id',
    exampleTranslation: 'Ini adalah $word.',
    root: root,
  );
}

/// Putaran 60 — transisi kuis pada kondisi batas: kandidat/filter terbatas,
/// penekanan berulang, dan permintaan ulang tanpa jawaban salah.
void main() {
  final Set<String> catalogVerseIds = TajwidCatalog.items
      .map((TajwidItem item) => item.verseId)
      .toSet();

  group('TajwidQuizBuilder batas kandidat', () {
    test('limit besar dijepit ke delapan soal', () {
      expect(
        TajwidQuizBuilder.build(
          items: TajwidCatalog.items,
          availableVerseIds: catalogVerseIds,
          limit: 50,
        ),
        hasLength(TajwidQuizBuilder.maxQuestions),
      );
    });

    test('label hukum ber-spasi/dobel dinormalisasi tanpa opsi duplikat', () {
      final List<String> noisyLaws = <String>[
        for (final String law in TajwidCatalog.supportedLaws) ...<String>[
          ' $law ',
          law,
        ],
      ];
      final List<TajwidQuizQuestion> questions = TajwidQuizBuilder.build(
        items: TajwidCatalog.items,
        availableVerseIds: catalogVerseIds,
        laws: noisyLaws,
      );

      expect(questions, isNotEmpty);
      for (final TajwidQuizQuestion question in questions) {
        expect(question.options, hasLength(4));
        expect(question.options.toSet(), hasLength(4));
        expect(question.options, contains(question.law));
        expect(question.law, question.law.trim());
        expect(TajwidCatalog.lawsForVerse(question.verseId), <String>[
          question.law,
        ]);
      }
    });

    test(
      'kurang dari empat hukum unik setelah trim menghasilkan kuis kosong',
      () {
        expect(
          TajwidQuizBuilder.build(
            items: TajwidCatalog.items,
            availableVerseIds: catalogVerseIds,
            laws: const <String>['Mad', ' Mad ', 'Idgham', 'Ikhfa', '   '],
          ),
          isEmpty,
        );
      },
    );

    test('item dengan verseId kosong tidak pernah menjadi soal', () {
      final List<TajwidItem> items = <TajwidItem>[
        ...TajwidCatalog.items,
        const TajwidItem(
          id: 'tajwid-rusak',
          verseId: '   ',
          law: 'Mad Thabi’i',
          summary: 'Contoh rusak',
          note: 'tidak boleh dipakai',
        ),
      ];
      final List<TajwidQuizQuestion> questions = TajwidQuizBuilder.build(
        items: items,
        availableVerseIds: <String>{...catalogVerseIds, '   '},
        limit: 8,
      );

      expect(
        questions.every(
          (TajwidQuizQuestion question) => question.verseId.trim().isNotEmpty,
        ),
        isTrue,
      );
    });
  });

  group('VocabularyQuizSession transisi cepat', () {
    late List<VocabularyItem> pool;
    late VocabularyQuizSession session;

    setUp(() {
      pool = <VocabularyItem>[
        for (int i = 1; i <= 6; i++)
          _item(
            'kata-$i',
            'Kata $i',
            category: i.isEven ? 'Ibadah' : 'Waktu',
            root: <String>[
              'ك ت ب',
              'ع ل م',
              'ق ر أ',
              'س م ع',
              'ن ص ر',
              'ج ع ل',
            ][i - 1],
          ),
      ];
      session = VocabularyQuizSession.build(
        targets: pool,
        pool: pool,
        seed: 17,
      );
    });

    test('jawaban ganda dan indeks di luar rentang diabaikan', () {
      final VocabularyQuizQuestion question = session.current;
      final int wrongIndex = question.options.indexWhere(
        (VocabularyItem item) => !question.isCorrectSelection(item),
      );
      expect(session.answer(-1), isNull);
      expect(session.answer(question.options.length), isNull);

      expect(session.answer(wrongIndex), isNotNull);
      expect(
        session.answer(wrongIndex),
        isNull,
        reason: 'tidak ada skor ganda',
      );
      expect(session.answeredCount, 1);
      expect(session.missed, hasLength(1));

      // next() dua kali hanya maju satu soal.
      session.next();
      session.next();
      expect(session.index, 1);
      expect(
        session.hasAnsweredCurrent,
        isFalse,
        reason: 'next() berulang tidak melompati soal yang belum dijawab',
      );
    });

    test('next sebelum menjawab tidak memajukan soal', () {
      session.next();
      expect(session.index, 0);
      expect(session.hasAnsweredCurrent, isFalse);
    });

    test('sesi tanpa jawaban salah menolak retry tanpa melempar dari UI', () {
      for (int i = 0; i < session.total; i++) {
        final VocabularyQuizQuestion question = session.current;
        final int correctIndex = question.options.indexWhere(
          (VocabularyItem item) => question.isCorrectSelection(item),
        );
        expect(session.answer(correctIndex), isNotNull);
        session.next();
      }

      expect(session.isFinished, isTrue);
      expect(session.missed, isEmpty);
      expect(session.canRestartMissed, isFalse);
      expect(session.tryRestartMissed(), isNull);
      expect(session.restartMissed, throwsArgumentError);
      expect(session.total, 6);
    });

    test('retry hanya berisi kata salah dan deterministik', () {
      // Jawab salah pada soal pertama, benar sisanya.
      final VocabularyQuizQuestion first = session.current;
      final int wrongIndex = first.options.indexWhere(
        (VocabularyItem item) => !first.isCorrectSelection(item),
      );
      session.answer(wrongIndex);
      session.next();
      while (!session.isFinished) {
        final VocabularyQuizQuestion question = session.current;
        final int correctIndex = question.options.indexWhere(
          (VocabularyItem item) => question.isCorrectSelection(item),
        );
        session.answer(correctIndex);
        session.next();
      }

      expect(session.missed, hasLength(1));
      expect(session.canRestartMissed, isTrue);
      final VocabularyQuizSession? a = session.tryRestartMissed();
      final VocabularyQuizSession? b = session.tryRestartMissed();

      expect(a, isNotNull);
      expect(b, isNotNull);
      expect(a!.total, 1);
      expect(a.questions.first.target.id, session.missed.single.id);
      expect(
        b!.questions.first.options.map((VocabularyItem item) => item.id),
        a.questions.first.options.map((VocabularyItem item) => item.id),
        reason: 'retry memakai seed yang sama sehingga opsi tidak berubah',
      );
      expect(a.questions.first.options, hasLength(4));
    });
  });
}
