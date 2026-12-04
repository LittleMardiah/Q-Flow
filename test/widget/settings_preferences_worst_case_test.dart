import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/presentation/pages/settings_screen.dart';
import 'package:sqflite/sqflite.dart';

import 'db_test_utils.dart';

/// Settings harus tetap konsisten saat toggle berubah cepat, nilai storage
/// rusak, penyimpanan masih berjalan ketika layar ditinggalkan, atau DB gagal.
void main() {
  const String userId = 'default-user';

  void useTallSurface(WidgetTester tester) {
    tester.view.physicalSize = const Size(1200, 2200);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  }

  Future<void> pumpSettings(WidgetTester tester, Database? db) async {
    useTallSurface(tester);
    await pumpRealAsync(
      tester,
      MaterialApp(home: SettingsScreen(db: db)),
      dwell: const Duration(milliseconds: 600),
    );
  }

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 500)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
  }

  Future<int?> storedShowTranslation(Database db) async {
    final List<Map<String, Object?>> rows = await db.query(
      'settings',
      columns: const <String>['show_translation'],
      where: 'user_id = ?',
      whereArgs: const <Object?>[userId],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first['show_translation'] as int?;
  }

  bool selectedShowTranslation(WidgetTester tester) {
    final SegmentedButton<bool> button = tester.widget<SegmentedButton<bool>>(
      find.byType(SegmentedButton<bool>),
    );
    return button.selected.first;
  }

  testWidgets('toggle cepat berakhir pada ketukan terakhir, bukan hasil lama', (
    WidgetTester tester,
  ) async {
    final Database db = await openTestDbAsync(tester);
    addTearDown(db.close);

    await pumpSettings(tester, db);
    expect(selectedShowTranslation(tester), isTrue);

    // Tiga ketukan cepat tanpa menunggu setiap penyimpanan selesai.
    await tester.tap(find.text('Sembunyi'));
    await tester.pump(const Duration(milliseconds: 5));
    await tester.tap(find.text('Tampil'));
    await tester.pump(const Duration(milliseconds: 5));
    await tester.tap(find.text('Sembunyi'));
    await tester.pump(const Duration(milliseconds: 5));

    await settle(tester);

    expect(await realAsync(tester, () => storedShowTranslation(db)), 0);
    expect(selectedShowTranslation(tester), isFalse);
    expect(find.text('Failed to save showTranslation'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('preferensi hilang/rusak di storage tidak menjatuhkan layar', (
    WidgetTester tester,
  ) async {
    final Database db = await openTestDbAsync(tester);
    addTearDown(db.close);

    await realAsync(tester, () async {
      await db.update(
        'settings',
        <String, Object?>{
          'language_code': 'fr',
          'theme_mode': 'neon',
          'fsrs_target_retention': 5.0,
          'show_translation': 1,
          'arabic_font_size': 999.0,
          'translation_font_size': 1.0,
        },
        where: 'user_id = ?',
        whereArgs: const <Object?>[userId],
      );
      await db.update(
        'users',
        <String, Object?>{'recording_bitrate_kbps': 7},
        where: 'id = ?',
        whereArgs: const <Object?>[userId],
      );
    });

    await pumpSettings(tester, db);

    // Nilai rusak dinormalkan ke default/rentang valid.
    expect(find.text('id'), findsOneWidget);
    expect(find.text('light'), findsOneWidget);
    expect(find.text('64 kbps · Autoplay on · Waveform on'), findsOneWidget);
    // 5.0 dijepit ke batas valid 0.99 -> 99%.
    expect(find.text('99% retention · 36 days'), findsOneWidget);

    final List<Slider> sliders = tester
        .widgetList<Slider>(find.byType(Slider))
        .toList();
    expect(sliders, hasLength(2));
    // Model 6 memperlebar rentang nyaman mata ke 24-42 px.
    expect(sliders[0].value, inInclusiveRange(24, 42));
    expect(sliders[1].value, inInclusiveRange(12, 20));
    expect(tester.takeException(), isNull);
  });

  testWidgets('pindah layar saat penyimpanan berjalan tidak memicu error', (
    WidgetTester tester,
  ) async {
    final Database db = await openTestDbAsync(tester);
    addTearDown(db.close);

    await pumpSettings(tester, db);
    await tester.tap(find.text('Sembunyi'));
    await tester.pump();

    // Layar Settings dibuang sebelum penulisan selesai.
    await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 600)),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(
      await realAsync(tester, () => storedShowTranslation(db)),
      0,
      reason: 'penulisan tetap selesai walau layar sudah ditutup',
    );
  });

  testWidgets('kegagalan simpan menampilkan pesan dan tidak mengubah nilai', (
    WidgetTester tester,
  ) async {
    final Database db = await openTestDbAsync(tester);
    addTearDown(db.close);

    await pumpSettings(tester, db);
    await realAsync(tester, db.close);

    await tester.tap(find.text('Sembunyi'));
    await settle(tester);

    expect(
      find.textContaining('Failed to save showTranslation'),
      findsOneWidget,
    );
    expect(selectedShowTranslation(tester), isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('db kosong (null) tetap menyimpan perubahan lokal', (
    WidgetTester tester,
  ) async {
    await pumpSettings(tester, null);
    expect(selectedShowTranslation(tester), isTrue);

    await tester.tap(find.text('Sembunyi'));
    await settle(tester);

    expect(selectedShowTranslation(tester), isFalse);
    expect(tester.takeException(), isNull);
  });
}
