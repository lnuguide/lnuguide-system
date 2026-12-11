import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/theme/app_colors.dart';

enum StudentNavTab { dashboard, messages, notifications, profile }

/// Compact icon-only bottom bar for the student phone layout.
class StudentBottomNav extends StatelessWidget {
  const StudentBottomNav({
    super.key,
    required this.active,
    required this.messageUnread,
    required this.notificationUnread,
    required this.onSelected,
  });

  static const height = 56.0;

  final StudentNavTab? active;
  final ValueListenable<int> messageUnread;
  final ValueListenable<int> notificationUnread;
  final ValueChanged<StudentNavTab> onSelected;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Material(
      color: palette.surface,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: palette.border)),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: height,
            child: Row(
              children: [
                _Item(
                  tab: StudentNavTab.dashboard,
                  label: 'Dashboard',
                  icon: Symbols.home_rounded,
                  active: active == StudentNavTab.dashboard,
                  onTap: onSelected,
                ),
                _Item(
                  tab: StudentNavTab.messages,
                  label: 'Direct Messaging',
                  icon: Symbols.chat_rounded,
                  badge: messageUnread,
                  active: active == StudentNavTab.messages,
                  onTap: onSelected,
                ),
                _Item(
                  tab: StudentNavTab.notifications,
                  label: 'Notifications',
                  icon: Symbols.notifications_rounded,
                  badge: notificationUnread,
                  active: active == StudentNavTab.notifications,
                  onTap: onSelected,
                ),
                _Item(
                  tab: StudentNavTab.profile,
                  label: 'Profile',
                  icon: Symbols.person_rounded,
                  active: active == StudentNavTab.profile,
                  onTap: onSelected,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Item extends StatelessWidget {
  const _Item({
    required this.tab,
    required this.label,
    required this.icon,
    required this.active,
    required this.onTap,
    this.badge,
  });

  final StudentNavTab tab;
  final String label;
  final IconData icon;
  final bool active;
  final ValueChanged<StudentNavTab> onTap;
  final ValueListenable<int>? badge;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final color = active ? palette.primary : palette.muted;
    Widget glyph = Icon(icon, size: 24, color: color, fill: active ? 1 : 0);
    final count = badge;
    if (count != null) {
      glyph = ValueListenableBuilder<int>(
        valueListenable: count,
        builder: (context, value, child) => Badge(
          isLabelVisible: value > 0,
          label: Text('$value'),
          child: child,
        ),
        child: glyph,
      );
    }
    return Expanded(
      child: Semantics(
        button: true,
        selected: active,
        label: label,
        excludeSemantics: true,
        child: Tooltip(
          message: label,
          child: InkResponse(
            onTap: () => onTap(tab),
            radius: 32,
            child: Center(
              child: AnimatedContainer(
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 160),
                width: 60,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: active
                      ? palette.primary.withValues(alpha: 0.12)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(17),
                ),
                child: glyph,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
