import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/settings_repository_impl.dart';
import 'package:q_flow/domain/entities/settings_model.dart';
import 'package:q_flow/presentation/l10n/qflow_l10n.dart';
import 'package:q_flow/presentation/pages/settings_screen.dart';
import 'package:sqflite/sqflite.dart';

import 'db_test_utils.dart';

/// Putaran 86 — kontrol pengguna untuk Smooth Center Scroll di layar Setelan:
/// switch jelas, terlokalisasi `id`/`en`/`ar`, dan tersimpan ke preferensi
/// lokal (kolom `settings.smooth_center_scroll`).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const ValueKey<String> switchKey = ValueKey<String>(
    'settings-smooth-center-scroll',
  );

  Future<void> pumpSettings(
    WidgetTester tester, {
    Database? db,
    String language = 'id',
  }) async {
    tester.view.physicalSize = const Size(430, 950);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(
      MaterialApp(
        home: QFlowL10nScope(
          languageCode: language,
          child: SettingsScreen(db: db),
        ),
      ),
    );
    await tester.pump();
    if (db != null) {
      await settleAsync(tester);
    } else {
      await tester.pump(const Duration(milliseconds: 300));
    }
    await tester.scrollUntilVisible(
      find.byKey(switchKey),
      180,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.byKey(switchKey));
    await tester.pump();
  }

  SwitchListTile toggle(WidgetTester tester) =>
      tester.widget<SwitchListTile>(find.byKey(switchKey));

  testWidgets('terlokalisasi penuh dalam id, en, dan ar', (
    WidgetTester tester,
  ) async {
    const QFlowL10n id = QFlowL10n('id');
    const QFlowL10n en = QFlowL10n('en');
    const QFlowL10n ar = QFlowL10n('ar');
    expect(
      <String>{
        id.smoothCenterScrollTitle,
        en.smoothCenterScrollTitle,
        ar.smoothCenterScrollTitle,
      }.length,
      3,
    );
    expect(
      <String>{
        id.smoothCenterScrollDesc,
        en.smoothCenterScrollDesc,
        ar.smoothCenterScrollDesc,
      }.length,
      3,
    );
    expect(en.smoothCenterScrollTitle, 'Smooth Center Scroll');

    for (final MapEntry<String, String> expected in <String, String>{
      'id': id.smoothCenterScrollTitle,
      'en': en.smoothCenterScrollTitle,
      'ar': ar.smoothCenterScrollTitle,
    }.entries) {
      await pumpSettings(tester, language: expected.key);
      expect(
        find.descendant(
          of: find.byKey(switchKey),
          matching: find.text(expected.value),
        ),
        findsOneWidget,
      );
    }
  });

  testWidgets('default aktif dan mengetuk switch menyimpan nilai off', (
    WidgetTester tester,
  ) async {
    final Database db = await openTestDbAsync(tester);
    addTearDown(db.close);

    await pumpSettings(tester, db: db);
    expect(toggle(tester).value, isTrue);

    await tester.tap(find.byKey(switchKey));
    await settleAsync(tester);
    if (find.byKey(switchKey).evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        find.byKey(switchKey),
        180,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.byKey(switchKey));
      await tester.pump();
    }
    expect(toggle(tester).value, isFalse);

    final List<Map<String, Object?>> rows = await realAsync(
      tester,
      () => db.query(
        'settings',
        columns: const <String>['smooth_center_scroll'],
        where: 'user_id = ?',
        whereArgs: <Object?>[SettingsRepositoryImpl.defaultUserId],
      ),
    );
    expect(rows.first['smooth_center_scroll'], 0);
    final SettingsModel stored = await realAsync(
      tester,
      () =>
          SettingsRepositoryImpl(db)
              .getSettings(SettingsRepositoryImpl.defaultUserId),
    );
    expect(stored.smoothCenterScroll, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('nilai tersimpan ditampilkan saat layar dibuka kembali', (
    WidgetTester tester,
  ) async {
    final Database db = await openTestDbAsync(tester);
    addTearDown(db.close);
    await realAsync(
      tester,
      () => SettingsRepositoryImpl(db).updateSetting(
        SettingsRepositoryImpl.defaultUserId,
        'smoothCenterScroll',
        false,
      ),
    );

    await pumpSettings(tester, db: db);
    expect(toggle(tester).value, isFalse);
    expect(tester.takeException(), isNull);
  });

  test('model default tetap aktif agar gulir halus jadi perilaku bawaan', () {
    expect(const SettingsModel().smoothCenterScroll, isTrue);
  });
}
