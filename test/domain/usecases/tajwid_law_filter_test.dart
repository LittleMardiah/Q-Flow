import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/domain/usecases/tajwid_law_filter.dart';

void main() {
  const TajwidItem ghunnah = TajwidItem(
    id: '1',
    law: 'Ghunnah',
    summary: 'Ghunnah',
    note: 'nun bertasydid',
    verseId: '1:1',
  );
  const TajwidItem ikhfa = TajwidItem(
    id: '2',
    law: 'Ikhfa',
    summary: 'Ikhfa',
    note: 'nun sukun',
    verseId: '1:2',
  );
  const TajwidItem multi = TajwidItem(
    id: '3',
    law: 'Ghunnah',
    summary: 'Ghunnah',
    note: 'dua hukum',
    verseId: '1:3',
  );
  const List<TajwidItem> items = <TajwidItem>[ghunnah, ikhfa, multi];

  List<String> lawsFor(TajwidItem item) {
    return switch (item.verseId) {
      '1:3' => <String>['Ghunnah', 'Ikhfa'],
      _ => <String>[item.law],
    };
  }

  test('empty filter keeps every item in its original order', () {
    final List<TajwidItem> result = filterTajwidItemsByLaw(
      items: items,
      law: '   ',
      lawsFor: lawsFor,
    );
    expect(result, items);
  });

  test('filter includes primary and secondary law matches', () {
    final List<TajwidItem> result = filterTajwidItemsByLaw(
      items: items,
      law: 'Ikhfa',
      lawsFor: lawsFor,
    );
    expect(result.map((TajwidItem item) => item.verseId), <String>[
      '1:2',
      '1:3',
    ]);
  });

  test('unknown filter returns an empty list without throwing', () {
    final List<TajwidItem> result = filterTajwidItemsByLaw(
      items: items,
      law: 'Hukum Tidak Ada',
      lawsFor: lawsFor,
    );
    expect(result, isEmpty);
  });
}
