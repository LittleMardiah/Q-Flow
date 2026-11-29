import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/main.dart';
import 'package:q_flow/presentation/pages/splash_screen.dart';
import 'package:q_flow/presentation/widgets/main_scaffold.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'db_test_utils.dart';

/// Startup harus tetap berjalan saat koneksi database sudah tertutup:
/// tidak ada unhandled `database_closed`, tema memakai default, dan aplikasi
/// tetap masuk ke MainScaffold.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('QFlowApp bertahan dengan koneksi database tertutup', (
    WidgetTester tester,
  ) async {
    final Database db = await openTestDbAsync(tester);
    await realAsync(tester, db.close);

    await tester.pumpWidget(QFlowApp(db: db));
    expect(find.byType(SplashScreen), findsOneWidget);

    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(MainScaffold), findsOneWidget);
    expect(find.text('Home'), findsWidgets);
  });

  testWidgets('SplashScreen tidak memakai koneksi tertutup untuk first_run', (
    WidgetTester tester,
  ) async {
    final Database db = await openTestDbAsync(tester);
    await realAsync(tester, db.close);

    await tester.pumpWidget(MaterialApp(home: SplashScreen(db: db)));
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(MainScaffold), findsOneWidget);
  });
}
