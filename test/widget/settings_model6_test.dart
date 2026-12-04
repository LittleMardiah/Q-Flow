import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/settings_repository_impl.dart';
import 'package:q_flow/domain/entities/settings_model.dart';
import 'package:q_flow/domain/entities/tajwid_law_config.dart';
import 'package:q_flow/presentation/pages/settings_screen.dart';
import 'package:sqflite/sqflite.dart';

import 'db_test_utils.dart';

/// Widget test Model 6 — bagian Setelan baru: pemilih Qari, 10 sakelar hukum
/// Tajwid + tombol Semua, pemilih tema kanvas, dan slider huruf Arab 24–42 px.
///
/// Viewport dibuat sangat tinggi agar seluruh section Model 6 sudah ter-layout
/// tanpa perlu menggulir.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const String userId = 'default-user';

  Future<Database> pumpSettings(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1000, 9000);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    final Database db = await openTestDbAsync(tester);
    await pumpRealAsync(
      tester,
      MaterialApp(home: SettingsScreen(db: db)),
      dwell: const Duration(milliseconds: 800),
    );
    for (int i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
    return db;
  }

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 600)),
    );
    for (int i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  /// Membaca setting dari SQLite nyata. Wajib lewat `runAsync` karena I/O
  /// sqflite tidak akan selesai di zona fake-async `testWidgets`.
  Future<SettingsModel> storedSettings(WidgetTester tester, Database db) async {
    final SettingsModel? stored = await tester.runAsync(
      () => SettingsRepositoryImpl(db).getSettings(userId),
    );
    return stored!;
  }

  testWidgets('menampilkan pemilih Qari, 10 sakelar hukum, dan tema kanvas', (
    WidgetTester tester,
  ) async {
    await pumpSettings(tester);

    expect(
      find.byKey(const ValueKey<String>('settings-qari-qari-alafasy')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('settings-qari-qari-maher')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('settings-law-badge')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('settings-translation-switch')),
      findsOneWidget,
    );
    for (final TajwidLawConfig law in TajwidLawConfig.all) {
      expect(
        find.byKey(ValueKey<String>('settings-law-${law.key}')),
        findsOneWidget,
        reason: law.key,
      );
    }
    expect(
      find.byKey(const ValueKey<String>('settings-theme-light')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('settings-theme-dark')),
      findsOneWidget,
    );
  });

  testWidgets('memilih Qari Maher tersimpan persisten', (
    WidgetTester tester,
  ) async {
    final Database db = await pumpSettings(tester);

    await tester.tap(
      find.byKey(const ValueKey<String>('settings-qari-qari-maher')),
    );
    await settle(tester);

    expect((await storedSettings(tester, db)).qariId, 'qari-maher');
  });

  testWidgets('sakelar individual hukum Tajwid tersimpan persisten', (
    WidgetTester tester,
  ) async {
    final Database db = await pumpSettings(tester);

    await tester.tap(find.byKey(const ValueKey<String>('settings-law-ikhfa')));
    await settle(tester);

    final SettingsModel stored = await storedSettings(tester, db);
    expect(stored.tajwidLawToggles['ikhfa'], isFalse);
    // Hukum lain tidak ikut berubah.
    expect(stored.tajwidLawToggles['qalqalah'], isTrue);
  });

  testWidgets('tombol Matikan Semua mematikan 10 hukum sekaligus', (
    WidgetTester tester,
  ) async {
    final Database db = await pumpSettings(tester);

    await tester.tap(
      find.byKey(const ValueKey<String>('settings-laws-all-off')),
    );
    await settle(tester);

    final SettingsModel stored = await storedSettings(tester, db);
    for (final TajwidLawConfig law in TajwidLawConfig.all) {
      expect(stored.tajwidLawToggles[law.key], isFalse, reason: law.key);
    }
  });

  testWidgets('tombol Nyalakan Semua mengaktifkan kembali 10 hukum', (
    WidgetTester tester,
  ) async {
    final Database db = await pumpSettings(tester);

    await tester.tap(
      find.byKey(const ValueKey<String>('settings-laws-all-off')),
    );
    await settle(tester);
    await tester.tap(
      find.byKey(const ValueKey<String>('settings-laws-all-on')),
    );
    await settle(tester);

    final SettingsModel stored = await storedSettings(tester, db);
    for (final TajwidLawConfig law in TajwidLawConfig.all) {
      expect(stored.tajwidLawToggles[law.key], isTrue, reason: law.key);
    }
  });

  testWidgets('memilih tema Basalt Night tersimpan persisten', (
    WidgetTester tester,
  ) async {
    final Database db = await pumpSettings(tester);

    await tester.tap(find.byKey(const ValueKey<String>('settings-theme-dark')));
    await settle(tester);

    expect((await storedSettings(tester, db)).model6ThemeMode, 'dark');
  });

  testWidgets('slider huruf Arab memakai rentang Model 6 24–42 px', (
    WidgetTester tester,
  ) async {
    await pumpSettings(tester);

    final Slider slider = tester.widget<Slider>(
      find.byKey(const ValueKey<String>('settings-arabic-font-slider')),
    );
    expect(slider.min, SettingsModel.defaultArabicFontSizeMin);
    expect(slider.max, SettingsModel.defaultArabicFontSizeMax);
    expect(slider.min, 24);
    expect(slider.max, 42);
  });
}
