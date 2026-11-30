import 'package:flutter/material.dart';

/// Warna semantik non-Tajwid (skor, lencana status, label FSRS, retensi).
///
/// Nilai terang dan gelap dipilih agar setiap warna tetap lolos WCAG AA
/// (>= 4,5:1) sebagai teks di atas `surface` maupun `surfaceContainerHighest`,
/// termasuk saat dipakai sebagai isi indikator progres. Identitas visual tetap
/// hijau/amber/merah yang sama seperti palet Verdant Sanctuary.
@immutable
class QFlowSemanticColors extends ThemeExtension<QFlowSemanticColors> {
  final Color success;
  final Color warning;
  final Color danger;
  final Color info;

  const QFlowSemanticColors({
    required this.success,
    required this.warning,
    required this.danger,
    required this.info,
  });

  static const QFlowSemanticColors light = QFlowSemanticColors(
    success: Color(0xFF166534),
    warning: Color(0xFF92400E),
    danger: Color(0xFFB4232C),
    info: Color(0xFF155E75),
  );

  static const QFlowSemanticColors dark = QFlowSemanticColors(
    success: Color(0xFF34D399),
    warning: Color(0xFFFBBF24),
    danger: Color(0xFFFDA4AF),
    info: Color(0xFF7DD3FC),
  );

  static QFlowSemanticColors of(BuildContext context) {
    return Theme.of(context).extension<QFlowSemanticColors>() ??
        (Theme.of(context).brightness == Brightness.dark ? dark : light);
  }

  @override
  QFlowSemanticColors copyWith({
    Color? success,
    Color? warning,
    Color? danger,
    Color? info,
  }) {
    return QFlowSemanticColors(
      success: success ?? this.success,
      warning: warning ?? this.warning,
      danger: danger ?? this.danger,
      info: info ?? this.info,
    );
  }

  @override
  QFlowSemanticColors lerp(
    covariant ThemeExtension<QFlowSemanticColors>? other,
    double t,
  ) {
    if (other is! QFlowSemanticColors) {
      return this;
    }
    return QFlowSemanticColors(
      success: Color.lerp(success, other.success, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      info: Color.lerp(info, other.info, t)!,
    );
  }
}
