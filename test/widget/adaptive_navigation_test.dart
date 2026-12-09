import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/settings_repository_impl.dart';
import 'package:q_flow/domain/entities/settings_model.dart';
import 'package:q_flow/presentation/widgets/main_scaffold.dart';
import 'package:sqflite/sqflite.dart';

import 'db_test_utils.dart';

/// Putaran 88 — navigasi adaptif: BottomNavigationBar di layar sempit,
/// NavigationRail ramping di tablet/laptop, tetap RTL untuk `ar`, serta
/// kontrol ukuran teks Arab mengikuti preferensi penyembunyian.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> settleScaffold(WidgetTester tester) async {
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 800)),
    );
    await tester.pump(const Duration(milliseconds: 400));
  }

  Future<Database> pumpScaffold(
    WidgetTester tester, {
    required double width,
    Database? existingDb,
  }) async {
    tester.view.physicalSize = Size(width, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    final Database db = existingDb ?? await openTestDbAsync(tester);
    if (existingDb == null) {
      addTearDown(db.close);
    }
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(useMaterial3: true, brightness: Brightness.light),
        home: MainScaffold(key: UniqueKey(), db: db),
      ),
    );
    await settleScaffold(tester);
    return db;
  }

  testWidgets('layar sempit memakai BottomNavigationBar', (
    WidgetTester tester,
  ) async {
    await pumpScaffold(tester, width: 390);
    expect(find.byType(BottomNavigationBar), findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);
    expect(
      find.byKey(const ValueKey<String>('main-nav-capsule')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey<String>('main-nav-capsule')),
        matching: find.text('Quran'),
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('tablet/laptop >=600 dp memakai NavigationRail', (
    WidgetTester tester,
  ) async {
    await pumpScaffold(tester, width: 1100);
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(BottomNavigationBar), findsNothing);
    expect(
      tester.widget<NavigationRail>(find.byType(NavigationRail)).selectedIndex,
      0,
    );
    expect(
      find.descendant(
        of: find.byType(NavigationRail),
        matching: find.text('Quran'),
      ),
      findsOneWidget,
    );
    expect(
      tester.widget<NavigationRail>(find.byType(NavigationRail)).destinations,
      hasLength(4),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('mode RTL (ar) tetap memakai rail di layar lebar', (
    WidgetTester tester,
  ) async {
    final Database db = await openTestDbAsync(tester);
    addTearDown(db.close);
    await realAsync<void>(
      tester,
      () => SettingsRepositoryImpl(db).updateSetting(
        SettingsRepositoryImpl.defaultUserId,
        'languageCode',
        'ar',
      ),
    );
    await pumpScaffold(tester, width: 1100, existingDb: db);

    final Finder rail = find.byType(NavigationRail);
    expect(rail, findsOneWidget);
    expect(Directionality.of(tester.element(rail)), TextDirection.rtl);
    expect(
      find.descendant(of: rail, matching: find.text('القرآن')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('preferensi sembunyikan A-/A+ diterapkan di header', (
    WidgetTester tester,
  ) async {
    final Database db = await pumpScaffold(tester, width: 1100);
    expect(
      find.byKey(const ValueKey<String>('main-ayn-minus')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey<String>('main-ayn-plus')), findsOneWidget);

    await realAsync<void>(
      tester,
      () => SettingsRepositoryImpl(db).updateSetting(
        SettingsRepositoryImpl.defaultUserId,
        'hideArabicFontControls',
        true,
      ),
    );
    // Buka ulang scaffold agar preferensi tersimpan dimuat.
    await pumpScaffold(tester, width: 1100, existingDb: db);
    expect(find.byKey(const ValueKey<String>('main-ayn-minus')), findsNothing);
    expect(find.byKey(const ValueKey<String>('main-ayn-plus')), findsNothing);
    expect(
      find.byKey(const ValueKey<String>('main-settings-shortcut')),
      findsOneWidget,
    );
    final SettingsModel saved = await realAsync<SettingsModel>(
      tester,
      () =>
          SettingsRepositoryImpl(db)
              .getSettings(SettingsRepositoryImpl.defaultUserId),
    );
    expect(saved.hideArabicFontControls, isTrue);
    expect(tester.takeException(), isNull);
  });
}
