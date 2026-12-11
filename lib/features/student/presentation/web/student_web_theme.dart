import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

/// Theme for the student web layout. Dialogs, snackbars and menus opened from
/// inside it use compact white surfaces instead of Material's tinted defaults.
/// [compact] adapts it to phones (full-width snackbars, no minimum dialog width).
ThemeData studentWebTheme(BuildContext context, {bool compact = false}) {
  final base = Theme.of(context);
  final palette = context.palette;
  final accentSurface = Color.alphaBlend(
    palette.primary.withValues(alpha: 0.12),
    palette.surface,
  );
  final scheme = base.colorScheme.copyWith(
    surfaceTint: Colors.transparent,
    surfaceContainerLowest: palette.surface,
    surfaceContainerLow: palette.surface,
    surfaceContainer: palette.surface,
    surfaceContainerHigh: palette.surface,
    surfaceContainerHighest: palette.background,
    secondaryContainer: accentSurface,
    onSecondaryContainer: palette.text,
    primaryContainer: accentSurface,
    onPrimaryContainer: palette.text,
  );
  final radius = BorderRadius.circular(14);

  return base.copyWith(
    colorScheme: scheme,
    canvasColor: palette.surface,
    // Phones use the same flat, bordered cards as the web layout.
    cardTheme: compact
        ? base.cardTheme.copyWith(
            elevation: 0,
            shadowColor: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: radius,
              side: BorderSide(color: palette.border),
            ),
          )
        : null,
    dialogTheme: DialogThemeData(
      backgroundColor: palette.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 12,
      shadowColor: Colors.black.withValues(alpha: 0.2),
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: palette.border),
      ),
      titleTextStyle: base.textTheme.titleMedium?.copyWith(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        color: palette.text,
      ),
      contentTextStyle: base.textTheme.bodyMedium?.copyWith(
        color: palette.text,
        height: 1.45,
      ),
      actionsPadding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      constraints: BoxConstraints(minWidth: compact ? 0 : 280, maxWidth: 440),
      iconColor: palette.primary,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      width: compact ? null : 420,
      backgroundColor: palette.surface,
      contentTextStyle: base.textTheme.bodyMedium?.copyWith(
        color: palette.text,
      ),
      actionTextColor: palette.primary,
      closeIconColor: palette.muted,
      showCloseIcon: true,
      elevation: 6,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: palette.border),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: palette.surface,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(14)),
      ),
    ),
    chipTheme: base.chipTheme.copyWith(
      backgroundColor: palette.background,
      side: BorderSide(color: palette.border),
      labelStyle: base.textTheme.labelMedium?.copyWith(color: palette.text),
    ),
  );
}
