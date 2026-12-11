import 'package:flutter/material.dart';

import 'app_colors.dart';

abstract final class AppTheme {
  static ThemeData get light => build();

  static ThemeData build({
    Brightness brightness = Brightness.light,
    bool highContrast = false,
    bool largerTargets = false,
  }) {
    final isDark = brightness == Brightness.dark;
    final palette = switch ((isDark, highContrast)) {
      (false, false) => LnuPalette.light,
      (true, false) => LnuPalette.dark,
      (false, true) => LnuPalette.highContrastLight,
      (true, true) => LnuPalette.highContrastDark,
    };
    final colorScheme =
        ColorScheme.fromSeed(
          seedColor: AppColors.primary,
          brightness: brightness,
        ).copyWith(
          primary: palette.primary,
          onPrimary: isDark && highContrast ? Colors.black : AppColors.white,
          secondary: isDark ? palette.primary : AppColors.darkMaroon,
          onSecondary: AppColors.white,
          surface: palette.surface,
          onSurface: palette.text,
          outline: palette.border,
        );
    final borderWidth = highContrast ? 2.0 : 1.0;
    final minHeight = largerTargets ? 56.0 : 48.0;
    final baseText = ThemeData(brightness: brightness).textTheme
        .apply(bodyColor: palette.text, displayColor: palette.text);

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      extensions: [palette],
      scaffoldBackgroundColor: palette.background,
      fontFamily: 'Roboto',
      visualDensity: largerTargets
          ? const VisualDensity(horizontal: 1, vertical: 1)
          : VisualDensity.standard,
      materialTapTargetSize: largerTargets
          ? MaterialTapTargetSize.padded
          : MaterialTapTargetSize.shrinkWrap,
      appBarTheme: AppBarTheme(
        backgroundColor: palette.surface,
        foregroundColor: palette.text,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        elevation: 0,
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          minimumSize: Size.square(largerTargets ? 56 : 48),
        ),
      ),
      cardTheme: CardThemeData(
        color: palette.surface,
        surfaceTintColor: Colors.transparent,
        elevation: highContrast ? 0 : 1,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: palette.border, width: borderWidth),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: palette.surface,
        contentPadding: EdgeInsets.symmetric(
          horizontal: 16,
          vertical: largerTargets ? 19 : 15,
        ),
        hintStyle: TextStyle(color: palette.muted),
        labelStyle: TextStyle(color: palette.text),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: palette.border, width: borderWidth),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: palette.border, width: borderWidth),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: palette.primary, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colorScheme.error),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: Size(0, minHeight),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: Size(0, minHeight),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          side: BorderSide(color: palette.border, width: borderWidth),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(minimumSize: Size(0, minHeight)),
      ),
      textTheme: baseText.copyWith(
        headlineMedium: baseText.headlineMedium?.copyWith(
          fontWeight: FontWeight.w700,
        ),
        titleLarge: baseText.titleLarge?.copyWith(fontWeight: FontWeight.w600),
      ),
    );
  }
}
