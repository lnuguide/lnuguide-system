import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../demo/guidance_dashboard_data.dart';
import '../../../../shared/widgets/lnu_page_layout.dart';

/// Compact guidance dashboard for the web layout: a short welcome line and
/// one row of balanced metric tiles.
class GuidanceWebHome extends StatelessWidget {
  const GuidanceWebHome({
    super.key,
    required this.profile,
    required this.onMetric,
    this.metrics,
    this.notice,
  });

  final DemoGuidanceProfile profile;
  final ValueChanged<DemoGuidanceMetric> onMetric;
  final List<DemoGuidanceMetric>? metrics;
  final String? notice;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final theme = Theme.of(context);

    return LnuPageLayout(
      maxWidth: 1400,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // The guidance header on phones carries navigation only, so the
          // dashboard keeps its own title there. Wider layouts do not need one.
          if (MediaQuery.sizeOf(context).width < 1000) ...[
            Text(
              'Dashboard overview',
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),
          ],
          _WelcomeBanner(profile: profile),
          const SizedBox(height: 20),
          LayoutBuilder(
            builder: (context, constraints) {
              final compact = MediaQuery.sizeOf(context).width < 1000;
              final columns = compact
                  ? (constraints.maxWidth >= 240 ? 2 : 1)
                  : (constraints.maxWidth >= 900
                        ? 5
                        : constraints.maxWidth >= 600
                        ? 3
                        : 2);
              final spacing = compact ? 12.0 : 16.0;
              final width =
                  (constraints.maxWidth - (columns - 1) * spacing) / columns;
              final items = metrics ?? GuidanceDashboardDemoData.metrics;
              if (compact) {
                return Column(
                  children: [
                    for (var start = 0; start < items.length; start += columns)
                      Padding(
                        padding: EdgeInsets.only(
                          bottom: start + columns < items.length ? spacing : 0,
                        ),
                        child: IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (var i = 0; i < columns; i++) ...[
                                if (i > 0) SizedBox(width: spacing),
                                Expanded(
                                  child: start + i < items.length
                                      ? _MetricTile(
                                          metric: items[start + i],
                                          compact: true,
                                          onTap: () =>
                                              onMetric(items[start + i]),
                                        )
                                      : const SizedBox(),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                  ],
                );
              }
              return Wrap(
                spacing: spacing,
                runSpacing: spacing,
                children: [
                  for (final metric in items)
                    SizedBox(
                      width: width,
                      child: _MetricTile(
                        metric: metric,
                        onTap: () => onMetric(metric),
                      ),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Icon(Icons.info_outline, size: 16, color: palette.muted),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  notice ?? 'Demo Mode: all figures are fictional. No student records, messages, announcements or emergency reports are retrieved or changed.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: palette.muted,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.metric,
    required this.onTap,
    this.compact = false,
  });

  final DemoGuidanceMetric metric;
  final VoidCallback onTap;
  final bool compact;

  bool get _isEmergency => metric.milestone == 'UI-M10';

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final accent = metric.color == AppColors.primary
        ? palette.primary
        : isDark
        ? Color.lerp(metric.color, Colors.white, 0.3)!
        : metric.color;

    return Semantics(
      button: true,
      label: '${metric.title}: ${metric.value}. ${metric.description}',
      excludeSemantics: true,
      child: Material(
        color: _isEmergency ? accent.withValues(alpha: 0.07) : palette.surface,
        elevation: 1,
        shadowColor: palette.text.withValues(alpha: .10),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: _isEmergency
                ? accent.withValues(alpha: 0.45)
                : palette.border,
          ),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: ConstrainedBox(
            constraints: compact
                ? const BoxConstraints(minHeight: 176)
                : const BoxConstraints.tightFor(height: 176),
            child: Padding(
              padding: EdgeInsets.all(compact ? 12 : 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: compact ? 32 : 40,
                        height: compact ? 32 : 40,
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: Icon(
                          metric.icon,
                          color: accent,
                          size: compact ? 20 : 22,
                        ),
                      ),
                      SizedBox(width: compact ? 8 : 12),
                      Expanded(
                        child: ConstrainedBox(
                          constraints: compact
                              ? const BoxConstraints(minHeight: 32)
                              : const BoxConstraints.tightFor(height: 40),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              metric.title,
                              maxLines: compact ? null : 2,
                              overflow: compact ? null : TextOverflow.ellipsis,
                              style: theme.textTheme.labelLarge?.copyWith(
                                color: palette.text,
                                fontWeight: FontWeight.w600,
                                height: 1.2,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (compact) const SizedBox(height: 16) else const Spacer(),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      metric.value,
                      style: theme.textTheme.headlineMedium?.copyWith(
                        fontSize: 40,
                        height: 1.1,
                        fontWeight: FontWeight.w700,
                        color: _isEmergency ? accent : palette.text,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  ConstrainedBox(
                    constraints: compact
                        ? const BoxConstraints()
                        : const BoxConstraints.tightFor(height: 34),
                    child: Text(
                      metric.description,
                      maxLines: compact ? null : 2,
                      overflow: compact ? null : TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: palette.muted,
                        height: 1.25,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _WelcomeBanner extends StatelessWidget {
  const _WelcomeBanner({required this.profile});

  final DemoGuidanceProfile profile;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final compact = MediaQuery.sizeOf(context).width < 1000;
    return Semantics(
      container: true,
      label: 'Welcome, ${profile.fullName}, ${profile.role}',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [AppColors.darkMaroon, AppColors.primary],
            ),
          ),
          child: Stack(
            children: [
              Positioned(
                right: -40,
                top: -60,
                child: Container(
                  width: 220,
                  height: 220,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withValues(alpha: 0.06),
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: compact ? 16 : 28,
                  vertical: compact ? 18 : 24,
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: compact ? 24 : 32,
                      backgroundColor: Colors.white.withValues(alpha: 0.16),
                      foregroundImage: profile.photoBytes == null
                          ? null
                          : MemoryImage(profile.photoBytes!),
                      child: Text(
                        profile.initials.substring(0, 1),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 26,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    SizedBox(width: compact ? 12 : 20),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'WELCOME BACK',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: Colors.white70,
                              letterSpacing: 1.4,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Good day, ${profile.fullName}',
                            maxLines: compact ? null : 1,
                            overflow: compact ? null : TextOverflow.ellipsis,
                            style: theme.textTheme.headlineSmall?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: compact ? 19 : null,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: .14),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.verified_user_outlined,
                                  color: Colors.white,
                                  size: 16,
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    profile.role,
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
