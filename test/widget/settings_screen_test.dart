import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/presentation/pages/import_export_screen.dart';
import 'package:q_flow/presentation/pages/settings_screen.dart';

/// Widget tests SettingsScreen (jalur db:null) — tanpa operasi DB ffi, tapi
/// tetap memakai pola pump + durasi tetap (tanpa pumpAndSettle) agar
/// konsisten dengan seluruh suite hardening. List item di bagian bawah
/// ListView di-scroll dulu sebelum diassert/di-tap (lazy build).
void main() {
  Future<void> pumpSettings(WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: SettingsScreen(db: null)));
    await tester.pump(const Duration(milliseconds: 300));
  }

  Future<void> openTile(WidgetTester tester, String title) async {
    final Finder tile = find.widgetWithText(ListTile, title);
    await tester.scrollUntilVisible(tile, 150);
    await tester.ensureVisible(tile);
    await tester.pump();
    await tester.tap(tile);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  Future<void> navigate(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('renders settings groups with default values', (tester) async {
    await pumpSettings(tester);

    expect(find.text('APPEARANCE'), findsOneWidget);
    expect(find.text('Language'), findsOneWidget);
    expect(find.text('id'), findsOneWidget);
    expect(find.text('Theme'), findsOneWidget);
    expect(find.text('light'), findsOneWidget);
    expect(find.text('FSRS Settings'), findsOneWidget);
    expect(find.text('90% retention · 36 days'), findsOneWidget);
    expect(find.text('Audio Settings'), findsOneWidget);
    expect(find.text('64 kbps · Autoplay on · Waveform on'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('Device Tier'), 150);
    await tester.pump();
    expect(find.text('Device Tier'), findsOneWidget);
    expect(find.text('Unknown'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('About Q-Flow'), 150);
    await tester.pump();
    expect(find.text('Export Deck'), findsOneWidget);
    expect(find.text('Import Deck'), findsOneWidget);
    expect(find.text('About Q-Flow'), findsOneWidget);
  });

  testWidgets('Language tile opens modal with 3 options and preview', (
    tester,
  ) async {
    await pumpSettings(tester);
    await openTile(tester, 'Language');

    expect(find.text('Bahasa Indonesia'), findsOneWidget);
    expect(find.text('English'), findsOneWidget);
    expect(find.text('العربية'), findsOneWidget);
    expect(find.text('Preview'), findsOneWidget);
    expect(find.text('Save'), findsOneWidget);
    expect(find.text('Cancel'), findsOneWidget);
  });

  testWidgets('Export Deck navigates to ImportExportScreen', (tester) async {
    await pumpSettings(tester);
    await openTile(tester, 'Export Deck');
    await navigate(tester);

    expect(find.byType(ImportExportScreen), findsOneWidget);
    expect(find.text('Import / Export'), findsOneWidget);
  });

  testWidgets('About Q-Flow shows real app information', (tester) async {
    await pumpSettings(tester);
    await openTile(tester, 'About Q-Flow');

    expect(find.widgetWithText(AlertDialog, 'About Q-Flow'), findsOneWidget);
    expect(find.textContaining('offline-first'), findsOneWidget);
    expect(find.text('Tutup'), findsOneWidget);
  });
}
