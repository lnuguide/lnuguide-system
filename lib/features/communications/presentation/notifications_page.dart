import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/live/live_session.dart';
import 'live_notifications_page.dart';
import '../../../demo/communication_demo_data.dart';
import '../../../shared/widgets/lnu_card.dart';
import '../../../shared/widgets/lnu_page_layout.dart';
import '../../../shared/widgets/lnu_section_header.dart';
import '../../../shared/widgets/lnu_shell_scope.dart';

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key, required this.role});

  final CommunicationDemoRole role;

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  late final List<_NotificationState> _notifications;
  bool _unreadOnly = false;

  @override
  void initState() {
    super.initState();
    final items = widget.role == CommunicationDemoRole.student
        ? CommunicationDemoData.studentNotifications
        : CommunicationDemoData.guidanceNotifications;
    _notifications = items.map(_NotificationState.new).toList();
  }

  @override
  Widget build(BuildContext context) {
    if (LiveSession.isLive) return const LiveNotificationsPage();
    final unreadCount = _notifications.where((item) => item.isUnread).length;
    final visible = _unreadOnly
        ? _notifications.where((item) => item.isUnread).toList()
        : _notifications;

    return Scaffold(
      appBar: LnuShellScope.hidesAppBar(context)
          ? null
          : AppBar(
              leading: IconButton(
                tooltip: 'Back',
                onPressed: () => Navigator.of(context).maybePop(),
                icon: const Icon(Symbols.arrow_back_rounded),
              ),
              title: const Text('Notifications'),
              actions: const [
                Padding(
                  padding: EdgeInsets.only(right: 16),
                  child: Center(child: _DemoBadge()),
                ),
              ],
            ),
      body: LnuPageLayout(
        maxWidth: 900,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (MediaQuery.sizeOf(context).width >= 700) ...[
              LnuSectionHeader(
                title: widget.role == CommunicationDemoRole.student
                    ? 'Your notifications'
                    : 'Guidance notifications',
              ),
              const SizedBox(height: 12),
            ],
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                FilterChip(
                  // Phones use the short label from the mobile design.
                  label: Text(
                    MediaQuery.sizeOf(context).width < 700
                        ? 'Unread'
                        : 'Unread only',
                  ),
                  selected: _unreadOnly,
                  onSelected: (value) => setState(() => _unreadOnly = value),
                ),
                TextButton.icon(
                  onPressed: unreadCount == 0
                      ? null
                      : () => setState(() {
                          for (final item in _notifications) {
                            item.isUnread = false;
                          }
                        }),
                  icon: const Icon(Symbols.done_all_rounded),
                  label: const Text('Mark all as read'),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (visible.isEmpty)
              const _EmptyNotifications()
            else
              for (final notification in visible) ...[
                _NotificationCard(
                  notification: notification,
                  onTap: () => _showDetails(notification),
                ),
                const SizedBox(height: 10),
              ],
            const _DemoNotice(),
          ],
        ),
      ),
    );
  }

  void _showDetails(_NotificationState notification) {
    setState(() => notification.isUnread = false);
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(notification.title),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _CategoryTag(label: notification.category),
              const SizedBox(height: 12),
              Text(notification.body),
              const SizedBox(height: 16),
              Text(
                notification.time,
                style: Theme.of(context).textTheme.labelMedium
                    ?.copyWith(color: context.palette.muted),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}

class _EmptyNotifications extends StatelessWidget {
  const _EmptyNotifications();

  @override
  Widget build(BuildContext context) {
    return LnuCard(
      child: SizedBox(
        width: double.infinity,
        child: Column(
          children: [
            Icon(
              Symbols.notifications_off_rounded,
              size: 36,
              color: context.palette.muted,
            ),
            const SizedBox(height: 10),
            const Text('You are all caught up.'),
            const SizedBox(height: 4),
            Text(
              'No unread sample notifications.',
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: context.palette.muted),
            ),
          ],
        ),
      ),
    );
  }
}

class _NotificationState {
  _NotificationState(DemoNotificationItem notification)
    : title = notification.title,
      body = notification.body,
      time = notification.time,
      category = notification.category,
      isUnread = notification.isUnread;

  final String title;
  final String body;
  final String time;
  final String category;
  bool isUnread;
}

class _NotificationCard extends StatelessWidget {
  const _NotificationCard({required this.notification, required this.onTap});

  final _NotificationState notification;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return LnuCard(
      padding: EdgeInsets.zero,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 5),
              child: Icon(
                notification.isUnread
                    ? Symbols.mark_email_unread_rounded
                    : Symbols.drafts_rounded,
                color: notification.isUnread
                    ? context.palette.primary
                    : context.palette.muted,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final narrow = constraints.maxWidth < 200;
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  notification.title,
                                  style: Theme.of(context).textTheme.titleSmall
                                      ?.copyWith(fontWeight: FontWeight.w700),
                                ),
                              ),
                              if (notification.isUnread && !narrow)
                                const _UnreadIndicator(),
                            ],
                          ),
                          if (notification.isUnread && narrow) ...[
                            const SizedBox(height: 4),
                            const _UnreadIndicator(),
                          ],
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 5),
                  Text(
                    notification.body,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: context.palette.muted),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      _CategoryTag(label: notification.category),
                      Text(
                        notification.time,
                        style: Theme.of(context).textTheme.labelSmall
                            ?.copyWith(color: context.palette.muted),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 4),
            Icon(Symbols.chevron_right_rounded, color: context.palette.muted),
          ],
        ),
      ),
    );
  }
}

class _CategoryTag extends StatelessWidget {
  const _CategoryTag({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: context.palette.background,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(label, style: Theme.of(context).textTheme.labelSmall),
    );
  }
}

class _UnreadIndicator extends StatelessWidget {
  const _UnreadIndicator();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: context.palette.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        'Unread',
        style: TextStyle(
          color: context.palette.primary,
          fontSize: 10,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _DemoBadge extends StatelessWidget {
  const _DemoBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF3D6),
        borderRadius: BorderRadius.circular(20),
      ),
      child: const Text(
        'DEMO DATA',
        style: TextStyle(
          color: AppColors.darkMaroon,
          fontWeight: FontWeight.w700,
          fontSize: 11,
        ),
      ),
    );
  }
}

class _DemoNotice extends StatelessWidget {
  const _DemoNotice();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF7E6),
        border: Border.all(color: const Color(0xFFE9D5A1)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Symbols.info_rounded, color: AppColors.darkMaroon, size: 20),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Notifications are fictional samples. Read/unread changes only affect this screen preview.',
              style: TextStyle(color: AppColors.darkText),
            ),
          ),
        ],
      ),
    );
  }
}
