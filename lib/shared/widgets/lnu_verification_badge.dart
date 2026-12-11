import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/theme/app_colors.dart';
import '../../demo/enrollment_verification_data.dart';

/// Compact status badge used for enrollment verification everywhere.
class LnuVerificationBadge extends StatelessWidget {
  const LnuVerificationBadge({super.key, required this.status});

  final EnrollmentStatus status;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final (Color color, IconData icon) = switch (status) {
      EnrollmentStatus.verified => (
        AppColors.success,
        Symbols.verified_rounded,
      ),
      EnrollmentStatus.pending => (
        dark ? const Color(0xFFE0A93B) : const Color(0xFF8A5A00),
        Symbols.schedule_rounded,
      ),
      EnrollmentStatus.rejected => (
        dark ? const Color(0xFFFF8A80) : const Color(0xFF9B3A32),
        Symbols.error_rounded,
      ),
      EnrollmentStatus.notSubmitted => (
        palette.muted,
        Symbols.remove_circle_rounded,
      ),
    };

    return Semantics(
      label: 'Verification status: ${status.label}',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: color),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                status.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: color,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
