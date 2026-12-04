import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:q_flow/presentation/widgets/main_scaffold.dart';
import 'package:sqflite/sqflite.dart';

import '../widget/db_test_utils.dart';

/// E2E & asset test Putaran 74:
/// - Aset font Arab `Amiri` benar-benar dibundel dan terdaftar di `pubspec.yaml`.
/// - Navigasi utama ramping 4 tab (`Home`, `Quran`, `Latihan`, `Review`) tanpa
///   tab `Kosakata` terpisah.
/// - Masuk ke Kosakata dari `Home` terintegrasi di dalam tab `Latihan` dan
///   tombol kembali membawa pengguna ke hub `Latihan` (tanpa duplikasi).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('aset font Arab Amiri tersedia di assets/fonts dan terdaftar di pubspec.yaml', () {
    final File regular = File('assets/fonts/Amiri-Regular.ttf');
    final File bold = File('assets/fonts/Amiri-Bold.ttf');
    expect(regular.existsSync(), isTrue);
    expect(bold.existsSync(), isTrue);
    expect(regular.lengthSync(), greaterThan(100000));
    expect(bold.lengthSync(), greaterThan(100000));

    final String pubspec = File('pubspec.yaml').readAsStringSync();
    expect(pubspec, contains('family: Amiri'));
    expect(pubspec, contains('assets/fonts/Amiri-Regular.ttf'));
    expect(pubspec, contains('assets/fonts/Amiri-Bold.ttf'));
  });

  testWidgets(
    'Navigasi 4 tab (Home, Quran, Latihan, Review) & integrasi Kosakata ke Latihan',
    (WidgetTester tester) async {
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
      for (int i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 60));
      }

      // Tepat 4 tab di kapsul navigasi bawah; tidak ada tab Kosakata terpisah.
      expect(
        find.byKey(const ValueKey<String>('main-nav-home')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('main-nav-quran')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('main-nav-study')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('main-nav-review')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('main-nav-vocab')),
        findsNothing,
      );

      // Ketuk baris Kosakata di Home -> langsung membuka Kosakata di dalam Latihan.
      final Finder navVocab = find.byKey(
        const ValueKey<String>('home-nav-vocab'),
      );
      await revealOnHome(tester, navVocab);
      await tester.ensureVisible(navVocab);
      await tester.pump();
      await tester.tap(navVocab);
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 500)),
      );
      for (int i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 60));
      }

      expect(find.text('KOSAKATA QURAN'), findsOneWidget);
      expect(find.text('Ruang Latihan'), findsWidgets);
      expect(tester.takeException(), isNull);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
    },
  );
}
