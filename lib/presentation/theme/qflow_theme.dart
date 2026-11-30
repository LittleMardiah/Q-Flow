import 'package:flutter/material.dart';

import 'qflow_semantic_colors.dart';

/// Verdant Sanctuary palette from docs/QFlow_prototype.html.
///
/// Satu sumber warna untuk mode terang/gelap agar kontras teks tetap nyaman
/// dibaca dan tidak ada warna hardcoded yang saling bertabrakan.
abstract final class QFlowTheme {
  static const Color forest = Color(0xFF165B3E);
  static const Color forestDark = Color(0xFF34D399);
  static const Color emerald = Color(0xFF0F766E);
  static const Color emeraldDark = Color(0xFF2DD4BF);
  static const Color amber = Color(0xFF9A5B00);
  static const Color amberDark = Color(0xFFFBBF24);

  static ThemeData get light => _build(Brightness.light);
  static ThemeData get dark => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final bool isDark = brightness == Brightness.dark;

    final Color surface = isDark
        ? const Color(0xFF0C1712)
        : const Color(0xFFF1F7F3);
    final Color surfaceLowest = isDark
        ? const Color(0xFF13241C)
        : const Color(0xFFFFFFFF);
    final Color surfaceLow = isDark
        ? const Color(0xFF101F19)
        : const Color(0xFFF7FBF8);
    final Color surfaceContainer = isDark
        ? const Color(0xFF1B3127)
        : const Color(0xFFE4EFE8);
    final Color surfaceHigh = isDark
        ? const Color(0xFF223D30)
        : const Color(0xFFDCE9E1);
    final Color surfaceHighest = isDark
        ? const Color(0xFF2A4A3A)
        : const Color(0xFFD3E3D9);
    final Color ink = isDark
        ? const Color(0xFFEFFDF7)
        : const Color(0xFF12281E);
    final Color muted = isDark
        ? const Color(0xFFA6C7BA)
        : const Color(0xFF476457);
    final Color line = isDark
        ? const Color(0x1FECFDF5)
        : const Color(0x1C12281E);
    final Color primary = isDark ? forestDark : forest;
    final Color onPrimary = isDark
        ? const Color(0xFF071912)
        : const Color(0xFFFFFFFF);

    final ColorScheme scheme = ColorScheme.fromSeed(
      seedColor: forest,
      brightness: brightness,
      primary: primary,
      onPrimary: onPrimary,
      primaryContainer: isDark
          ? const Color(0xFF1B4D36)
          : const Color(0xFFD7E9DE),
      onPrimaryContainer: isDark
          ? const Color(0xFFECFDF5)
          : const Color(0xFF0B2E20),
      secondary: isDark ? emeraldDark : emerald,
      tertiary: isDark ? amberDark : amber,
      surface: surface,
      onSurface: ink,
      onSurfaceVariant: muted,
      surfaceContainerLowest: surfaceLowest,
      surfaceContainerLow: surfaceLow,
      surfaceContainer: surfaceContainer,
      surfaceContainerHigh: surfaceHigh,
      surfaceContainerHighest: surfaceHighest,
      outline: muted,
      outlineVariant: line,
      error: isDark ? const Color(0xFFFB7185) : const Color(0xFFB4232C),
    );

    final ThemeData base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
    );

    final TextTheme text = base.textTheme
        .apply(bodyColor: ink, displayColor: ink)
        .copyWith(
          headlineMedium: base.textTheme.headlineMedium?.copyWith(
            fontSize: 28,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.4,
            height: 1.2,
          ),
          headlineSmall: base.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w700,
            letterSpacing: -0.2,
          ),
          titleLarge: base.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w700,
            letterSpacing: -0.1,
          ),
          titleMedium: base.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
          labelSmall: base.textTheme.labelSmall?.copyWith(
            letterSpacing: 1.1,
            fontWeight: FontWeight.w700,
            color: primary,
          ),
        );

    final RoundedRectangleBorder buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(15),
    );

    return base.copyWith(
      scaffoldBackgroundColor: surface,
      canvasColor: surface,
      textTheme: text,
      extensions: <ThemeExtension<dynamic>>[
        isDark ? QFlowSemanticColors.dark : QFlowSemanticColors.light,
      ],
      appBarTheme: AppBarThemeData(
        backgroundColor: surface,
        foregroundColor: ink,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 1,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: ink,
          fontSize: 20,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.2,
        ),
      ),
      cardTheme: CardThemeData(
        color: surfaceLowest,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: const EdgeInsets.only(bottom: 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: line),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: onPrimary,
          minimumSize: const Size(0, 48),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
          shape: buttonShape,
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: ink,
          side: BorderSide(color: line),
          minimumSize: const Size(0, 46),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          shape: buttonShape,
          textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: primary,
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: primary,
        textColor: ink,
        subtitleTextStyle: TextStyle(color: muted, fontSize: 12.5),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      ),
      dividerTheme: DividerThemeData(color: line, thickness: 1, space: 1),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: isDark ? surfaceHigh : const Color(0xFF11241C),
        contentTextStyle: const TextStyle(
          color: Color(0xFFF7FBF8),
          fontWeight: FontWeight.w600,
        ),
        behavior: SnackBarBehavior.floating,
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: surfaceContainer,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: line),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: primary, width: 1.4),
        ),
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        type: BottomNavigationBarType.fixed,
        backgroundColor: surfaceLowest,
        selectedItemColor: primary,
        unselectedItemColor: muted,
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
        backgroundColor: surfaceLowest,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surfaceLowest,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        titleTextStyle: TextStyle(
          color: ink,
          fontSize: 20,
          fontWeight: FontWeight.w700,
        ),
        contentTextStyle: TextStyle(color: muted, fontSize: 14, height: 1.45),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: primary,
        unselectedLabelColor: muted,
        indicatorColor: primary,
        dividerColor: line,
        labelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
        unselectedLabelStyle: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: primary),
      splashColor: primary.withValues(alpha: 0.08),
      highlightColor: primary.withValues(alpha: 0.04),
    );
  }
}
