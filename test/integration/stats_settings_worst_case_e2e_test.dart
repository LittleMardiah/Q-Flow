import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/data/repositories/study_repository_impl.dart';
import 'package:q_flow/presentation/pages/settings_screen.dart';
import 'package:q_flow/presentation/pages/study/study_screen.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:q_flow/presentation/widgets/main_scaffold.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../widget/db_test_utils.dart';

/// E2E: Stats dengan ribuan review + tanggal rusak, lalu Settings yang diubah
/// cepat sambil berpindah tab. Nilai akhir harus konsisten dan TickerMode tab
/// nonaktif tetap mati (audio/animasi berhenti).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> wait(WidgetTester tester, int milliseconds) async {
    await tester.runAsync(
      () => Future<void>.delayed(Duration(milliseconds: milliseconds)),
    );
    await tester.pump();
  }

  /// Model 6: kapsul bawah 5 tab; Stats & Settings dibuka dari header.
  Finder bottomTab(String label) {
    if (label == 'Stats') {
      return find.byKey(const ValueKey<String>('main-stats-shortcut'));
    }
    if (label == 'Settings') {
      return find.byKey(const ValueKey<String>('main-settings-shortcut'));
    }
    final String mapped = label == 'Study' ? 'Latihan' : label;
    return find.descendant(
      of: find.byKey(const ValueKey<String>('main-nav-capsule')),
      matching: find.text(mapped),
    );
  }

  Finder statsTab(String label) {
    return find.descendant(of: find.byType(TabBar), matching: find.text(label));
  }

  void useTallSurface(WidgetTester tester) {
    tester.view.physicalSize = const Size(1200, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  }

  String dateKey(DateTime day) {
    final DateTime utc = day.toUtc();
    return '${utc.year.toString().padLeft(4, '0')}-'
        '${utc.month.toString().padLeft(2, '0')}-'
        '${utc.day.toString().padLeft(2, '0')}';
  }

  testWidgets(
    'ribuan review + tanggal rusak + simpan setting cepat lintas tab tetap konsisten',
    (WidgetTester tester) async {
      useTallSurface(tester);
      final Database db = await openTestDbAsync(tester);
      addTearDown(db.close);

      // Tanggal lokal (konvensi `review_date`), dinormalisasi ke UTC-date-only.
      final DateTime today = DateTime.now();
      final DateTime end = DateTime.utc(today.year, today.month, today.day);

      await realAsync(tester, () async {
        await StudyRepositoryImpl(db).ensureSchema();
        await insertDeck(
          db,
          id: 'deck-e2e-worst',
          name: 'E2E Worst',
          totalCards: 1,
        );
        await insertCard(
          db,
          id: 'card-e2e-worst',
          deckId: 'deck-e2e-worst',
          frontText: 'الفجر',
          backText: 'dawn',
        );

        final Batch batch = db.batch();
        // 45 hari berturut-turut + 1.200 baris tambahan dalam rentang itu.
        for (int i = 0; i < 1245; i++) {
          final DateTime day = end.subtract(Duration(days: i % 45));
          batch.insert('reviews', <String, Object?>{
            'id': 'e2e-review-$i',
            'card_id': 'card-e2e-worst',
            'deck_id': 'deck-e2e-worst',
            'user_id': 'default-user',
            'review_date': dateKey(day),
            'review_datetime': day.toIso8601String(),
            'review_datetime_unix': day.millisecondsSinceEpoch ~/ 1000,
            'score': i % 6,
            'score_label': 'test',
            'time_taken_ms': 1200,
            'review_type': 'normal',
            'harakat_stripped_match': 0,
            'fsrs_stability_before': 1.0,
            'fsrs_difficulty_before': 0.5,
            'fsrs_stability_after': 2.0,
            'fsrs_difficulty_after': 0.4,
            'fsrs_next_interval_days': 1.0,
            'id_sync_status': 'local',
            'created_at': day.toIso8601String(),
            'updated_at': day.toIso8601String(),
            'created_at_unix': day.millisecondsSinceEpoch ~/ 1000,
            'updated_at_unix': day.millisecondsSinceEpoch ~/ 1000,
            'is_deleted': 0,
          });
        }
        // Baris rusak: harus dilewati, bukan menggagalkan Stats.
        for (final (String id, String value) in <(String, String)>[
          ('e2e-bad-1', ''),
          ('e2e-bad-2', 'not-a-date'),
          ('e2e-bad-3', '2026-02-30'),
          ('e2e-bad-4', '9999-12-31'),
        ]) {
          batch.insert('reviews', <String, Object?>{
            'id': id,
            'card_id': 'card-e2e-worst',
            'deck_id': 'deck-e2e-worst',
            'user_id': 'default-user',
            'review_date': value,
            'review_datetime': 'rusak',
            'review_datetime_unix': 0,
            'score': 3,
            'score_label': 'test',
            'review_type': 'normal',
            'harakat_stripped_match': 0,
            'id_sync_status': 'local',
            'created_at': 'rusak',
            'updated_at': 'rusak',
            'created_at_unix': 0,
            'updated_at_unix': 0,
            'is_deleted': 0,
          });
        }
        await batch.commit(noResult: true);
      });

      await pumpRealAsync(
        tester,
        MaterialApp(
          theme: QFlowTheme.light,
          home: MainScaffold(db: db),
        ),
        dwell: const Duration(milliseconds: 1000),
      );

      await tester.tap(bottomTab('Stats'));
      await wait(tester, 1500);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Tingkat Retensi (30 hari)'), findsOneWidget);
      expect(find.textContaining('NaN'), findsNothing);
      expect(tester.takeException(), isNull);

      Future<void> openStatsTab(String label) async {
        await tester.tap(statsTab(label));
        // Selesaikan animasi TabBarView dulu agar halaman target benar-benar
        // dibangun (dan loader-nya mulai), baru beri waktu nyata untuk DB.
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        await wait(tester, 900);
        await tester.pump();
      }

      for (final String label in <String>[
        'Belajar',
        'Retensi',
        'Faktor Kemudahan',
        'Rentetan',
        'Ringkasan',
      ]) {
        await openStatsTab(label);
        expect(tester.takeException(), isNull, reason: 'Stats tab $label');
        expect(find.textContaining('NaN'), findsNothing);
      }

      // Streak = 45 hari berturut-turut walau ada baris tanggal rusak.
      await openStatsTab('Rentetan');
      expect(find.text('Rentetan Saat Ini'), findsOneWidget);
      expect(find.text('45 hari'), findsNWidgets(2));

      // Settings: ubah preferensi lalu langsung berpindah tab berkali-kali.
      await tester.tap(bottomTab('Settings'));
      await wait(tester, 1200);
      await tester.pump(const Duration(milliseconds: 300));
      final Finder hideTranslation = find.text('Sembunyi');
      await tester.scrollUntilVisible(hideTranslation, 200);
      await tester.tap(hideTranslation);
      await tester.pump(const Duration(milliseconds: 20));

      for (int round = 0; round < 2; round++) {
        for (final String label in <String>[
          'Stats',
          'Study',
          'Home',
          'Settings',
        ]) {
          await tester.tap(bottomTab(label));
          await tester.pump(const Duration(milliseconds: 40));
        }
      }
      await wait(tester, 1800);
      await tester.pump(const Duration(milliseconds: 400));

      final List<Map<String, Object?>> rows = await realAsync(
        tester,
        () => db.query(
          'settings',
          columns: const <String>['show_translation'],
          where: 'user_id = ?',
          whereArgs: const <Object?>['default-user'],
          limit: 1,
        ),
      );
      expect(rows.first['show_translation'], 0);
      expect(tester.takeException(), isNull);

      // Tab yang tidak aktif tetap TickerMode=false; audio/animasi berhenti.
      final BuildContext studyContext = tester.element(
        find.byType(StudyScreen, skipOffstage: false),
      );
      expect(TickerMode.valuesOf(studyContext).enabled, isFalse);
      final BuildContext settingsContext = tester.element(
        find.byType(SettingsScreen, skipOffstage: false),
      );
      expect(TickerMode.valuesOf(settingsContext).enabled, isTrue);

      // Kembali ke Stats: data masih konsisten setelah badai tab. Tab internal
      // terakhir (Streak) dipertahankan; buka Overview secara eksplisit.
      await tester.tap(bottomTab('Stats'));
      await wait(tester, 1200);
      await tester.pump(const Duration(milliseconds: 300));
      await openStatsTab('Ringkasan');
      expect(find.text('Tingkat Retensi (30 hari)'), findsOneWidget);
      expect(find.textContaining('NaN'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
