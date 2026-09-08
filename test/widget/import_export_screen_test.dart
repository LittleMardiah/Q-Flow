import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/import_export_repository_impl.dart';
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

  testWidgets('import with conflicting deck name shows Merge/Skip/Overwrite '
      'dialog (TD-QF-016)', (tester) async {
    final Database db = await openTestDbAsync(tester);
    await realAsync(tester, () async {
      await ImportExportRepositoryImpl(db).importDeckFromJson(
        validDeckJson(),
        null,
      );
    });

    await pumpImportExport(tester, db);
    await tester.enterText(find.byType(TextField).first, validDeckJson());
    await tapAsync(tester, importButton());

    expect(find.text('Deck name already exists'), findsOneWidget);
    expect(find.text('Merge'), findsOneWidget);
    expect(find.text('Skip'), findsOneWidget);
    expect(find.text('Overwrite'), findsOneWidget);

    await realAsync(tester, db.close);
  });

  testWidgets('conflict dialog Skip cancels import, deck untouched',
      (tester) async {
    final Database db = await openTestDbAsync(tester);
    await realAsync(tester, () async {
      await ImportExportRepositoryImpl(db).importDeckFromJson(
        validDeckJson(),
        null,
      );
    });

    await pumpImportExport(tester, db);
    await tester.enterText(find.byType(TextField).first, validDeckJson());
    await tapAsync(tester, importButton());

    await tester.tap(find.text('Skip'));
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.textContaining('Import skipped'), findsOneWidget);

    final int activeDeckCount = await realAsync(tester, () async {
      final List<Map<String, Object?>> rows = await db.query(
        'decks',
        where: 'name = ? AND is_deleted = 0',
        whereArgs: const <Object?>['Surah Ad-Duha'],
      );
      return rows.length;
    });
    final int activeCardCount = await realAsync(tester, () async {
      final List<Map<String, Object?>> rows = await db.rawQuery(
        'SELECT COUNT(*) AS c FROM cards c '
        'JOIN decks d ON d.id = c.deck_id '
        'WHERE d.name = ? AND c.is_deleted = 0 AND d.is_deleted = 0',
        const <Object?>['Surah Ad-Duha'],
      );
      return Sqflite.firstIntValue(rows) ?? 0;
    });
    expect(activeDeckCount, 1);
    expect(activeCardCount, 1, reason: 'skip tidak boleh menambah card');

    await realAsync(tester, db.close);
  });

  testWidgets('conflict dialog Merge adds cards to the existing deck',
      (tester) async {
    final Database db = await openTestDbAsync(tester);
    await realAsync(tester, () async {
      await ImportExportRepositoryImpl(db).importDeckFromJson(
        validDeckJson(),
        null,
      );
    });

    await pumpImportExport(tester, db);
    await tester.enterText(find.byType(TextField).first, validDeckJson());
    await tapAsync(tester, importButton());

    await tester.tap(find.text('Merge'));
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pump(const Duration(milliseconds: 400));

    expect(
      find.textContaining('Imported 1 cards into "Surah Ad-Duha". (merge)'),
      findsOneWidget,
    );

    final int activeDeckCount = await realAsync(tester, () async {
      final List<Map<String, Object?>> rows = await db.query(
        'decks',
        where: 'name = ? AND is_deleted = 0',
        whereArgs: const <Object?>['Surah Ad-Duha'],
      );
      return rows.length;
    });
    final int activeCardCount = await realAsync(tester, () async {
      final List<Map<String, Object?>> rows = await db.rawQuery(
        'SELECT COUNT(*) AS c FROM cards c '
        'JOIN decks d ON d.id = c.deck_id '
        'WHERE d.name = ? AND c.is_deleted = 0 AND d.is_deleted = 0',
        const <Object?>['Surah Ad-Duha'],
      );
      return Sqflite.firstIntValue(rows) ?? 0;
    });
    expect(activeDeckCount, 1, reason: 'merge harus menambah card ke deck sama');
    expect(activeCardCount, 2);

    await realAsync(tester, db.close);
  });

  testWidgets('conflict dialog Overwrite deletes old deck then imports new '
      'deck (TD-QF-016)', (tester) async {
    final Database db = await openTestDbAsync(tester);
    String? oldDeckId;
    await realAsync(tester, () async {
      final ImportExportResult result =
          await ImportExportRepositoryImpl(db).importDeckFromJson(
        validDeckJson(),
        null,
      );
      oldDeckId = result.deckId;
    });

    await pumpImportExport(tester, db);
    await tester.enterText(find.byType(TextField).first, validDeckJson());
    await tapAsync(tester, importButton());

    await tester.tap(find.text('Overwrite'));
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pump(const Duration(milliseconds: 400));

    expect(
      find.textContaining('Imported 1 cards into "Surah Ad-Duha". (overwrite)'),
      findsOneWidget,
    );

    final Map<String, Object?> versioned = await realAsync(tester, () async {
      final int oldActive = Sqflite.firstIntValue(
        await db.rawQuery(
          "SELECT COUNT(*) FROM decks WHERE id = '$oldDeckId' AND is_deleted = 0",
        ),
      )!;
      final int newActive = Sqflite.firstIntValue(
        await db.rawQuery(
          "SELECT COUNT(*) FROM decks WHERE name = 'Surah Ad-Duha' AND is_deleted = 0",
        ),
      )!;
      return <String, Object?>{'oldActive': oldActive, 'newActive': newActive};
    });
    expect(versioned['oldActive'], 0, reason: 'deck lama harus soft-deleted');
    expect(versioned['newActive'], 1);

    await realAsync(tester, db.close);
  });

  testWidgets('Export tab supports CSV formatting (TD-QF-015)', (tester) async {
    final Database db = await openTestDbAsync(tester);
    await realAsync(tester, () async {
      await ImportExportRepositoryImpl(db).importDeckFromJson(
        validDeckJson(),
        null,
      );
    });

    await pumpImportExport(tester, db);
    await switchTabAsync(tester, find.text('Export'));

    await tester.tap(find.byType(DropdownButtonFormField<String>).first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Surah Ad-Duha (1 cards)'), findsOneWidget);
    await tester.tap(find.text('Surah Ad-Duha (1 cards)'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.byType(DropdownButtonFormField<String>).at(1));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('CSV').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Download CSV'), findsOneWidget);
    expect(
      find.textContaining('front_text,back_text,qari_id'),
      findsOneWidget,
    );

    await realAsync(tester, db.close);
  });
}