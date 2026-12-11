import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../student/presentation/web/student_web_theme.dart';

/// Shared surface and typography styles for the Guidance web workspace.
ThemeData guidanceWebTheme(BuildContext context) {
  final base = studentWebTheme(context);
  final palette = context.palette;
  final existingShape = base.cardTheme.shape;
  final borderWidth = existingShape is RoundedRectangleBorder
      ? existingShape.side.width
      : 1.0;
  final cardShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(14),
    side: BorderSide(color: palette.border, width: borderWidth),
  );
  final text = base.textTheme;

  return base.copyWith(
    textTheme: text.copyWith(
      headlineSmall: text.headlineSmall?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
      ),
      titleLarge: text.titleLarge?.copyWith(fontWeight: FontWeight.w700),
      titleMedium: text.titleMedium?.copyWith(fontWeight: FontWeight.w600),
      labelLarge: text.labelLarge?.copyWith(fontWeight: FontWeight.w600),
      bodyMedium: text.bodyMedium?.copyWith(height: 1.4),
      bodySmall: text.bodySmall?.copyWith(height: 1.4),
    ),
    cardTheme: base.cardTheme.copyWith(
      color: palette.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: cardShape,
    ),
    dividerTheme: base.dividerTheme.copyWith(
      color: palette.border,
      thickness: borderWidth,
      space: 1,
    ),
    popupMenuTheme: base.popupMenuTheme.copyWith(
      color: palette.surface,
      surfaceTintColor: Colors.transparent,
      shape: cardShape,
    ),
  );
}
