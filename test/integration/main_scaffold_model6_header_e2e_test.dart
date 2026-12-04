import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/settings_repository_impl.dart';
import 'package:q_flow/domain/entities/settings_model.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:q_flow/presentation/widgets/main_scaffold.dart';
import 'package:sqflite/sqflite.dart';

import '../widget/db_test_utils.dart';

/// E2E Model 6 — header ringkas `ع+` (Mode Nyaman Mata) dan `⚙ Setelan`.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<Database> pumpApp(WidgetTester tester) async {
    final Database db = await openTestDbAsync(tester);
    await pumpRealAsync(
      tester,
      MaterialApp(
        theme: QFlowTheme.light,
        home: MainScaffold(db: db),
      ),
      dwell: const Duration(milliseconds: 900),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 600)),
    );
    for (int i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
    return db;
  }

  testWidgets('tombol ع+ memperbesar teks Arab dan menyimpannya', (
    WidgetTester tester,
  ) async {
    final Database db = await pumpApp(tester);
    addTearDown(db.close);

    await tester.tap(find.byKey(const ValueKey<String>('main-ayn-plus')));
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 500)),
    );
    for (int i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }

    final SettingsModel? stored = await tester.runAsync<SettingsModel?>(
      () =>
          SettingsRepositoryImpl(db)
              .getSettings(SettingsRepositoryImpl.defaultUserId),
    );
    expect(stored, isNotNull);
    expect(
      stored!.arabicFontSize,
      greaterThan(SettingsModel.defaultArabicFontSize),
    );
    expect(
      stored.arabicFontSize,
      lessThanOrEqualTo(SettingsModel.defaultArabicFontSizeMax),
    );
  });

  testWidgets('tombol Setelan membuka tab Settings', (
    WidgetTester tester,
  ) async {
    final Database db = await pumpApp(tester);
    addTearDown(db.close);

    await tester.tap(
      find.byKey(const ValueKey<String>('main-settings-shortcut')),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 600)),
    );
    for (int i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }

    expect(find.text('Setelan'), findsWidgets);
    expect(find.text('APPEARANCE'), findsOneWidget);
    expect(find.text('Language'), findsOneWidget);
  });
}
