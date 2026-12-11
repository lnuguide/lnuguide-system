import '../../../../core/live/live_session.dart';

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../demo/student_dashboard_data.dart';
import '../student_profile_page.dart';

/// Single-row header for the student web layout: branding on the left,
/// emergency, messages, notifications and account actions on the right.
class StudentWebTopBar extends StatelessWidget {
  const StudentWebTopBar({
    super.key,
    required this.unreadCount,
    required this.messageUnread,
    required this.onMessages,
    required this.onEmergency,
    required this.onBell,
    required this.onProfile,
    required this.onVerification,
    required this.onSettings,
    required this.onExit,
  });

  final ValueListenable<int> unreadCount;
  final ValueListenable<int> messageUnread;
  final VoidCallback onMessages;
  final VoidCallback onEmergency;
  final VoidCallback onBell;
  final VoidCallback onProfile;
  final VoidCallback onVerification;
  final VoidCallback onSettings;
  final VoidCallback onExit;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final theme = Theme.of(context);
    final scale = MediaQuery.textScalerOf(context).scale(1);

    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth / scale < 1180;
        final phone = constraints.maxWidth < 700;
        return _buildBar(context, palette, theme, compact, phone, scale);
      },
    );
  }

  Widget _buildBar(
    BuildContext context,
    LnuPalette palette,
    ThemeData theme,
    bool compact,
    bool phone,
    double scale,
  ) {
    // The DEMO tag only fits beside the brand and four actions on wider phones.
    final width = MediaQuery.sizeOf(context).width;
    if (phone) {
      return Material(
        color: palette.surface,
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: palette.border)),
          ),
          child: SizedBox(
            height: 56,
            child: Stack(
              fit: StackFit.expand,
              children: [
                // Centered on the full width, independent of the side items.
                const Center(
                  child: LnuWebBrand(large: true, showWordmark: false),
                ),
                Positioned(
                  right: 12,
                  top: 0,
                  bottom: 0,
                  child: Align(
                    child: _EmergencyButton(
                      onPressed: onEmergency,
                      iconOnly: true,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }
    final tagBesideBrand = !phone || (width >= 380 && scale <= 1.15);
    return Material(
      color: palette.surface,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: palette.border)),
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: phone ? 60 : 64),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: phone ? 12 : 24,
              vertical: 8,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: phone && !tagBesideBrand
                          ? const Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                LnuWebBrand(large: true),
                                _DemoTag(compact: true),
                              ],
                            )
                          : Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                LnuWebBrand(large: phone),
                                if (!LiveSession.isLive &&
                                    (!phone || tagBesideBrand)) ...[
                                  SizedBox(width: phone ? 8 : 12),
                                  _DemoTag(compact: compact),
                                ],
                              ],
                            ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                if (!phone) ...[
                  _EmergencyButton(onPressed: onEmergency, iconOnly: false),
                  const SizedBox(width: 8),
                ],
                ValueListenableBuilder<int>(
                  valueListenable: messageUnread,
                  builder: (context, count, _) => IconButton(
                    tooltip: 'Direct Messaging',
                    onPressed: onMessages,
                    icon: Badge(
                      isLabelVisible: count > 0,
                      label: Text('$count'),
                      child: const Icon(Symbols.chat_rounded),
                    ),
                  ),
                ),
                ValueListenableBuilder<int>(
                  valueListenable: unreadCount,
                  builder: (context, count, _) => IconButton(
                    tooltip: 'Announcements and notifications',
                    onPressed: onBell,
                    icon: Badge(
                      isLabelVisible: count > 0,
                      label: Text('$count'),
                      child: const Icon(Symbols.notifications_rounded),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                _ProfileMenu(
                  onProfile: onProfile,
                  onVerification: onVerification,
                  onSettings: onSettings,
                  onExit: onExit,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class LnuWebBrand extends StatelessWidget {
  const LnuWebBrand({super.key, this.large = false, this.showWordmark = true});

  final bool large;
  final bool showWordmark;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Semantics(
      label: 'LNUGuide',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Image.asset(
            'assets/images/logo_mark.png',
            width: large ? 36 : 34,
            height: large ? 36 : 34,
            fit: BoxFit.contain,
            filterQuality: FilterQuality.high,
          ),
          if (showWordmark) const SizedBox(width: 8),
          if (showWordmark)
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: 'LNU',
                    style: TextStyle(color: palette.text),
                  ),
                  TextSpan(
                    text: 'Guide',
                    style: TextStyle(color: palette.primary),
                  ),
                ],
              ),
              style: TextStyle(
                fontSize: large ? 22 : 20,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.4,
              ),
            ),
        ],
      ),
    );
  }
}

class _DemoTag extends StatelessWidget {
  const _DemoTag({required this.compact});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF3D6),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        compact ? 'DEMO' : 'STUDENT DEMO',
        style: const TextStyle(
          color: AppColors.darkMaroon,
          fontWeight: FontWeight.w700,
          fontSize: 11,
          letterSpacing: 0.4,
        ),
      ),
    );
  }
}

class _EmergencyButton extends StatelessWidget {
  const _EmergencyButton({required this.onPressed, this.iconOnly = false});

  final VoidCallback onPressed;
  final bool iconOnly;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final foreground = isDark
        ? const Color(0xFFFFB4AB)
        : const Color(0xFFB42318);
    final background = isDark
        ? const Color(0xFF3B1A1A)
        : const Color(0xFFFEE4E2);

    final button = Semantics(
      button: true,
      label: 'Emergency Support',
      excludeSemantics: true,
      child: Material(
        color: background,
        shape: StadiumBorder(
          side: BorderSide(color: foreground.withValues(alpha: 0.35)),
        ),
        child: InkWell(
          onTap: onPressed,
          customBorder: const StadiumBorder(),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 40),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: iconOnly ? 10 : 16),
              child: Center(
                widthFactor: 1,
                heightFactor: 1,
                child: iconOnly
                    ? Icon(
                        Symbols.crisis_alert_rounded,
                        color: foreground,
                        size: 22,
                      )
                    : Text(
                        'Emergency Support',
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: foreground,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
              ),
            ),
          ),
        ),
      ),
    );
    return Tooltip(message: 'Emergency Support', child: button);
  }
}

class _ProfileMenu extends StatelessWidget {
  const _ProfileMenu({
    required this.onProfile,
    required this.onVerification,
    required this.onSettings,
    required this.onExit,
  });

  final VoidCallback onProfile;
  final VoidCallback onVerification;
  final VoidCallback onSettings;
  final VoidCallback onExit;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return ValueListenableBuilder<DemoStudentProfile>(
      valueListenable: StudentDashboardDemoData.profileNotifier,
      builder: (context, profile, _) => PopupMenuButton<String>(
        tooltip: 'Profile menu',
        offset: const Offset(0, 52),
        elevation: 10,
        color: palette.surface,
        surfaceTintColor: Colors.transparent,
        constraints: const BoxConstraints(minWidth: 272, maxWidth: 320),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: palette.border),
        ),
        onSelected: (value) {
          if (value == 'profile') onProfile();
          if (value == 'verification') onVerification();
          if (value == 'settings') onSettings();
          if (value == 'exit') onExit();
        },
        itemBuilder: (context) => [
          PopupMenuItem<String>(
            enabled: false,
            padding: EdgeInsets.zero,
            child: _ProfileHeader(profile: profile),
          ),
          const PopupMenuDivider(height: 1),
          const PopupMenuItem<String>(
            value: 'profile',
            child: _MenuRow(icon: Symbols.person_rounded, label: 'Profile'),
          ),
          const PopupMenuItem<String>(
            value: 'verification',
            child: _MenuRow(
              icon: Symbols.verified_user_rounded,
              label: 'Enrollment verification',
            ),
          ),
          const PopupMenuItem<String>(
            value: 'settings',
            child: _MenuRow(icon: Symbols.settings_rounded, label: 'Settings'),
          ),
          const PopupMenuDivider(height: 1),
          PopupMenuItem<String>(
            value: 'exit',
            child: _MenuRow(
              icon: Symbols.logout_rounded,
              label: LiveSession.isLive ? 'Sign out' : 'Exit demo',
            ),
          ),
        ],
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: palette.primary.withValues(alpha: 0.35),
                    width: 2,
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(2),
                  child: StudentAvatar(profile: profile, radius: 15),
                ),
              ),
              const SizedBox(width: 2),
              Icon(
                Symbols.keyboard_arrow_down_rounded,
                size: 20,
                color: palette.muted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({required this.profile});

  final DemoStudentProfile profile;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      child: Row(
        children: [
          StudentAvatar(profile: profile, radius: 22),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  profile.fullName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: palette.text,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'ID ${profile.studentId}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: palette.muted,
                  ),
                ),
                Text(
                  profile.program,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: palette.muted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Row(
      children: [
        Icon(icon, size: 22, color: palette.muted),
        const SizedBox(width: 14),
        Flexible(
          child: Text(
            label,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ),
      ],
    );
  }
}
