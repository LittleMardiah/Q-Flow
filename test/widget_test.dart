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
    expect(find.byType(BottomNavigationBar), findsOneWidget);

    expect(find.text('Home'), findsWidgets);
    expect(find.text('Study'), findsWidgets);
    expect(find.text('Stats'), findsWidgets);
    expect(find.text('Settings'), findsWidgets);
  });

  testWidgets('Bottom navigation switches tabs', (WidgetTester tester) async {
    await tester.pumpWidget(const QFlowApp(db: null));

    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Stats'));
    await tester.pumpAndSettle();

    expect(find.text('Statistics'), findsWidgets);
    expect(find.text('Overview'), findsOneWidget);

    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();

    expect(find.text('APPEARANCE'), findsOneWidget);
    expect(find.text('Language'), findsOneWidget);
  });
}
