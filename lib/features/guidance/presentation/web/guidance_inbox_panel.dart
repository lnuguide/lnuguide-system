import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../demo/communication_demo_data.dart';

/// Which sample notifications the counselor has opened. Lives in the shell so
/// the bell badge and the panel stay in step. Local only, nothing is saved.
class GuidanceInboxState {
  GuidanceInboxState() : readIds = ValueNotifier<Set<String>>({}) {
    unread = ValueNotifier<int>(unreadCount(readIds.value));
    readIds.addListener(() => unread.value = unreadCount(readIds.value));
  }

  final ValueNotifier<Set<String>> readIds;
  late final ValueNotifier<int> unread;

  static List<DemoNotificationItem> get notifications =>
      CommunicationDemoData.guidanceNotifications;

  int unreadCount(Set<String> read) => [
    for (final item in notifications)
      if (item.isUnread && !read.contains(item.id)) item,
  ].length;

  void markRead(String id) {
    if (readIds.value.contains(id)) return;
    readIds.value = {...readIds.value, id};
  }

  void markAllRead() {
    readIds.value = {for (final item in notifications) item.id};
  }

  void dispose() {
    readIds.dispose();
    unread.dispose();
  }
}

/// Opens the compact notification popover under the header bell.
Future<void> showGuidanceInboxPanel(
  BuildContext context, {
  required GuidanceInboxState inbox,
  required VoidCallback onOpenAll,
}) {
  final reduceMotion = MediaQuery.disableAnimationsOf(context);
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close notifications',
    barrierColor: Colors.transparent,
    transitionDuration: reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 160),
    pageBuilder: (dialogContext, _, _) {
      final height = MediaQuery.sizeOf(dialogContext).height;
      return SafeArea(
        child: Align(
          alignment: Alignment.topRight,
          child: Padding(
            padding: const EdgeInsets.only(top: 64, right: 16),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: 400,
                maxHeight: (height - 96).clamp(240.0, 520.0),
              ),
              child: GuidanceInboxPanel(
                inbox: inbox,
                onOpenAll: () {
                  Navigator.of(dialogContext).pop();
                  onOpenAll();
                },
              ),
            ),
          ),
        ),
      );
    },
    transitionBuilder: (context, animation, _, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
      );
      return FadeTransition(opacity: curved, child: child);
    },
  );
}

class GuidanceInboxPanel extends StatefulWidget {
  const GuidanceInboxPanel({
    super.key,
    required this.inbox,
    required this.onOpenAll,
  });

  final GuidanceInboxState inbox;
  final VoidCallback onOpenAll;

  @override
  State<GuidanceInboxPanel> createState() => _GuidanceInboxPanelState();
}

class _GuidanceInboxPanelState extends State<GuidanceInboxPanel> {
  String? _expandedId;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final items = GuidanceInboxState.notifications;

    return Material(
      color: palette.surface,
      elevation: 10,
      shadowColor: Colors.black.withValues(alpha: 0.25),
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border.all(color: palette.border),
          borderRadius: BorderRadius.circular(14),
        ),
        child: ValueListenableBuilder<Set<String>>(
          valueListenable: widget.inbox.readIds,
          builder: (context, read, _) {
            final unread = widget.inbox.unreadCount(read);
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 8, 6),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          unread == 0
                              ? 'Notifications'
                              : 'Notifications ($unread new)',
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                      TextButton(
                        onPressed: unread == 0
                            ? null
                            : widget.inbox.markAllRead,
                        child: const Text('Mark all as read'),
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, color: palette.border),
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    itemCount: items.length,
                    separatorBuilder: (_, _) =>
                        Divider(height: 1, indent: 64, color: palette.border),
                    itemBuilder: (context, index) {
                      final item = items[index];
                      return _Tile(
                        item: item,
                        isUnread: item.isUnread && !read.contains(item.id),
                        isExpanded: _expandedId == item.id,
                        onTap: () {
                          widget.inbox.markRead(item.id);
                          setState(
                            () => _expandedId = _expandedId == item.id
                                ? null
                                : item.id,
                          );
                        },
                      );
                    },
                  ),
                ),
                Divider(height: 1, color: palette.border),
                Align(
                  alignment: Alignment.centerRight,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    child: TextButton(
                      onPressed: widget.onOpenAll,
                      child: const Text('View all notifications'),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.item,
    required this.isUnread,
    required this.isExpanded,
    required this.onTap,
  });

  final DemoNotificationItem item;
  final bool isUnread;
  final bool isExpanded;
  final VoidCallback onTap;

  IconData get _icon => switch (item.category) {
    'Message' => Symbols.chat_rounded,
    'Assessment' => Symbols.assignment_rounded,
    'Announcement' => Symbols.campaign_rounded,
    _ => Symbols.notifications_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final theme = Theme.of(context);

    return Semantics(
      container: true,
      label: 'Notification: ${item.title}${isUnread ? ', unread' : ', read'}',
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: palette.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(_icon, size: 19, color: palette.primary),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            item.title,
                            maxLines: isExpanded ? 3 : 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: isUnread
                                  ? FontWeight.w700
                                  : FontWeight.w600,
                            ),
                          ),
                        ),
                        if (isUnread)
                          Container(
                            width: 8,
                            height: 8,
                            margin: const EdgeInsets.only(left: 8),
                            decoration: BoxDecoration(
                              color: palette.primary,
                              shape: BoxShape.circle,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${item.category} · ${item.time}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: palette.muted,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      item.body,
                      maxLines: isExpanded ? null : 2,
                      overflow: isExpanded ? null : TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: palette.muted,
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
