import 'package:sqflite/sqflite.dart';

class AmortisationService {
  AmortisationService._();

  static int calculateFrozenUntil(int overdueCount, DateTime now) {
    if (overdueCount <= 50) return 0;

    final int frozenDays = (overdueCount / 20).ceil();
    final int nowUnix = now.millisecondsSinceEpoch ~/ 1000;

    return nowUnix + frozenDays * 86400;
  }

  static Future<void> unfreezeExpiredCards(Database db, String deckId) async {
    final int now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final String nowIso = DateTime.now().toIso8601String();

    await db.update(
      'cards',
      <String, Object?>{
        'frozen_until': null,
        'frozen_until_unix': null,
        'frozen_reason': null,
        'updated_at': nowIso,
        'updated_at_unix': now,
      },
      where:
          'deck_id = ? AND frozen_until_unix IS NOT NULL '
          'AND frozen_until_unix <= ? AND is_deleted = 0',
      whereArgs: <Object?>[deckId, now],
    );
  }
}
