import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:q_flow/presentation/pages/language_selection_screen.dart';
import 'package:q_flow/presentation/pages/splash_screen.dart';
import 'package:q_flow/presentation/pages/tutorial_screen.dart';
import 'package:q_flow/presentation/pages/welcome_screen.dart';
import 'package:q_flow/presentation/widgets/main_scaffold.dart';

void main() {
  group('SplashScreen (F015)', () {
    testWidgets('renders logo, app name and tagline, then routes to main', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(const MaterialApp(home: SplashScreen()));

      expect(find.text('Q-Flow'), findsOneWidget);
      expect(find.text('Smart Quran Memorization'), findsOneWidget);

      // Tanpa db -> Splash tetap 2.5 dtk lalu MainScaffold (degradasi lembut).
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();

      expect(find.byType(MainScaffold), findsOneWidget);
    });
  });

  group('WelcomeScreen (F015)', () {
    testWidgets('renders title, description, Get Started and Skip buttons', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(const MaterialApp(home: WelcomeScreen()));

      expect(find.text('Welcome to Q-Flow'), findsOneWidget);
      expect(find.text('Get Started'), findsOneWidget);
      expect(find.text('Skip'), findsOneWidget);
    });

    testWidgets('Get Started opens Language Selection', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(const MaterialApp(home: WelcomeScreen()));

      await tester.tap(find.text('Get Started'));
      await tester.pumpAndSettle();

      expect(find.byType(LanguageSelectionScreen), findsOneWidget);
    });

    testWidgets('Skip jumps straight to MainScaffold', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(const MaterialApp(home: WelcomeScreen()));

      await tester.tap(find.text('Skip'));
      await tester.pumpAndSettle();

      expect(find.byType(MainScaffold), findsOneWidget);
    });
  });

  group('LanguageSelectionScreen (F015)', () {
    testWidgets('shows 3 language radio options and Continue', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(home: LanguageSelectionScreen()),
      );

      expect(find.text('Bahasa Indonesia'), findsOneWidget);
      expect(find.text('English'), findsOneWidget);
      expect(find.text('العربية'), findsOneWidget);
      expect(find.text('Continue'), findsOneWidget);
      expect(find.byType(RadioListTile<String>), findsNWidgets(3));
    });

    testWidgets('Continue proceeds to Tutorial', (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: LanguageSelectionScreen()),
      );

      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();

      expect(find.byType(TutorialScreen), findsOneWidget);
    });
  });

  group('TutorialScreen (F015)', () {
    testWidgets('walks through 3 slides then Get Started opens main', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(const MaterialApp(home: TutorialScreen()));

      expect(find.text('Atur Ruang Belajar'), findsOneWidget);

      await tester.tap(find.text('Lanjut'));
      await tester.pumpAndSettle();
      expect(find.text('Jadwal Ulang Cerdas'), findsOneWidget);

      await tester.tap(find.text('Lanjut'));
      await tester.pumpAndSettle();
      expect(find.text('Audio Murojaah'), findsOneWidget);
      expect(find.text('Mulai Sekarang'), findsOneWidget);

      await tester.tap(find.text('Mulai Sekarang'));
      await tester.pumpAndSettle();

      expect(find.byType(MainScaffold), findsOneWidget);
    });

    testWidgets('Skip jumps straight to MainScaffold', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(const MaterialApp(home: TutorialScreen()));

      await tester.tap(find.text('Lewati'));
      await tester.pumpAndSettle();

      expect(find.byType(MainScaffold), findsOneWidget);
    });
  });
}
