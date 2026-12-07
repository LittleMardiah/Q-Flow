import 'package:flutter/material.dart';

import 'qflow_semantic_colors.dart';

/// Model 6 — Sunlit Sand / Basalt Night (bespoke editorial).
///
/// Kanvas hangat/gelap, permukaan raised, aksen Deep Celadon + Warm Terracotta.
///
/// Warna statis; mode terang/gelap dipilih melalui `brightness` & tema kutipan.
abstract final class QFlowTheme {
  // SystemUiOverlayStyle tersedia langsung dari package:flutter/material.dart
  // (bukan dart:ui); komentar ini adalah pengingat, bukan import.

  // ---------- Craft Tokens (Radius Konsentris, Gerak & Angka) ----------
  static const double cardRadius = 22.0;
  static const double panelRadius = 18.0;
  static const double controlRadius = 12.0;
  static const Duration microMotionDuration = Duration(milliseconds: 160);
  static const Curve microMotionCurve = Curves.easeOutCubic;
  static const List<FontFeature> tabularFigures = <FontFeature>[
    FontFeature.tabularFigures(),
  ];

  /// Menghitung radius sudut dalam yang konsentris secara optik terhadap
  /// [outerRadius] dan jarak/padding [inset], dengan batas bawah [minRadius].
  static double concentricRadius(
    double outerRadius,
    double inset, {
    double minRadius = 6.0,
  }) {
    final double raw = outerRadius - inset;
    return raw < minRadius ? minRadius : raw;
  }

  // ---------- Sunlit Sand (Light) ----------
  static const Color sCanvas = Color(0xFFF6F3EC); // --paper
  static const Color sRaised = Color(0xFFFCFBF7); // --paper-raised
  static const Color sTint = Color(0xFFECE7DC); // --paper-tint
  static const Color sInk = Color(0xFF181E1B); // --ink
  static const Color sInkSoft = Color(0xFF59635E); // --ink-soft
  static const Color sInkFaint = Color(0xFF89928D); // --ink-faint
  static const Color sRuleLine = Color(0x1A181E1B); // 8% rule
  static const Color sRuleStrong = Color(0x2A181E1B); // 16% rule
  static const Color sSpecular = Color(0xEEFFFFFF); // 94% white edge

  static const Color sCeladon = Color(0xFF165B49); // --celadon
  static const Color sCeladonSoft = Color(0x1A165B49); // 10% celadon-soft
  static const Color sCeladonInk = Color(0xFFFCFBF7);
  static const Color sTerra = Color(0xFFB55D35); // --terra
  static const Color sTerraSoft = Color(0x20B55D35); // 12% terra-soft

  // ---------- Basalt Night (Dark) ----------
  static const Color dCanvas = Color(0xFF0E1110); // --paper
  static const Color dRaised = Color(0xFF151A18); // --paper-raised
  static const Color dTint = Color(0xFF1C2220); // --paper-tint
  static const Color dInk = Color(0xFFF4F1EA); // --ink
  static const Color dInkSoft = Color(0xFF9FA8A3); // --ink-soft
  static const Color dInkFaint = Color(0xFF6D7772); // --ink-faint
  static const Color dRuleLine = Color(0x16F4F1EA); // 8% rule
  static const Color dRuleStrong = Color(0x2BF4F1EA); // 17% rule
  static const Color dSpecular = Color(0x10FFFFFF); // 6% white edge

  static const Color dCeladon = Color(0xFF49C99E); // --celadon
  static const Color dCeladonSoft = Color(0x2449C99E); // 14% celadon-soft
  static const Color dCeladonInk = Color(0xFF071510);
  static const Color dTerra = Color(0xFFE58E65); // --terra
  static const Color dTerraSoft = Color(0x28E58E65); // 15% terra-soft

  // Tajwid law colors: Model 6 palette (both themes)
  static const Color twIkhfa = Color(0xFFD92D20);
  static const Color twQalqalah = Color(0xFF15803D);
  static const Color twIdghamBi = Color(0xFF7E22CE);
  static const Color twIdghamBila = Color(0xFF475569);
  static const Color twIqlab = Color(0xFF0284C7);
  static const Color twMadThabii = Color(0xFFD97706);
  static const Color twMadFarqi = Color(0xFFB45309);
  static const Color twIzhar = Color(0xFF0F766E);
  static const Color twGhunnah = Color(0xFFBE185D);
  static const Color twIdghamMimi = Color(0xFF4338CA);

  // Palet lama (Verdant Sanctuary) — tetap diekspor agar file lain yang
  // mengacu padanya tidak rusak. Warna statis tidak terpengaruh tema.
  static const Color forest = Color(0xFF165B3E);
  static const Color forestDark = Color(0xFF34D399);
  static const Color emerald = Color(0xFF0F766E);
  static const Color emeraldDark = Color(0xFF2DD4BF);
  static const Color amber = Color(0xFF9A5B00);
  static const Color amberDark = Color(0xFFFBBF24);

  static ThemeData get light => _theme(
    Brightness.light,
    sCanvas,
    sRaised,
    sTint,
    sInk,
    sInkSoft,
    sInkFaint,
    sRuleLine,
    sRuleStrong,
    sSpecular,
    sCeladon,
    sCeladonSoft,
    sCeladonInk,
    sTerra,
    sTerraSoft,
  );

  static ThemeData get dark => _theme(
    Brightness.dark,
    dCanvas,
    dRaised,
    dTint,
    dInk,
    dInkSoft,
    dInkFaint,
    dRuleLine,
    dRuleStrong,
    dSpecular,
    dCeladon,
    dCeladonSoft,
    dCeladonInk,
    dTerra,
    dTerraSoft,
  );

  static ThemeData _theme(
    Brightness brightness,
    Color canvas,
    Color raised,
    Color tint,
    Color ink,
    Color inkSoft,
    Color inkFaint,
    Color ruleLine,
    Color ruleStrong,
    Color specular,
    Color celadon,
    Color celadonSoft,
    Color celadonInk,
    Color terra,
    Color terraSoft,
  ) {
    final bool isDark = brightness == Brightness.dark;
    final ColorScheme cs = ColorScheme.fromSeed(
      seedColor: celadon,
      brightness: brightness,
      primary: celadon,
      onPrimary: celadonInk,
      primaryContainer: isDark
          ? const Color(0xFF133A2E)
          : const Color(0xFFD6E9E2),
      onPrimaryContainer: isDark
          ? const Color(0xFFDCF6EC)
          : const Color(0xFF0A2E24),
      secondary: terra,
      secondaryContainer: isDark
          ? const Color(0xFF3D2418)
          : const Color(0xFFF3DDD2),
      onSecondaryContainer: isDark
          ? const Color(0xFFFCE4D8)
          : const Color(0xFF471F0E),
      surface: canvas,
      onSurface: ink,
      surfaceContainerLowest: isDark ? const Color(0xFF0B0E0D) : raised,
      surfaceContainerLow: isDark ? raised : const Color(0xFFF9F7F1),
      surfaceContainer: isDark
          ? const Color(0xFF181E1C)
          : const Color(0xFFF1ECE3),
      surfaceContainerHigh: isDark
          ? const Color(0xFF1A201E)
          : const Color(0xFFEEE9DF),
      surfaceContainerHighest: tint,
      onSurfaceVariant: inkSoft,
      outline: inkSoft,
      outlineVariant: ruleLine,
      error: isDark ? const Color(0xFFFB7185) : const Color(0xFFB4232C),
      onError: isDark ? const Color(0xFF071510) : const Color(0xFFFFFFFF),
    );

    // Tipografi global sengaja dipertahankan pada skala V001 agar tata letak
    // layar lama (Study, Tajwid, Review) tidak bergeser. Karakter editorial
    // Model 6 diterapkan lokal pada widget Model 6 (hero, metrik, mushaf).
    final TextTheme text = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: cs,
    ).textTheme.apply(bodyColor: ink, displayColor: ink);

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: cs,
      scaffoldBackgroundColor: canvas,
      canvasColor: canvas,
      textTheme: text,
      extensions: <ThemeExtension<dynamic>>[
        isDark ? QFlowSemanticColors.dark : QFlowSemanticColors.light,
        QFlowModel6PaletteExtension(
          brightness,
          canvas,
          raised,
          tint,
          ink,
          inkSoft,
          inkFaint,
          ruleLine,
          ruleStrong,
          specular,
          celadon,
          celadonSoft,
          celadonInk,
          terra,
          terraSoft,
        ),
      ],
      appBarTheme: AppBarThemeData(
        backgroundColor: canvas,
        foregroundColor: ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: ink,
          fontSize: 20,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.2,
        ),
      ),
      cardTheme: CardThemeData(
        color: raised,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: const EdgeInsets.only(bottom: 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(cardRadius),
          side: BorderSide(color: ruleLine),
        ),
      ),

      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: celadon,
          foregroundColor: celadonInk,
          minimumSize: const Size(0, 48),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(15)),
          ),
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: ink,
          side: BorderSide(color: ruleStrong),
          minimumSize: const Size(0, 46),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(999)),
          ),
          textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: celadon,
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: celadon,
        textColor: ink,
        subtitleTextStyle: TextStyle(color: inkSoft, fontSize: 12.5),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        type: BottomNavigationBarType.fixed,
        backgroundColor: canvas,
        selectedItemColor: celadon,
        unselectedItemColor: inkSoft,
        elevation: 0,
        showUnselectedLabels: true,
        selectedLabelStyle: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
        unselectedLabelStyle: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: raised,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: raised,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        titleTextStyle: TextStyle(
          color: ink,
          fontSize: 20,
          fontWeight: FontWeight.w700,
        ),
        contentTextStyle: TextStyle(color: inkSoft, fontSize: 14, height: 1.45),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: isDark
            ? const Color(0xFF1E2925)
            : const Color(0xFF163026),
        contentTextStyle: const TextStyle(
          color: Color(0xFFF6F3EC),
          fontWeight: FontWeight.w600,
        ),
        behavior: SnackBarBehavior.floating,
        insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      dividerTheme: DividerThemeData(color: ruleLine, thickness: 1, space: 1),

      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: tint,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: ruleLine),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: ruleLine),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: celadon, width: 1.4),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: celadon),
      materialTapTargetSize: MaterialTapTargetSize.padded,

      splashColor: celadon.withValues(alpha: 0.08),
      highlightColor: celadon.withValues(alpha: 0.04),
    );
  }
}

/// Warna per-muka statis Model 6, tersedia via `Theme.of(context).extension<>`.
class QFlowModel6PaletteExtension
    extends ThemeExtension<QFlowModel6PaletteExtension> {
  final Brightness brightness;
  final Color canvas;
  final Color raised;
  final Color tint;
  final Color ink;
  final Color inkSoft;
  final Color inkFaint;
  final Color ruleLine;
  final Color ruleStrong;
  final Color specular;
  final Color celadon;
  final Color celadonSoft;
  final Color celadonInk;
  final Color terra;
  final Color terraSoft;

  const QFlowModel6PaletteExtension(
    this.brightness,
    this.canvas,
    this.raised,
    this.tint,
    this.ink,
    this.inkSoft,
    this.inkFaint,
    this.ruleLine,
    this.ruleStrong,
    this.specular,
    this.celadon,
    this.celadonSoft,
    this.celadonInk,
    this.terra,
    this.terraSoft,
  );

  @override
  QFlowModel6PaletteExtension copyWith({
    Brightness? brightness,
    Color? canvas,
    Color? raised,
    Color? tint,
    Color? ink,
    Color? inkSoft,
    Color? inkFaint,
    Color? ruleLine,
    Color? ruleStrong,
    Color? specular,
    Color? celadon,
    Color? celadonSoft,
    Color? celadonInk,
    Color? terra,
    Color? terraSoft,
  }) {
    return QFlowModel6PaletteExtension(
      brightness ?? this.brightness,
      canvas ?? this.canvas,
      raised ?? this.raised,
      tint ?? this.tint,
      ink ?? this.ink,
      inkSoft ?? this.inkSoft,
      inkFaint ?? this.inkFaint,
      ruleLine ?? this.ruleLine,
      ruleStrong ?? this.ruleStrong,
      specular ?? this.specular,
      celadon ?? this.celadon,
      celadonSoft ?? this.celadonSoft,
      celadonInk ?? this.celadonInk,
      terra ?? this.terra,
      terraSoft ?? this.terraSoft,
    );
  }

  @override
  QFlowModel6PaletteExtension lerp(
    ThemeExtension<QFlowModel6PaletteExtension>? other,
    double t,
  ) {
    if (other is! QFlowModel6PaletteExtension) {
      return this;
    }
    return QFlowModel6PaletteExtension(
      t < 0.5 ? brightness : other.brightness,
      Color.lerp(canvas, other.canvas, t) ?? canvas,
      Color.lerp(raised, other.raised, t) ?? raised,
      Color.lerp(tint, other.tint, t) ?? tint,
      Color.lerp(ink, other.ink, t) ?? ink,
      Color.lerp(inkSoft, other.inkSoft, t) ?? inkSoft,
      Color.lerp(inkFaint, other.inkFaint, t) ?? inkFaint,
      Color.lerp(ruleLine, other.ruleLine, t) ?? ruleLine,
      Color.lerp(ruleStrong, other.ruleStrong, t) ?? ruleStrong,
      Color.lerp(specular, other.specular, t) ?? specular,
      Color.lerp(celadon, other.celadon, t) ?? celadon,
      Color.lerp(celadonSoft, other.celadonSoft, t) ?? celadonSoft,
      Color.lerp(celadonInk, other.celadonInk, t) ?? celadonInk,
      Color.lerp(terra, other.terra, t) ?? terra,
      Color.lerp(terraSoft, other.terraSoft, t) ?? terraSoft,
    );
  }
}

/// Builder halaman Model 6: fade + micro-slide. Dipakai langsung di
/// `MaterialPageRoute` melalui parameternya, bukan via `PageTransitionsTheme`.
class Model6PageTransitions {
  const Model6PageTransitions();

  Widget build(Curve pageCurve, Widget child) {
    return FadeTransition(
      opacity: CurvedAnimation(
        parent: AlwaysStoppedAnimation(1.0),
        curve: pageCurve,
      ),
      child: SlideTransition(
        position: Tween<Offset>(begin: const Offset(0.025, 0), end: Offset.zero)
            .animate(
              CurvedAnimation(
                parent: AlwaysStoppedAnimation(1.0),
                curve: pageCurve,
              ),
            ),
        child: child,
      ),
    );
  }
}
