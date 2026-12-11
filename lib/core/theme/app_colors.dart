import 'package:flutter/material.dart';

abstract final class AppColors {
  static const primary = Color(0xFF800000);
  static const darkMaroon = Color(0xFF5C0000);
  static const white = Color(0xFFFFFFFF);
  static const lightGray = Color(0xFFF8F9FA);
  static const darkText = Color(0xFF1F2937);
  static const mutedText = Color(0xFF667085);
  static const border = Color(0xFFE4E7EC);
  static const success = Color(0xFF26734D);
}

/// Colors that change with light, dark, and high contrast modes.
/// Read them with `context.palette` instead of using [AppColors] directly.
class LnuPalette extends ThemeExtension<LnuPalette> {
  const LnuPalette({
    required this.primary,
    required this.text,
    required this.muted,
    required this.border,
    required this.background,
    required this.surface,
  });

  final Color primary;
  final Color text;
  final Color muted;
  final Color border;
  final Color background;
  final Color surface;

  static const light = LnuPalette(
    primary: AppColors.primary,
    text: AppColors.darkText,
    muted: AppColors.mutedText,
    border: AppColors.border,
    background: AppColors.lightGray,
    surface: AppColors.white,
  );

  static const dark = LnuPalette(
    primary: Color(0xFFD32F2F),
    text: Color(0xFFE5E7EB),
    muted: Color(0xFFA0A7B4),
    border: Color(0xFF3A3D44),
    background: Color(0xFF121316),
    surface: Color(0xFF1E1F23),
  );

  static const highContrastLight = LnuPalette(
    primary: AppColors.darkMaroon,
    text: Color(0xFF000000),
    muted: Color(0xFF2B3340),
    border: Color(0xFF1F2937),
    background: AppColors.white,
    surface: AppColors.white,
  );

  static const highContrastDark = LnuPalette(
    primary: Color(0xFFFF4D4D),
    text: Color(0xFFFFFFFF),
    muted: Color(0xFFE5E7EB),
    border: Color(0xFFE5E7EB),
    background: Color(0xFF000000),
    surface: Color(0xFF000000),
  );

  @override
  LnuPalette copyWith({
    Color? primary,
    Color? text,
    Color? muted,
    Color? border,
    Color? background,
    Color? surface,
  }) {
    return LnuPalette(
      primary: primary ?? this.primary,
      text: text ?? this.text,
      muted: muted ?? this.muted,
      border: border ?? this.border,
      background: background ?? this.background,
      surface: surface ?? this.surface,
    );
  }

  @override
  LnuPalette lerp(ThemeExtension<LnuPalette>? other, double t) {
    if (other is! LnuPalette) return this;
    return LnuPalette(
      primary: Color.lerp(primary, other.primary, t)!,
      text: Color.lerp(text, other.text, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      border: Color.lerp(border, other.border, t)!,
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
    );
  }
}

extension LnuPaletteContext on BuildContext {
  // Falls back to the light palette when no LNUGuide theme is installed.
  LnuPalette get palette =>
      Theme.of(this).extension<LnuPalette>() ?? LnuPalette.light;
}
