import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/presentation/pages/settings_screen.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:q_flow/presentation/widgets/main_scaffold.dart';

/// Putaran 81 — regresi hit-test tombol `⚙ Setelan` di header (Chrome/Web).
///
/// Gejala lapangan: di Chrome/localhost tombol Setelan sering tidak merespons
/// dan baru bisa ditekan setelah pengguna melakukan zoom/perubahan skala.
/// Test ini mengunci tiga syarat yang membuat ketukan **pertama** gagal:
///
/// 1. kotak ketuk minimal 48×48 dp dan kotak yang dilukis = kotak yang
///    di-hit-test (`IconButton` compact hanya melukis 40×40);
/// 2. tombol tidak menempel tepi kanan viewport, tempat scrollbar dokumen
///    Chrome muncul dan menelan pointer;
/// 3. hit-test di titik tengah tombol benar-benar mengenai tombol itu, bukan
///    judul/`AnimatedSwitcher`/layer tab lain di atasnya.
void main() {
  const Key settingsKey = ValueKey<String>('main-settings-shortcut');
  const Key statsKey = ValueKey<String>('main-stats-shortcut');

  void useViewport(WidgetTester tester, Size logical) {
    tester.view.physicalSize = logical;
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  }

  Future<void> pumpHeader(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(theme: QFlowTheme.light, home: const MainScaffold(db: null)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 240));
  }

  /// Titik tengah tombol harus menjadi target hit-test (bukti tidak ada
  /// widget lain yang menutupi area ketuknya).
  void expectTopmostHit(WidgetTester tester, Finder finder) {
    final RenderObject target = tester.renderObject(finder);
    final HitTestResult result = HitTestResult();
    tester.binding.hitTestInView(
      result,
      tester.getCenter(finder),
      tester.view.viewId,
    );
    expect(
      result.path.map((HitTestEntry entry) => entry.target),
      contains(target),
      reason: 'titik tengah tombol harus menjadi target hit-test teratas',
    );
  }

  void expectHeaderActionGeometry(
    WidgetTester tester,
    Size viewport,
    Finder finder,
  ) {
    final Rect rect = tester.getRect(finder);
    expect(rect.width, greaterThanOrEqualTo(48));
    expect(rect.height, greaterThanOrEqualTo(48));
    expect(rect.left, greaterThanOrEqualTo(0));
    expect(rect.top, greaterThanOrEqualTo(0));
    // Sisi kanan menyisakan jarak dari tepi viewport agar tidak berada di
    // bawah scrollbar dokumen Chrome (≈15 dp) dan tetap bisa diklik.
    expect(rect.right, lessThanOrEqualTo(viewport.width - 8));
    expect(rect.bottom, lessThanOrEqualTo(viewport.height));

    final Rect statsRect = tester.getRect(find.byKey(statsKey));
    expect(
      rect.overlaps(statsRect),
      isFalse,
      reason: 'aksi Setelan tidak boleh bertumpuk dengan aksi Statistik',
    );
  }

  Future<void> expectFirstClickOpensSettings(
    WidgetTester tester,
    Finder settings,
  ) async {
    // Ketukan pertama, tanpa zoom/resize pemicu apa pun.
    await tester.tap(settings);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 240));

    expect(find.byType(SettingsScreen), findsOneWidget);
    expect(find.text('APPEARANCE'), findsOneWidget);
    expect(tester.takeException(), isNull);
  }

  for (final Size viewport in <Size>[
    Size(360, 800),
    Size(392, 850),
    Size(1280, 800),
  ]) {
    testWidgets('klik pertama Setelan membuka SettingsScreen di '
        '${viewport.width.toInt()}x${viewport.height.toInt()} tanpa zoom', (
      WidgetTester tester,
    ) async {
      useViewport(tester, viewport);
      await pumpHeader(tester);

      final Finder settings = find.byKey(settingsKey);
      expect(settings, findsOneWidget);
      expectHeaderActionGeometry(tester, viewport, settings);
      expectTopmostHit(tester, settings);

      await expectFirstClickOpensSettings(tester, settings);
    });
  }

  testWidgets('klik di titik tengah tombol Setelan (tanpa finder) tetap '
      'membuka SettingsScreen', (WidgetTester tester) async {
    useViewport(tester, const Size(392, 850));
    await pumpHeader(tester);

    final Offset center = tester.getCenter(find.byKey(settingsKey));
    await tester.tapAt(center);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 240));

    expect(find.text('APPEARANCE'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('layar sempit + teks 1.4x: Setelan tetap 48 dp dan terbuka '
      'pada klik pertama', (WidgetTester tester) async {
    useViewport(tester, const Size(320, 720));
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(1.4)),
        child: MaterialApp(
          theme: QFlowTheme.light,
          home: const MainScaffold(db: null),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 240));

    final Finder settings = find.byKey(settingsKey);
    expect(find.byKey(const ValueKey<String>('main-ayn-menu')), findsOneWidget);
    expectHeaderActionGeometry(tester, const Size(320, 720), settings);
    expectTopmostHit(tester, settings);

    await expectFirstClickOpensSettings(tester, settings);
  });

  testWidgets('dari tab Quran (ayat sudah tampil) klik pertama Setelan tetap '
      'membuka SettingsScreen', (WidgetTester tester) async {
    useViewport(tester, const Size(360, 800));
    await pumpHeader(tester);

    await tester.tap(find.byKey(const ValueKey<String>('main-nav-quran')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 240));
    expect(find.text('Quran'), findsWidgets);

    final Finder settings = find.byKey(settingsKey);
    expectHeaderActionGeometry(tester, const Size(360, 800), settings);
    expectTopmostHit(tester, settings);

    await expectFirstClickOpensSettings(tester, settings);
  });

  testWidgets('perubahan ukuran viewport (zoom/resize) mempertahankan kotak '
      'ketuk 48 dp di dalam layar', (WidgetTester tester) async {
    useViewport(tester, const Size(360, 800));
    await pumpHeader(tester);

    // Simulasi zoom/resize Chrome: viewport mengecil lalu membesar.
    tester.view.physicalSize = const Size(1280, 800);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 240));

    final Finder settings = find.byKey(settingsKey);
    expectHeaderActionGeometry(tester, const Size(1280, 800), settings);
    expectTopmostHit(tester, settings);

    await expectFirstClickOpensSettings(tester, settings);
  });
}
