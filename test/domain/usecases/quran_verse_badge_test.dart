import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/quran_memorization_store.dart';
import 'package:q_flow/domain/usecases/quran_verse_badge.dart';

void main() {
  test('unrated verse without a note is explicit and unbranded', () {
    final QuranVerseBadge badge = QuranVerseBadge.from();

    expect(badge.status, QuranMemoryStatus.none);
    expect(badge.statusLabel, 'Belum dinilai');
    expect(badge.fullStatusLabel, 'Status: Belum dinilai');
    expect(badge.hasSavedStatus, isFalse);
    expect(badge.hasNote, isFalse);
    expect(badge.noteLabel, isEmpty);
  });

  test('memorized verse exposes a saved status and a trimmed note', () {
    final QuranVerseBadge badge = QuranVerseBadge.from(
      status: QuranMemoryStatus.memorized,
      note: '  ingat mad  ',
    );

    expect(badge.statusLabel, 'Terhafal');
    expect(badge.hasSavedStatus, isTrue);
    expect(badge.hasNote, isTrue);
    expect(badge.noteLabel, 'Catatan tersimpan');
  });

  test('needs-review status is preserved even with a whitespace note', () {
    final QuranVerseBadge badge = QuranVerseBadge.from(
      status: QuranMemoryStatus.needsReview,
      note: '   ',
    );

    expect(badge.statusLabel, 'Perlu diulang');
    expect(badge.fullStatusLabel, 'Status: Perlu diulang');
    expect(badge.hasSavedStatus, isTrue);
    expect(badge.hasNote, isFalse);
    expect(badge.noteLabel, isEmpty);
  });
}
