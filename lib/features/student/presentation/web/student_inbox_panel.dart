import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../demo/communication_demo_data.dart';
import '../../../../demo/student_dashboard_data.dart';

enum _InboxFilter { all, announcements, notifications }

/// Which sample notifications the student has opened. Lives in the shell so
/// the bell badge and the panel stay in step. Local only, nothing is saved.
class StudentInboxState {
  StudentInboxState() : readIds = ValueNotifier<Set<String>>({}) {
    unread = ValueNotifier<int>(unreadCount(readIds.value));
    readIds.addListener(() => unread.value = unreadCount(readIds.value));
  }

  final ValueNotifier<Set<String>> readIds;
  late final ValueNotifier<int> unread;

  static List<DemoNotificationItem> get notifications =>
      CommunicationDemoData.studentNotifications;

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

/// Opens the combined announcements and notifications popover under the bell.
Future<void> showStudentInboxPanel(
  BuildContext context, {
  required StudentInboxState inbox,
  required VoidCallback onOpenAnnouncements,
  required VoidCallback onOpenNotifications,
}) {
  final reduceMotion = MediaQuery.disableAnimationsOf(context);
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close announcements and notifications',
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
            padding: const EdgeInsets.only(top: 64, left: 16, right: 16),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: 400,
                maxHeight: (height - 96).clamp(240.0, 580.0),
              ),
              child: StudentInboxPanel(
                inbox: inbox,
                onOpenAnnouncements: () {
                  Navigator.of(dialogContext).pop();
                  onOpenAnnouncements();
                },
                onOpenNotifications: () {
                  Navigator.of(dialogContext).pop();
                  onOpenNotifications();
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
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween(
            begin: const Offset(0, -0.02),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        ),
      );
    },
  );
}

class StudentInboxPanel extends StatefulWidget {
  const StudentInboxPanel({
    super.key,
    required this.inbox,
    required this.onOpenAnnouncements,
    required this.onOpenNotifications,
    this.fullPage = false,
  });

  final StudentInboxState inbox;
  final VoidCallback onOpenAnnouncements;
  final VoidCallback onOpenNotifications;
  final bool fullPage;

  @override
  State<StudentInboxPanel> createState() => _StudentInboxPanelState();
}

class _InboxEntry {
  const _InboxEntry.announcement(this.announcement) : notification = null;
  const _InboxEntry.notification(this.notification) : announcement = null;

  final DemoAnnouncementItem? announcement;
  final DemoNotificationItem? notification;

  String get id => announcement?.id ?? notification!.id;
  bool get isAnnouncement => announcement != null;
}

class _StudentInboxPanelState extends State<StudentInboxPanel> {
  _InboxFilter _filter = _InboxFilter.all;
  String? _expandedKey;

  List<_InboxEntry> _entries(List<DemoAnnouncementItem> announcements) {
    final notifications = StudentInboxState.notifications;
    return switch (_filter) {
      _InboxFilter.announcements => [
        for (final item in announcements) _InboxEntry.announcement(item),
      ],
      _InboxFilter.notifications => [
        for (final item in notifications) _InboxEntry.notification(item),
      ],
      // Interleaved so both kinds are visible without scrolling.
      _InboxFilter.all => [
        for (
          var i = 0;
          i < notifications.length || i < announcements.length;
          i++
        ) ...[
          if (i < notifications.length)
            _InboxEntry.notification(notifications[i]),
          if (i < announcements.length)
            _InboxEntry.announcement(announcements[i]),
        ],
      ],
    };
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Material(
      color: palette.surface,
      elevation: widget.fullPage ? 0 : 10,
      shadowColor: Colors.black.withValues(alpha: 0.25),
      borderRadius: BorderRadius.circular(widget.fullPage ? 0 : 18),
      clipBehavior: Clip.antiAlias,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: widget.fullPage ? null : Border.all(color: palette.border),
          borderRadius: BorderRadius.circular(widget.fullPage ? 0 : 18),
        ),
        child: ValueListenableBuilder<Set<String>>(
          valueListenable: widget.inbox.readIds,
          builder: (context, read, _) => ValueListenableBuilder(
            valueListenable: AnnouncementStore.notifier,
            builder: (context, _, _) {
              final announcements = AnnouncementStore.publishedFor(
                StudentDashboardDemoData.profile.yearLevel,
              );
              final entries = _entries(announcements);
              final unread = widget.inbox.unreadCount(read);

              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 10, 0),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Updates',
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                        Flexible(
                          flex: 2,
                          child: TextButton(
                            onPressed: unread == 0
                                ? null
                                : widget.inbox.markAllRead,
                            child: const Text(
                              'Mark all as read',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: SegmentedButton<_InboxFilter>(
                        showSelectedIcon: false,
                        style: SegmentedButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          textStyle: Theme.of(context).textTheme.labelMedium,
                        ),
                        segments: [
                          const ButtonSegment(
                            value: _InboxFilter.all,
                            label: Text('All'),
                          ),
                          const ButtonSegment(
                            value: _InboxFilter.announcements,
                            label: Text('Announcements'),
                          ),
                          ButtonSegment(
                            value: _InboxFilter.notifications,
                            label: Text(
                              unread == 0
                                  ? 'Notifications'
                                  : 'Notifications ($unread)',
                            ),
                          ),
                        ],
                        selected: {_filter},
                        onSelectionChanged: (value) => setState(() {
                          _filter = value.first;
                          _expandedKey = null;
                        }),
                      ),
                    ),
                  ),
                  Divider(height: 1, color: palette.border),
                  Flexible(
                    child: entries.isEmpty
                        ? _EmptyInbox(filter: _filter)
                        : ListView.separated(
                            shrinkWrap: true,
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            itemCount: entries.length,
                            separatorBuilder: (_, _) => Divider(
                              height: 1,
                              indent: 68,
                              color: palette.border,
                            ),
                            itemBuilder: (context, index) {
                              final entry = entries[index];
                              final key =
                                  '${entry.isAnnouncement ? 'a' : 'n'}-${entry.id}';
                              final isUnread =
                                  !entry.isAnnouncement &&
                                  entry.notification!.isUnread &&
                                  !read.contains(entry.id);
                              return _InboxTile(
                                entry: entry,
                                isUnread: isUnread,
                                isExpanded: _expandedKey == key,
                                onTap: () {
                                  if (!entry.isAnnouncement) {
                                    widget.inbox.markRead(entry.id);
                                  }
                                  setState(
                                    () => _expandedKey = _expandedKey == key
                                        ? null
                                        : key,
                                  );
                                },
                                onViewDetails: entry.isAnnouncement
                                    ? widget.onOpenAnnouncements
                                    : widget.onOpenNotifications,
                              );
                            },
                          ),
                  ),
                  Divider(height: 1, color: palette.border),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 4,
                    ),
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      children: [
                        if (_filter != _InboxFilter.notifications)
                          TextButton(
                            onPressed: widget.onOpenAnnouncements,
                            child: const Text('All announcements'),
                          ),
                        if (_filter != _InboxFilter.announcements)
                          TextButton(
                            onPressed: widget.onOpenNotifications,
                            child: const Text('All notifications'),
                          ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _InboxTile extends StatelessWidget {
  const _InboxTile({
    required this.entry,
    required this.isUnread,
    required this.isExpanded,
    required this.onTap,
    required this.onViewDetails,
  });

  final _InboxEntry entry;
  final bool isUnread;
  final bool isExpanded;
  final VoidCallback onTap;
  final VoidCallback onViewDetails;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final theme = Theme.of(context);
    final isAnnouncement = entry.isAnnouncement;
    final title = isAnnouncement
        ? entry.announcement!.title
        : entry.notification!.title;
    final body = isAnnouncement
        ? entry.announcement!.body
        : entry.notification!.body;
    final meta = isAnnouncement
        ? '${entry.announcement!.date} · ${entry.announcement!.audience}'
        : entry.notification!.time;

    return Semantics(
      container: true,
      label:
          '${isAnnouncement ? 'Announcement' : 'Notification'}: $title${isUnread ? ', unread' : ''}',
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: isAnnouncement
                      ? palette.primary.withValues(alpha: 0.1)
                      : palette.muted.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  isAnnouncement
                      ? Symbols.campaign_rounded
                      : Symbols.notifications_rounded,
                  size: 20,
                  color: isAnnouncement ? palette.primary : palette.muted,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            title,
                            maxLines: isExpanded ? 3 : 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: isUnread
                                  ? FontWeight.w700
                                  : FontWeight.w600,
                            ),
                          ),
                        ),
                        if (isUnread) ...[
                          const SizedBox(width: 8),
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: palette.primary,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${isAnnouncement ? 'Announcement' : 'Notification'} · $meta',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: palette.muted,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      body,
                      maxLines: isExpanded ? null : 2,
                      overflow: isExpanded ? null : TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: palette.muted,
                      ),
                    ),
                    if (isExpanded)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton(
                          onPressed: onViewDetails,
                          style: TextButton.styleFrom(
                            padding: EdgeInsets.zero,
                            minimumSize: const Size(0, 36),
                          ),
                          child: const Text('View full details'),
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

class _EmptyInbox extends StatelessWidget {
  const _EmptyInbox({required this.filter});

  final _InboxFilter filter;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final label = switch (filter) {
      _InboxFilter.announcements => 'No announcements right now.',
      _InboxFilter.notifications => 'No notifications right now.',
      _InboxFilter.all => 'Nothing new right now.',
    };

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Symbols.inbox_rounded, size: 36, color: palette.muted),
          const SizedBox(height: 10),
          Text(
            label,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(color: palette.muted),
          ),
        ],
      ),
    );
  }
}
