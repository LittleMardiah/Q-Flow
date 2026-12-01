import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/audio/qari_profiles.dart';
import 'package:q_flow/data/datasources/local/database_init.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:q_flow/presentation/widgets/qari_selector_widget.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'db_test_utils.dart';

/// Putaran 68: pemilih Qari yang sudah ada harus mengenali dua Qari resmi
/// (Alafasy & Maher) dan meneruskan id yang tepat tanpa UI baru.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('selector lists both official qaris and reports the tapped id', (
    WidgetTester tester,
  ) async {
    final Database db = await openTestDbAsync(tester);
    await realAsync(tester, () => DatabaseInit.ensureCanonicalQaris(db));

    final List<String> selected = <String>[];
    await pumpAsync(
      tester,
      MaterialApp(
        theme: QFlowTheme.light,
        home: Scaffold(
          body: QariSelectorWidget(
            db: db,
            currentQariId: QariProfiles.alafasy.id,
            onQariSelected: selected.add,
          ),
        ),
      ),
      dwell: const Duration(milliseconds: 600),
    );

    expect(find.text('Mishary Rashid Alafasy'), findsOneWidget);
    expect(find.text('Maher Al Muaiqly'), findsOneWidget);

    await tester.tap(find.text('Maher Al Muaiqly'));
    await tester.pump();
    expect(selected, <String>[QariProfiles.maher.id]);

    await realAsync(tester, db.close);
  });

  testWidgets('seeding official qaris is additive and idempotent', (
    WidgetTester tester,
  ) async {
    final Database db = await openTestDbAsync(tester);
    final List<Map<String, Object?>> before = await realAsync(
      tester,
      () => db.query('qaris', columns: <String>['id']),
    );
    expect(before, hasLength(3), reason: 'tiga Qari legacy dari skema V001');

    await realAsync(tester, () => DatabaseInit.ensureCanonicalQaris(db));
    await realAsync(tester, () => DatabaseInit.ensureCanonicalQaris(db));

    final List<Map<String, Object?>> rows = await realAsync(
      tester,
      () => db.query(
        'qaris',
        columns: <String>['id', 'name', 'is_active', 'is_deleted'],
        orderBy: 'id ASC',
      ),
    );
    expect(rows, hasLength(5));
    final Map<String, Map<String, Object?>> byId =
        <String, Map<String, Object?>>{
          for (final Map<String, Object?> row in rows)
            row['id']! as String: row,
        };
    for (final QariProfile profile in QariProfiles.official) {
      expect(byId[profile.id], isNotNull, reason: profile.id);
      expect(byId[profile.id]!['name'], profile.name);
      expect(byId[profile.id]!['is_active'], 1);
      expect(byId[profile.id]!['is_deleted'], 0);
    }

    await realAsync(tester, db.close);
  });
}
