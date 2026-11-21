import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:q_flow/presentation/pages/settings_screen.dart';

void main() {
  Future<void> pumpSettings(WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: SettingsScreen(db: null)));
    await tester.pumpAndSettle();
  }

  Future<void> openTile(WidgetTester tester, String title) async {
    await tester.tap(find.widgetWithText(ListTile, title));
    await tester.pumpAndSettle();
  }

  // ─── Modal-G: Language ───────────────────────────────────────────────────
  group('Language modal (Modal-G)', () {
    testWidgets('shows 3 radio options and a default preview', (tester) async {
      await pumpSettings(tester);
      await openTile(tester, 'Language');

      expect(find.text('Bahasa Indonesia'), findsOneWidget);
      expect(find.text('English'), findsOneWidget);
      expect(find.text('العربية'), findsOneWidget);
      expect(find.textContaining('Selamat datang di Q-Flow'), findsOneWidget);
    });

    testWidgets('live preview switches to selected language', (tester) async {
      await pumpSettings(tester);
      await openTile(tester, 'Language');

      await tester.tap(find.text('English'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Welcome to Q-Flow'), findsOneWidget);
      expect(find.textContaining('Selamat datang'), findsNothing);
    });

    testWidgets('Save persists new language sub to settings list', (
      tester,
    ) async {
      await pumpSettings(tester);
      expect(find.text('id'), findsOneWidget);

      await openTile(tester, 'Language');
      await tester.tap(find.text('العربية'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(find.text('ar'), findsOneWidget);
    });

    testWidgets('Cancel discards changes', (tester) async {
      await pumpSettings(tester);
      await openTile(tester, 'Language');

      await tester.tap(find.text('English'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(find.text('id'), findsOneWidget);
    });

    testWidgets('Save is disabled when nothing is selected differently', (
      tester,
    ) async {
      await pumpSettings(tester);
      await openTile(tester, 'Language');

      final TextButton saveButton = tester.widget<TextButton>(
        find.widgetWithText(TextButton, 'Save'),
      );
      expect(saveButton.onPressed, isNull);
    });
  });

  // ─── Modal-H: Theme ──────────────────────────────────────────────────────
  group('Theme modal (Modal-H)', () {
    testWidgets('shows Light, Dark and Auto options with a preview mockup', (
      tester,
    ) async {
      await pumpSettings(tester);
      await openTile(tester, 'Theme');

      expect(find.text('Light'), findsOneWidget);
      expect(find.text('Dark'), findsOneWidget);
      expect(find.text('Auto (system)'), findsOneWidget);
      expect(find.text('Preview'), findsOneWidget);
    });

    testWidgets('Save dark theme updates settings list subtitle', (
      tester,
    ) async {
      await pumpSettings(tester);
      expect(find.text('light'), findsOneWidget);

      await openTile(tester, 'Theme');
      await tester.tap(find.text('Dark'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(find.text('dark'), findsOneWidget);
    });

    testWidgets('Save auto theme updates settings list subtitle', (
      tester,
    ) async {
      await pumpSettings(tester);
      await openTile(tester, 'Theme');

      await tester.tap(find.text('Auto (system)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(find.text('auto'), findsOneWidget);
    });
  });

  // ─── Modal-J: Audio Settings ─────────────────────────────────────────────
  group('Audio Settings modal (Modal-J)', () {
    testWidgets('renders 2 toggles, bitrate dropdown and size preview', (
      tester,
    ) async {
      await pumpSettings(tester);
      await openTile(tester, 'Audio Settings');

      expect(find.text('Autoplay Qari'), findsOneWidget);
      expect(find.text('Recording Bitrate'), findsOneWidget);
      expect(find.text('Waveform Display'), findsOneWidget);
      expect(find.textContaining('Estimated file size'), findsOneWidget);
      expect(find.byType(Switch), findsNWidgets(2));
      expect(find.text('2.3 MB at 64 kbps'), findsOneWidget);
    });

    testWidgets('bitrate preview updates when dropdown value changes', (
      tester,
    ) async {
      await pumpSettings(tester);
      await openTile(tester, 'Audio Settings');

      await tester.tap(find.text('64 kbps'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('128 kbps').last);
      await tester.pumpAndSettle();

      expect(find.textContaining('at 128 kbps'), findsOneWidget);
    });

    testWidgets('Save persists draft values into settings list subtitle', (
      tester,
    ) async {
      await pumpSettings(tester);
      expect(find.textContaining('64 kbps'), findsOneWidget);

      await openTile(tester, 'Audio Settings');
      await tester.tap(find.byType(Switch).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(find.text('64 kbps · Autoplay off · Waveform on'), findsOneWidget);
    });

    testWidgets('Cancel discards draft changes', (tester) async {
      await pumpSettings(tester);
      await openTile(tester, 'Audio Settings');

      await tester.tap(find.byType(Switch).last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(find.text('64 kbps · Autoplay on · Waveform on'), findsOneWidget);
    });
  });

  // ─── Modal-I: FSRS Settings (V1.1 placeholder) ───────────────────────────
  group('FSRS Settings modal (Modal-I)', () {
    testWidgets('shows placeholder message and read-only current values', (
      tester,
    ) async {
      await pumpSettings(tester);
      await openTile(tester, 'FSRS Settings');

      expect(
        find.textContaining('Advanced FSRS settings coming in v1.1'),
        findsOneWidget,
      );
      expect(find.text('Target Retention'), findsOneWidget);
      expect(find.text('90%'), findsOneWidget);
      expect(find.text('Max Stability'), findsOneWidget);
      expect(find.text('36 days'), findsOneWidget);
    });

    testWidgets('offers no Save action (nothing editable)', (tester) async {
      await pumpSettings(tester);
      await openTile(tester, 'FSRS Settings');

      expect(find.text('Save'), findsNothing);
      expect(find.text('OK'), findsOneWidget);
    });
  });
}
