import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/presentation/pages/import_export_screen.dart';
import 'package:sqflite/sqflite.dart';

import 'db_test_utils.dart';

/// Widget tests ImportExportScreen dengan database nyata (sqflite_common_ffi).
///
/// POLA (proven) di db_test_utils.dart: SELURUH operasi DB + pumpWidget wajib
/// di dalam `tester.runAsync`, lalu `pump()`/`pump(duration)` untuk render.
/// Tanpa pumpAndSettle.
void main() {
  Future<void> pumpImportExport(WidgetTester tester, Database db) async {
    await pumpRealAsync(
      tester,
      MaterialApp(home: ImportExportScreen(db: db)),
    );
  }

  Future<void> tapAsync(
    WidgetTester tester,
    Finder finder, {
    Duration dwell = const Duration(milliseconds: 300),
    Duration settle = const Duration(milliseconds: 400),
  }) async {
    await tester.tap(finder);
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(dwell),
    );
    await tester.pump(settle);
  }

  Finder importButton() => find.widgetWithText(FilledButton, 'Import');

  String validDeckJson() {
    return jsonEncode(<String, Object?>{
      'format_version': '1.0',
      'deck_name': 'Surah Ad-Duha',
      'deck_description': 'Deck hasil import manual',
      'card_count': 1,
      'cards': <Map<String, Object?>>[
        <String, Object?>{
          'front': 'وَالضُّحَىٰ',
          'back': 'Demi waktu duha',
          'qari_id': 'qari-001',
          'harakat_preserved': true,
        },
      ],
    });
  }

  testWidgets('renders Import tab with form and Preview/Import actions',
      (tester) async {
    final Database db = await openTestDbAsync(tester);

    await pumpImportExport(tester, db);

    expect(find.text('Export'), findsOneWidget);
    expect(find.text('Import Deck'), findsOneWidget);
    expect(find.text('Deck JSON'), findsOneWidget);
    expect(find.text('Preview'), findsOneWidget);
    expect(importButton(), findsOneWidget);

    await realAsync(tester, db.close);
  });

  testWidgets('Export tab lists decks from DB', (tester) async {
    final Database db = await openTestDbAsync(tester);
    await realAsync(tester, () async {
      await insertDeck(
        db,
        id: 'deck-exp',
        name: 'Alpha Deck',
        totalCards: 3,
      );
    });

    await pumpImportExport(tester, db);

    await switchTabAsync(tester, find.text('Export'));

    expect(find.text('Export Deck'), findsOneWidget);
    expect(find.text('Format:'), findsOneWidget);
    expect(find.text('Download JSON'), findsOneWidget);

    await tester.tap(find.byType(DropdownButtonFormField<String>).first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Alpha Deck (3 cards)'), findsOneWidget);

    await tester.tap(find.text('Alpha Deck (3 cards)'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await realAsync(tester, db.close);
  });

  testWidgets('Preview rejects invalid JSON with a snackbar', (tester) async {
    final Database db = await openTestDbAsync(tester);

    await pumpImportExport(tester, db);

    await tester.enterText(find.byType(TextField).first, 'not-a-json');
    await tester.tap(find.text('Preview'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.textContaining('Invalid JSON'), findsOneWidget);

    await realAsync(tester, db.close);
  });

  testWidgets('importing valid JSON inserts deck and shows confirmation',
      (tester) async {
    final Database db = await openTestDbAsync(tester);

    await pumpImportExport(tester, db);

    await tester.enterText(find.byType(TextField).first, validDeckJson());
    await tapAsync(tester, importButton());

    expect(
      find.textContaining('Imported 1 cards into "Surah Ad-Duha"'),
      findsOneWidget,
    );

    final int deckCount = await realAsync(tester, () async {
      final List<Map<String, Object?>> rows = await db.query(
        'decks',
        where: 'name = ? AND is_deleted = 0',
        whereArgs: const <Object?>['Surah Ad-Duha'],
      );
      return rows.length;
    });
    expect(deckCount, 1);

    await realAsync(tester, db.close);
  });
}