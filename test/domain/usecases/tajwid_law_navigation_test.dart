import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/domain/usecases/tajwid_law_navigation.dart';

void main() {
  group('TajwidLawNavigation', () {
    test('moves within bounds and reports disabled edges', () {
      const TajwidLawNavigation first = TajwidLawNavigation(index: 0, total: 3);
      expect(first.isActive, isTrue);
      expect(first.canPrevious, isFalse);
      expect(first.canNext, isTrue);
      expect(first.nextIndex, 1);
      expect(first.previousIndex, isNull);
      expect(first.positionLabel, 'Ayat 1 / 3');

      const TajwidLawNavigation last = TajwidLawNavigation(index: 2, total: 3);
      expect(last.canNext, isFalse);
      expect(last.canPrevious, isTrue);
      expect(last.previousIndex, 1);
      expect(last.nextIndex, isNull);
      expect(last.positionLabel, 'Ayat 3 / 3');
    });

    test('single match is not navigable', () {
      const TajwidLawNavigation single = TajwidLawNavigation(
        index: 0,
        total: 1,
      );
      expect(single.isActive, isFalse);
      expect(single.canNext, isFalse);
      expect(single.canPrevious, isFalse);
      expect(single.target(1), isNull);
    });

    test('empty list and out-of-range index clamp safely', () {
      const TajwidLawNavigation empty = TajwidLawNavigation(index: 4, total: 0);
      expect(empty.safeIndex, 0);
      expect(empty.isActive, isFalse);
      expect(empty.positionLabel, 'Tidak ada ayat');
      expect(empty.target(-1), isNull);

      const TajwidLawNavigation overflow = TajwidLawNavigation(
        index: 9,
        total: 4,
      );
      expect(overflow.safeIndex, 3);
      expect(overflow.canNext, isFalse);
      expect(overflow.canPrevious, isTrue);
      expect(overflow.positionLabel, 'Ayat 4 / 4');
    });
  });
}
