import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:q_flow/main.dart';
import 'package:q_flow/presentation/pages/splash_screen.dart';
import 'package:q_flow/presentation/widgets/main_scaffold.dart';

void main() {
  testWidgets('QFlowApp shows splash first, then tab navigation', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const QFlowApp(db: null));

    expect(find.byType(SplashScreen), findsOneWidget);
    expect(find.text('Q-Flow'), findsOneWidget);

    // Splash tampil minimal 2.5 detik, lalu lanjut tanpa database.
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();

    expect(find.byType(MainScaffold), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('main-nav-capsule')),
      findsOneWidget,
    );

    expect(find.text('Home'), findsWidgets);
    expect(find.text('Quran'), findsWidgets);
    expect(find.text('Latihan'), findsWidgets);
    expect(find.text('Review'), findsWidgets);
    expect(find.byKey(const ValueKey<String>('main-nav-vocab')), findsNothing);
    expect(
      find.byKey(const ValueKey<String>('main-stats-shortcut')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('main-settings-shortcut')),
      findsOneWidget,
    );
  });

  testWidgets('Bottom navigation switches tabs', (WidgetTester tester) async {
    await tester.pumpWidget(const QFlowApp(db: null));

    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey<String>('main-stats-shortcut')));
    await tester.pumpAndSettle();

    expect(find.text('Statistik'), findsWidgets);
    expect(find.text('Ringkasan'), findsOneWidget);

    await tester.tap(
      find.byKey(const ValueKey<String>('main-settings-shortcut')),
    );
    await tester.pumpAndSettle();

    expect(find.text('APPEARANCE'), findsOneWidget);
    expect(find.text('Language'), findsOneWidget);
  });
}
