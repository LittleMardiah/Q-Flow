import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/domain/usecases/quran_session_position.dart';

void main() {
  test('reports current position, label, and progress', () {
    final QuranSessionPosition first = QuranSessionPosition(index: 0, total: 4);
    expect(first.current, 1);
    expect(first.label, 'Ayat 1 / 4');
    expect(first.progress, 0.25);
    expect(first.canReturnToStart, isFalse);

    final QuranSessionPosition third = QuranSessionPosition(index: 2, total: 4);
    expect(third.current, 3);
    expect(third.label, 'Ayat 3 / 4');
    expect(third.progress, 0.75);
    expect(third.canReturnToStart, isTrue);
  });

  test('clamps stale indexes and handles an empty session safely', () {
    final QuranSessionPosition stale = QuranSessionPosition(
      index: 99,
      total: 2,
    );
    expect(stale.current, 2);
    expect(stale.label, 'Ayat 2 / 2');
    expect(stale.progress, 1);

    final QuranSessionPosition empty = QuranSessionPosition(index: 3, total: 0);
    expect(empty.current, 0);
    expect(empty.progress, 0);
    expect(empty.canReturnToStart, isFalse);
  });
}
