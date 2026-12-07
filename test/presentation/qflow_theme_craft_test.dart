import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_flow/presentation/theme/qflow_theme.dart';

/// Unit test Putaran 87 — token craft QFlowTheme:
/// radius konsentris, angka tabular, gerak mikro ringan, dan kartu tenang.
void main() {
  group('QFlowTheme craft tokens', () {
    test(
      'concentricRadius menghitung outer - inset dan menghormati batas bawah',
      () {
        expect(QFlowTheme.concentricRadius(22, 13), 9.0);
        expect(QFlowTheme.concentricRadius(22, 16, minRadius: 8), 8.0);
        expect(QFlowTheme.concentricRadius(14, 12, minRadius: 6), 6.0);
        expect(QFlowTheme.concentricRadius(24, 4), 20.0);
      },
    );

    test('tabularFigures mengaktifkan FontFeature.tabularFigures', () {
      expect(
        QFlowTheme.tabularFigures,
        contains(const FontFeature.tabularFigures()),
      );
    });

    test('microMotionDuration tetap sigap untuk perangkat low-range', () {
      expect(
        QFlowTheme.microMotionDuration.inMilliseconds,
        inInclusiveRange(120, 200),
      );
      expect(QFlowTheme.microMotionCurve, Curves.easeOutCubic);
    });

    test(
      'kartu tema terang dan gelap tenang (elevation 0, radius konsisten)',
      () {
        for (final ThemeData theme in <ThemeData>[
          QFlowTheme.light,
          QFlowTheme.dark,
        ]) {
          expect(theme.cardTheme.elevation, 0);
          final RoundedRectangleBorder shape =
              theme.cardTheme.shape! as RoundedRectangleBorder;
          expect(
            shape.borderRadius,
            BorderRadius.circular(QFlowTheme.cardRadius),
          );
        }
      },
    );
  });
}
