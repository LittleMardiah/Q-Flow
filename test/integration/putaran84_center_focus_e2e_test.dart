import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:q_flow/presentation/widgets/main_scaffold.dart';
import 'package:sqflite/sqflite.dart';

import '../widget/db_test_utils.dart';

/// E2E Putaran 84 — Center Focus dari aplikasi nyata (`MainScaffold`):
/// lompat ke 2:60 memusatkan ayat, menyorot ayat aktif, padding bawah normal,
/// dan tidak ada assertion `PrimaryScrollController`.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 600)),
    );
    for (int i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  /// Menunggu widget muncul sambil memberi waktu nyata (DB ffi/asset).
  Future<void> waitFor(
    WidgetTester tester,
    Finder finder, {
    Duration timeout = const Duration(seconds: 20),
  }) async {
    final DateTime deadline = DateTime.now().add(timeout);
    while (DateTime.now().isBefore(deadline)) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await tester.pump();
      if (finder.evaluate().isNotEmpty) {
        return;
      }
    }
    fail('Widget tidak muncul dalam ${timeout.inSeconds}s: $finder');
  }

  testWidgets(
    'dari MainScaffold: lompat 2:60 memusatkan ayat, menyorot, padding normal',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(420, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      final Database db = await openTestDbAsync(tester);
      addTearDown(db.close);
      await pumpRealAsync(
        tester,
        MaterialApp(
          theme: QFlowTheme.light,
          home: MainScaffold(db: db),
        ),
        dwell: const Duration(milliseconds: 900),
      );
      await settle(tester);

      await tester.tap(find.byKey(const ValueKey<String>('main-nav-quran')));
      await settle(tester);
      await waitFor(tester, find.byKey(const ValueKey<String>('mushaf-flow')));

      expect(find.byKey(const ValueKey<String>('mushaf-flow')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey<String>('mushaf-quick-jump')));
      await settle(tester);
      await tester.enterText(
        find.byKey(const ValueKey<String>('mushaf-quick-jump-input')),
        '2:60',
      );
      await tester.pump();
      await tester.tap(
        find.byKey(const ValueKey<String>('mushaf-quick-jump-direct')),
      );
      await settle(tester);
      await waitFor(
        tester,
        find.byKey(const ValueKey<String>('mushaf-verse-surface-2:60')),
      );
      await settle(tester);

      final Rect viewport = tester.getRect(
        find.byKey(const ValueKey<String>('mushaf-flow')),
      );
      final Rect verse = tester.getRect(
        find.byKey(const ValueKey<String>('mushaf-verse-surface-2:60')),
      );
      expect(viewport.contains(verse.center), isTrue);
      expect((verse.center.dy - viewport.center.dy).abs(), lessThan(80));

      final Container surface = tester.widget<Container>(
        find.byKey(const ValueKey<String>('mushaf-verse-surface-2:60')),
      );
      final BoxDecoration decoration = surface.decoration! as BoxDecoration;
      expect(decoration.color, isNotNull);
      expect(decoration.border, isNotNull);

      final ListView flow = tester.widget<ListView>(
        find.byKey(const ValueKey<String>('mushaf-flow')),
      );
      expect(flow.padding, const EdgeInsets.only(bottom: 28));

      // Tetap tidak ada assertion PrimaryScrollController saat keyboard
      // ScrollIntent dipanggil dan pengguna menggulir daftar.
      Actions.invoke(
        tester.element(find.byType(AppBar).first),
        const ScrollIntent(
          type: ScrollIncrementType.line,
          direction: AxisDirection.down,
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull);
      // Beri waktu operasi DB terakhir selesai sebelum database ditutup.
      await settle(tester);
    },
  );
}
