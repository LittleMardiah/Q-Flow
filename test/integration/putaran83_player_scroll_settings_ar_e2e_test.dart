import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/settings_repository_impl.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:q_flow/presentation/widgets/main_scaffold.dart';
import 'package:sqflite/sqflite.dart';

import '../widget/db_test_utils.dart';

/// E2E Putaran 83 — regresi `PrimaryScrollController` di Web dan lokalisasi
/// mode Arab pada halaman Setelan lewat `MainScaffold` nyata.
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

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 500)),
    );
    for (int i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  testWidgets(
    'tab yang tetap hidup di tree tidak berbagi satu PrimaryScrollController',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(900, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      final Database db = await pumpApp(tester);
      addTearDown(db.close);

      // Buka beberapa tab sehingga banyak ListView hidup bersama (Offstage).
      await tester.tap(
        find.byKey(const ValueKey<String>('main-stats-shortcut')),
      );
      await settle(tester);
      await tester.tap(
        find.byKey(const ValueKey<String>('main-settings-shortcut')),
      );
      await settle(tester);
      await tester.tap(find.byKey(const ValueKey<String>('main-nav-home')));
      await settle(tester);

      int checked = 0;
      for (final Element element
          in find.byType(Scrollable, skipOffstage: false).evaluate().toList()) {
        final ScrollController? primary = PrimaryScrollController.maybeOf(
          element,
        );
        if (primary != null) {
          expect(
            primary.positions.length,
            lessThanOrEqualTo(1),
            reason:
                'lebih dari satu ScrollPosition menempel ke '
                'PrimaryScrollController yang sama',
          );
          checked++;
        }
      }
      expect(
        checked,
        greaterThan(0),
        reason: 'ListView vertikal per tab tetap mewarisi controller tab-nya',
      );

      // Controller milik route tidak lagi menampung posisi dari banyak tab.
      final ScrollController? routePrimary = PrimaryScrollController.maybeOf(
        tester.element(find.byType(Scaffold).first),
      );
      expect(routePrimary?.positions.length ?? 0, lessThanOrEqualTo(1));

      // ScrollAction dari konteks tanpa Scrollable jatuh ke jalur primary;
      // dengan opt-out per tab tidak ada lagi posisi ganda yang di-assert.
      Actions.invoke(
        tester.element(find.byType(AppBar).first),
        const ScrollIntent(
          type: ScrollIncrementType.line,
          direction: AxisDirection.down,
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);

      // Navigasi tab + scroll jari tetap berjalan tanpa exception.
      expect(find.byType(Scrollable), findsWidgets);
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -180));
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Setelan mode ar dari database menampilkan Tajwid berbahasa Arab',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1000, 5000);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      final Database db = await openTestDbAsync(tester);
      addTearDown(db.close);
      await tester.runAsync(
        () => SettingsRepositoryImpl(db).updateSetting(
          SettingsRepositoryImpl.defaultUserId,
          'languageCode',
          'ar',
        ),
      );

      await pumpRealAsync(
        tester,
        MaterialApp(
          theme: QFlowTheme.light,
          home: MainScaffold(db: db),
        ),
        dwell: const Duration(milliseconds: 900),
      );
      await settle(tester);
      await tester.tap(
        find.byKey(const ValueKey<String>('main-settings-shortcut')),
      );
      await settle(tester);

      expect(
        find.textContaining('إعدادات أحكام التجويد العشرة'),
        findsOneWidget,
      );
      expect(find.textContaining('إخفاء حقيقي (أحمر)'), findsOneWidget);
      expect(find.textContaining('Merah'), findsNothing);
      expect(find.textContaining('Hijau'), findsNothing);
      expect(find.textContaining('Biru Muda'), findsNothing);
    },
  );
}
