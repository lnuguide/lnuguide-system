import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

class GuidancePageBanner extends StatelessWidget {
  const GuidancePageBanner({
    super.key,
    required this.title,
    required this.icon,
  });

  final String title;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: palette.border),
        ),
        child: Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: _BannerPainter(
                  accent: palette.primary,
                  tint: palette.primary.withValues(alpha: dark ? .12 : .035),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              child: Row(
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: palette.primary.withValues(alpha: .1),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Icon(icon, size: 32, color: palette.primary),
                  ),
                  const SizedBox(width: 20),
                  Expanded(
                    child: Text(
                      title,
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(
                            color: palette.text,
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  ),
                  const SizedBox(width: 20),
                  Icon(icon, size: 46, color: Colors.white),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BannerPainter extends CustomPainter {
  const _BannerPainter({required this.accent, required this.tint});

  final Color accent;
  final Color tint;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = tint);
    final start = size.width * .72;
    final path = Path()
      ..moveTo(start, size.height)
      ..cubicTo(
        size.width * .82,
        size.height,
        size.width * .88,
        0,
        size.width * .92,
        0,
      )
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = accent);
  }

  @override
  bool shouldRepaint(_BannerPainter oldDelegate) =>
      accent != oldDelegate.accent || tint != oldDelegate.tint;
}
