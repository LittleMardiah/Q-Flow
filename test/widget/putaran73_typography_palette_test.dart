import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/domain/entities/qflow_content.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';
import 'package:q_flow/presentation/widgets/quran_study_widgets.dart';

double _contrastRatio(Color a, Color b) {
  final double la = a.computeLuminance();
  final double lb = b.computeLuminance();
  final double hi = la > lb ? la : lb;
  final double lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

/// Unit & widget test Putaran 73:
/// - Palet warna Tajwid Model 6 bersih (bebas coklat kusam) dan lulus kontras
///   WCAG AA >= 4.5:1 pada Sunlit Sand & Basalt Night.
/// - Tipografi Arab kanonik (`Amiri` + fallback Arab) konsisten.
/// - SnackBar mengambang di atas Floating Glass Navigation Capsule.
void main() {
  test(
    'TajwidPalette lulus kontras >= 4.5:1 di Sunlit Sand & Basalt Night',
    () {
      for (final ThemeData theme in <ThemeData>[
        QFlowTheme.light,
        QFlowTheme.dark,
      ]) {
        final ColorScheme scheme = theme.colorScheme;
        final Color bg = scheme.surface;
        for (final TajwidRule rule in TajwidRule.values) {
          if (rule == TajwidRule.none) {
            continue;
          }
          final Color fg = TajwidPalette.colorFor(scheme, rule);
          final double ratio = _contrastRatio(fg, bg);
          expect(
            ratio,
            greaterThanOrEqualTo(4.5),
            reason:
                '${rule.name} (${theme.brightness.name}) hanya '
                '${ratio.toStringAsFixed(2)}:1',
          );
        }
      }
      // Mad Thabi'i terang memakai emas hangat (#B45309), bukan coklat kusam (#92400E).
      expect(
        TajwidPalette.colorFor(QFlowTheme.light.colorScheme, TajwidRule.mad),
        const Color(0xFFA64B08),
      );
    },
  );

  test('QFlowArabicTypography dan SnackBar mengambang di atas nav capsule', () {
    final TextStyle style = QFlowArabicTypography.style(
      fontSize: 30,
      color: QFlowTheme.sInk,
    );
    expect(style.fontFamily, 'Amiri');
    expect(style.fontFamilyFallback, contains('Noto Naskh Arabic'));

    final EdgeInsets? insetLight = QFlowTheme.light.snackBarTheme.insetPadding;
    final EdgeInsets? insetDark = QFlowTheme.dark.snackBarTheme.insetPadding;
    expect(insetLight?.bottom ?? 0, greaterThanOrEqualTo(12));
    expect(insetDark?.bottom ?? 0, greaterThanOrEqualTo(12));
  });
}
