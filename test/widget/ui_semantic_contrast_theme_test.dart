import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/presentation/theme/qflow_semantic_colors.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';

double _contrast(Color a, Color b) {
  final double la = a.computeLuminance();
  final double lb = b.computeLuminance();
  final double hi = la > lb ? la : lb;
  final double lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

Color _over(Color foreground, Color background, double alpha) {
  return Color.alphaBlend(foreground.withValues(alpha: alpha), background);
}

void _expectContrast(
  Color foreground,
  Color background,
  double minimum,
  String label,
) {
  final double ratio = _contrast(foreground, background);
  expect(
    ratio,
    greaterThanOrEqualTo(minimum),
    reason: '$label hanya ${ratio.toStringAsFixed(2)}:1',
  );
}

void main() {
  final Map<String, ThemeData> themes = <String, ThemeData>{
    'terang': QFlowTheme.light,
    'gelap': QFlowTheme.dark,
  };

  for (final MapEntry<String, ThemeData> entry in themes.entries) {
    final ColorScheme scheme = entry.value.colorScheme;
    final QFlowSemanticColors semantic = entry.value
        .extension<QFlowSemanticColors>()!;

    test('teks sekunder ${entry.key} >= 4.5:1 di semua permukaan', () {
      for (final Color background in <Color>[
        scheme.surface,
        scheme.surfaceContainerLow,
        scheme.surfaceContainer,
        scheme.surfaceContainerHigh,
        scheme.surfaceContainerHighest,
      ]) {
        _expectContrast(
          scheme.onSurfaceVariant,
          background,
          _backgroundMinimum(background),
          'onSurfaceVariant di ${background.toARGB32().toRadixString(16)} '
          '(${entry.key})',
        );
      }
    });

    test('teks utama ${entry.key} >= 4.5:1 di semua permukaan', () {
      for (final Color background in <Color>[
        scheme.surface,
        scheme.surfaceContainer,
        scheme.surfaceContainerHigh,
        scheme.surfaceContainerHighest,
      ]) {
        _expectContrast(
          scheme.onSurface,
          background,
          4.5,
          'onSurface (${entry.key})',
        );
      }
    });

    test('lencana status ${entry.key} >= 4.5:1', () {
      final List<(String, Color, Color)> pairs = <(String, Color, Color)>[
        ('Terhafal', scheme.onPrimaryContainer, scheme.primaryContainer),
        ('Perlu diulang', scheme.onErrorContainer, scheme.errorContainer),
        ('Fokus', scheme.onTertiaryContainer, scheme.tertiaryContainer),
        ('Catatan', scheme.onSecondaryContainer, scheme.secondaryContainer),
        (
          'Tanpa status',
          scheme.onSurfaceVariant,
          scheme.surfaceContainerHighest,
        ),
      ];
      for (final (String label, Color fg, Color bg) in pairs) {
        _expectContrast(fg, bg, 4.5, 'lencana $label (${entry.key})');
      }
    });

    test('warna semantik skor ${entry.key} >= 4.5:1', () {
      final Map<String, Color> accents = <String, Color>{
        'Sangat Ingat': semantic.success,
        'Cukup Ingat': semantic.warning,
        'Masih Tidak Ingat': semantic.danger,
        'Info FSRS': semantic.info,
      };
      for (final MapEntry<String, Color> accent in accents.entries) {
        for (final Color background in <Color>[
          scheme.surface,
          scheme.surfaceContainerHighest,
        ]) {
          _expectContrast(
            accent.value,
            background,
            4.5,
            '${accent.key} (${entry.key})',
          );
        }
        // Garis tepi lencana berwarna tetap terlihat di atas latar tint 12%.
        _expectContrast(
          accent.value,
          _over(accent.value, scheme.surface, 0.12),
          3,
          'tepi ${accent.key} (${entry.key})',
        );
      }
    });

    test('indikator progres ${entry.key} >= 3:1', () {
      _expectContrast(
        scheme.primary,
        scheme.surfaceContainerHighest,
        3,
        'progres utama (${entry.key})',
      );
      for (final MapEntry<String, Color> accent in <String, Color>{
        'Easy': semantic.success,
        'Normal': semantic.warning,
        'Hard': semantic.danger,
      }.entries) {
        _expectContrast(
          accent.value,
          _over(accent.value, scheme.surface, 0.15),
          3,
          'track ${accent.key} (${entry.key})',
        );
      }
    });

    test('garis batas kontrol ${entry.key} >= 3:1', () {
      _expectContrast(
        scheme.outline,
        scheme.surface,
        3,
        'outline di surface (${entry.key})',
      );
    });
  }

  test('kedua tema mendaftarkan palet semantik yang berbeda', () {
    final QFlowSemanticColors light = QFlowTheme.light
        .extension<QFlowSemanticColors>()!;
    final QFlowSemanticColors dark = QFlowTheme.dark
        .extension<QFlowSemanticColors>()!;
    expect(light.success, isNot(dark.success));
    expect(light.warning, isNot(dark.warning));
    expect(light.danger, isNot(dark.danger));
    expect(light.info, isNot(dark.info));
    expect(
      QFlowSemanticColors.light.lerp(QFlowSemanticColors.dark, 0.5).success,
      isNot(light.success),
    );
  });

  testWidgets('progres & teks sekunder memakai warna tema saat dirender', (
    WidgetTester tester,
  ) async {
    for (final MapEntry<String, ThemeData> entry in themes.entries) {
      await tester.pumpWidget(
        MaterialApp(
          theme: entry.value,
          home: const Scaffold(
            body: Column(
              children: <Widget>[
                LinearProgressIndicator(value: 0.4, minHeight: 6),
                Text('Status: Terhafal'),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final BuildContext context = tester.element(find.byType(Scaffold));
      final Color progress =
          ProgressIndicatorTheme.of(context).color ??
          Theme.of(context).colorScheme.primary;
      final Color secondary = Theme.of(context).colorScheme.onSurfaceVariant;
      _expectContrast(
        progress,
        Theme.of(context).colorScheme.surfaceContainerHighest,
        3,
        'progres ter-render (${entry.key})',
      );
      _expectContrast(
        secondary,
        Theme.of(context).colorScheme.surface,
        4.5,
        'teks sekunder ter-render (${entry.key})',
      );
    }
  });
}

/// Surface terang/gelap ekstrem tetap menuntut 4,5:1; permukaan kontainer yang
/// lebih dekat ke teks diberi margin yang sama agar tidak ada pengecualian
/// tersembunyi saat tema berubah.
double _backgroundMinimum(Color background) => 4.5;
