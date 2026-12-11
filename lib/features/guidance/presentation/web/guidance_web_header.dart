import '../../../../core/live/live_session.dart';

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../demo/guidance_dashboard_data.dart';
import '../../../student/presentation/web/student_web_top_bar.dart'
    show LnuWebBrand;

/// One icon-only entry of the guidance navigation row.
class GuidanceNavItem {
  const GuidanceNavItem(this.destination, this.label, this.icon);

  /// Index understood by the guidance shell's `_openDestination`.
  final int destination;
  final String label;
  final IconData icon;
}

List<GuidanceNavItem> get guidanceNavItems => [
  GuidanceNavItem(0, 'Dashboard', Symbols.home_rounded),
  GuidanceNavItem(1, 'Student and Teacher Directory', Symbols.groups_rounded),
  GuidanceNavItem(
    5,
    'Manage Assessments and Evaluations',
    Symbols.assignment_rounded,
  ),
  GuidanceNavItem(3, 'Announcements', Symbols.campaign_rounded),
  GuidanceNavItem(6, 'Emergency Support', Symbols.emergency_rounded),
];

/// Header for the guidance web layout: branding and account actions on the
/// first row, an icon-only navigation row directly below.
class GuidanceWebHeader extends StatelessWidget {
  const GuidanceWebHeader({
    super.key,
    required this.selectedDestination,
    required this.messageUnread,
    required this.notificationUnread,
    required this.onNavigate,
    required this.onMessages,
    required this.onBell,
    required this.onProfile,
    required this.onSettings,
    required this.onExit,
  });

  final int selectedDestination;
  final ValueListenable<int> messageUnread;
  final ValueListenable<int> notificationUnread;
  final ValueChanged<int> onNavigate;
  final VoidCallback onMessages;
  final VoidCallback onBell;
  final VoidCallback onProfile;
  final VoidCallback onSettings;
  final VoidCallback onExit;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final compact = MediaQuery.sizeOf(context).width < 700;
    return Material(
      color: palette.surface,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 60),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: compact ? 12 : 24,
                vertical: 6,
              ),
              child: compact
                  ? Row(
                      children: [
                        const Expanded(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: LnuWebBrand(),
                          ),
                        ),
                        const SizedBox(width: 8),
                        _HeaderActions(
                          messageUnread: messageUnread,
                          notificationUnread: notificationUnread,
                          onMessages: onMessages,
                          onBell: onBell,
                          onProfile: onProfile,
                          onSettings: onSettings,
                          onExit: onExit,
                        ),
                      ],
                    )
                  : Row(
                      children: [
                        const LnuWebBrand(),
                        if (!LiveSession.isLive) ...[
                          const SizedBox(width: 12),
                          const _DemoTag(),
                        ],
                        const Spacer(),
                        _HeaderActions(
                          messageUnread: messageUnread,
                          notificationUnread: notificationUnread,
                          onMessages: onMessages,
                          onBell: onBell,
                          onProfile: onProfile,
                          onSettings: onSettings,
                          onExit: onExit,
                        ),
                      ],
                    ),
            ),
          ),
          if (!LiveSession.isLive && compact)
            const Padding(
              padding: EdgeInsets.only(bottom: 6),
              child: _DemoTag(),
            ),
          _NavigationRow(
            selectedDestination: selectedDestination,
            onNavigate: onNavigate,
          ),
        ],
      ),
    );
  }
}

class _HeaderActions extends StatelessWidget {
  const _HeaderActions({
    required this.messageUnread,
    required this.notificationUnread,
    required this.onMessages,
    required this.onBell,
    required this.onProfile,
    required this.onSettings,
    required this.onExit,
  });

  final ValueListenable<int> messageUnread;
  final ValueListenable<int> notificationUnread;
  final VoidCallback onMessages;
  final VoidCallback onBell;
  final VoidCallback onProfile;
  final VoidCallback onSettings;
  final VoidCallback onExit;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      ValueListenableBuilder<int>(
        valueListenable: messageUnread,
        builder: (context, count, _) => IconButton(
          tooltip: 'Inbox',
          onPressed: onMessages,
          icon: Badge(
            isLabelVisible: count > 0,
            label: Text('$count'),
            child: const Icon(Symbols.chat_rounded),
          ),
        ),
      ),
      ValueListenableBuilder<int>(
        valueListenable: notificationUnread,
        builder: (context, count, _) => IconButton(
          tooltip: 'Notifications',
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
        onSettings: onSettings,
        onExit: onExit,
      ),
    ],
  );
}

class _NavigationRow extends StatelessWidget {
  const _NavigationRow({
    required this.selectedDestination,
    required this.onNavigate,
  });

  final int selectedDestination;
  final ValueChanged<int> onNavigate;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: palette.border),
          bottom: BorderSide(color: palette.border),
        ),
      ),
      child: FocusTraversalGroup(
        child: Row(
          children: [
            for (final item in guidanceNavItems)
              Expanded(
                child: _NavButton(
                  item: item,
                  selected: item.destination == selectedDestination,
                  onTap: () => onNavigate(item.destination),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final GuidanceNavItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return Tooltip(
      message: item.label,
      child: Semantics(
        button: true,
        selected: selected,
        label: item.label,
        excludeSemantics: true,
        child: InkWell(
          onTap: onTap,
          hoverColor: palette.primary.withValues(alpha: 0.06),
          child: SizedBox(
            height: 48,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Icon(
                  item.icon,
                  size: 24,
                  fill: selected ? 1 : 0,
                  color: selected ? palette.primary : palette.muted,
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: AnimatedContainer(
                    duration: reduceMotion
                        ? Duration.zero
                        : const Duration(milliseconds: 160),
                    height: 2,
                    color: selected ? palette.primary : Colors.transparent,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DemoTag extends StatelessWidget {
  const _DemoTag();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF3D6),
        borderRadius: BorderRadius.circular(20),
      ),
      child: const Text(
        'GUIDANCE DEMO',
        style: TextStyle(
          color: AppColors.darkMaroon,
          fontWeight: FontWeight.w700,
          fontSize: 11,
          letterSpacing: 0.4,
        ),
      ),
    );
  }
}

class _ProfileMenu extends StatelessWidget {
  const _ProfileMenu({
    required this.onProfile,
    required this.onSettings,
    required this.onExit,
  });

  final VoidCallback onProfile;
  final VoidCallback onSettings;
  final VoidCallback onExit;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return ValueListenableBuilder<DemoGuidanceProfile>(
      valueListenable: GuidanceDashboardDemoData.profileNotifier,
      builder: (context, profile, _) => Theme(
        data: Theme.of(context).copyWith(
          hoverColor: palette.text.withValues(alpha: 0.06),
          focusColor: palette.text.withValues(alpha: 0.08),
          highlightColor: palette.text.withValues(alpha: 0.08),
          splashColor: palette.text.withValues(alpha: 0.10),
        ),
        child: PopupMenuButton<String>(
          tooltip: 'Profile menu',
          offset: const Offset(0, 48),
          elevation: 6,
          color: palette.surface,
          shadowColor: Colors.black.withValues(alpha: 0.16),
          surfaceTintColor: Colors.transparent,
          menuPadding: const EdgeInsets.symmetric(vertical: 8),
          constraints: const BoxConstraints(minWidth: 240, maxWidth: 300),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: palette.border),
          ),
          onSelected: (value) {
            if (value == 'profile') onProfile();
            if (value == 'settings') onSettings();
            if (value == 'exit') onExit();
          },
          itemBuilder: (context) => [
            PopupMenuItem<String>(
              enabled: false,
              padding: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                child: Row(
                  children: [
                    _Avatar(profile: profile, radius: 20),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            profile.fullName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleSmall
                                ?.copyWith(
                                  color: palette.text,
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                          Text(
                            profile.role,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: palette.muted),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const PopupMenuDivider(height: 1),
            const PopupMenuItem<String>(
              value: 'profile',
              child: _MenuRow(icon: Symbols.person_rounded, label: 'Profile'),
            ),
            const PopupMenuItem<String>(
              value: 'settings',
              child: _MenuRow(
                icon: Symbols.settings_rounded,
                label: 'Settings',
              ),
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
                    child: _Avatar(profile: profile, radius: 15),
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
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.profile, required this.radius});

  final DemoGuidanceProfile profile;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return CircleAvatar(
      radius: radius,
      backgroundColor: palette.primary,
      foregroundImage: profile.photoBytes == null
          ? null
          : MemoryImage(profile.photoBytes!),
      child: Text(
        profile.initials.substring(0, 1),
        style: TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w700,
          fontSize: radius * 0.85,
        ),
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
    return Row(
      children: [
        Icon(icon, size: 22, color: context.palette.muted),
        const SizedBox(width: 14),
        Text(label, style: Theme.of(context).textTheme.bodyMedium),
      ],
    );
  }
}
