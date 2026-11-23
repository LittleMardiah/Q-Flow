import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/corpus/tajwid_catalog.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/domain/usecases/tajwid_quiz_builder.dart';

void main() {
  final Set<String> catalogVerseIds = TajwidCatalog.items
      .map((TajwidItem item) => item.verseId)
      .toSet();

  test('builds at most eight deterministic single-law questions', () {
    final List<TajwidQuizQuestion> first = TajwidQuizBuilder.build(
      items: TajwidCatalog.items,
      availableVerseIds: catalogVerseIds,
    );
    final List<TajwidQuizQuestion> second = TajwidQuizBuilder.build(
      items: TajwidCatalog.items,
      availableVerseIds: catalogVerseIds,
    );

    expect(first, hasLength(TajwidQuizBuilder.maxQuestions));
    expect(
      first.map((TajwidQuizQuestion question) => question.verseId).toSet(),
      hasLength(first.length),
      reason: 'satu ayat hanya muncul satu kali',
    );
    expect(
      first.map((TajwidQuizQuestion question) => question.verseId).toList(),
      second.map((TajwidQuizQuestion question) => question.verseId).toList(),
    );
    for (int i = 0; i < first.length; i++) {
      expect(first[i].options, second[i].options);
    }
  });

  test('each question has four unique laws from the supported catalog', () {
    final List<TajwidQuizQuestion> questions = TajwidQuizBuilder.build(
      items: TajwidCatalog.items,
      availableVerseIds: catalogVerseIds,
    );

    for (final TajwidQuizQuestion question in questions) {
      expect(question.options, hasLength(4));
      expect(question.options.toSet(), hasLength(4));
      expect(question.options, contains(question.law));
      expect(
        question.options.every(TajwidCatalog.supportedLaws.contains),
        isTrue,
      );
      expect(TajwidCatalog.lawsForVerse(question.verseId), <String>[
        question.law,
      ]);
      expect(question.summary.trim(), isNotEmpty);
      expect(question.readingTip, isNotNull);
    }
  });

  test('excludes unavailable verses and verses with multiple laws', () {
    final List<TajwidQuizQuestion> unavailable = TajwidQuizBuilder.build(
      items: TajwidCatalog.items,
      availableVerseIds: const <String>{},
    );
    expect(unavailable, isEmpty);

    final List<TajwidItem> multiLawItems = TajwidCatalog.items
        .where((TajwidItem item) => item.verseId == '2:3')
        .toList();
    expect(multiLawItems, isNotEmpty);
    expect(TajwidCatalog.lawsForVerse('2:3').length, greaterThan(1));

    final List<TajwidQuizQuestion> multiLaw = TajwidQuizBuilder.build(
      items: multiLawItems,
      availableVerseIds: const <String>{'2:3'},
    );
    expect(multiLaw, isEmpty);
  });

  test('respects limit and rejects a non-positive limit', () {
    expect(
      TajwidQuizBuilder.build(
        items: TajwidCatalog.items,
        availableVerseIds: catalogVerseIds,
        limit: 3,
      ),
      hasLength(3),
    );
    expect(
      () => TajwidQuizBuilder.build(
        items: TajwidCatalog.items,
        availableVerseIds: catalogVerseIds,
        limit: 0,
      ),
      throwsArgumentError,
    );
  });
}
