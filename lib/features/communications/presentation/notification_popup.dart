import 'package:flutter/material.dart';

import '../../../core/live/community_repository.dart';
import '../../../core/live/notification_feed.dart';
import '../../../core/live/live_session.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/lnu_page_layout.dart';
import '../../../shared/widgets/lnu_shell_scope.dart';

Future<void> showFullScreenNotifications(
  BuildContext context, {
  required NotificationFeed feed,
  required ValueChanged<LiveNotification> onOpen,
}) {
  final navigator = Navigator.of(context, rootNavigator: true);
  return navigator.push<void>(
    MaterialPageRoute<void>(
      builder: (context) => Scaffold(
        appBar: AppBar(title: const Text('Notifications')),
        body: NotificationList(
          feed: feed,
          fullPage: true,
          showTitle: false,
          onOpen: (item) {
            navigator.pop();
            onOpen(item);
          },
        ),
      ),
    ),
  );
}

Future<void> showNotificationPopup(
  BuildContext context, {
  required NotificationFeed feed,
  required ValueChanged<LiveNotification> onOpen,
  required VoidCallback onViewAll,
}) => showGeneralDialog<void>(
  context: context,
  barrierDismissible: true,
  barrierLabel: 'Close notifications',
  barrierColor: Colors.transparent,
  pageBuilder: (dialogContext, _, _) => SafeArea(
    child: Align(
      alignment: Alignment.topRight,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 60, 12, 12),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 420,
            maxHeight: (MediaQuery.sizeOf(dialogContext).height - 90).clamp(
              200.0,
              620.0,
            ),
          ),
          child: Material(
            elevation: 10,
            borderRadius: BorderRadius.circular(20),
            clipBehavior: Clip.antiAlias,
            child: NotificationList(
              feed: feed,
              onOpen: (item) {
                Navigator.of(dialogContext).pop();
                onOpen(item);
              },
              onViewAll: () {
                Navigator.of(dialogContext).pop();
                onViewAll();
              },
            ),
          ),
        ),
      ),
    ),
  ),
);

class NotificationList extends StatefulWidget {
  const NotificationList({
    super.key,
    required this.feed,
    required this.onOpen,
    this.onViewAll,
    this.fullPage = false,
    this.showTitle = true,
  });
  final NotificationFeed feed;
  final ValueChanged<LiveNotification> onOpen;
  final VoidCallback? onViewAll;
  final bool fullPage;
  final bool showTitle;
  @override
  State<NotificationList> createState() => _NotificationListState();
}

class _NotificationListState extends State<NotificationList> {
  bool _unreadOnly = false;
  bool _saving = false;

  Future<void> _read(List<String> ids, {LiveNotification? open}) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await widget.feed.markRead(ids);
      if (mounted && open != null) widget.onOpen(open);
    } catch (error) {
      debugPrint('Could not mark notifications read: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Could not save read status. Check your connection and try again.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.feed,
    builder: (context, _) {
      final feed = widget.feed;
      final items = feed.items;
      final visible = _unreadOnly
          ? items.where((item) => !feed.isRead(item)).toList()
          : items;
      final unread = items
          .where((item) => !feed.isRead(item))
          .map((item) => item.id)
          .toList();
      // Phones keep the read-all action on the filter row so the list gets the
      // full width and no separate action row is needed.
      final compact = MediaQuery.sizeOf(context).width < 700;
      return CustomScrollView(
        shrinkWrap: true,
        slivers: [
          if (widget.showTitle)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 16, 12, 0),
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'Notifications',
                      style: Theme.of(context).textTheme.titleLarge
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    if (!compact)
                      TextButton(
                        onPressed: !feed.ready || unread.isEmpty || _saving
                            ? null
                            : () => _read(unread),
                        child: const Text('Mark all as read'),
                      ),
                  ],
                ),
              ),
            ),
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                18,
                compact ? (widget.showTitle ? 4 : 16) : 4,
                compact ? 8 : 18,
                4,
              ),
              child: Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  ChoiceChip(
                    label: const Text('All'),
                    selected: !_unreadOnly,
                    onSelected: (_) => setState(() => _unreadOnly = false),
                  ),
                  ChoiceChip(
                    label: const Text('Unread'),
                    selected: _unreadOnly,
                    onSelected: (_) => setState(() => _unreadOnly = true),
                  ),
                  if (compact)
                    TextButton(
                      onPressed: !feed.ready || unread.isEmpty || _saving
                          ? null
                          : () => _read(unread),
                      child: const Text('Mark all as read'),
                    ),
                ],
              ),
            ),
          ),
          if (feed.errors.isNotEmpty || LiveSession.feedError.value != null)
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.all(12),
                child: Text(
                  'Some notifications could not load. Check your connection.',
                ),
              ),
            ),
          if (!feed.ready && feed.errors.isEmpty)
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: Center(child: CircularProgressIndicator()),
              ),
            )
          else if (visible.isEmpty)
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 36, horizontal: 20),
                child: Column(
                  children: [
                    Icon(Icons.notifications_none, size: 36),
                    SizedBox(height: 8),
                    Text('No notifications to show'),
                  ],
                ),
              ),
            )
          else
            SliverList(
              delegate: SliverChildBuilderDelegate((context, index) {
                final item = visible[index];
                final unread = !feed.isRead(item);
                final color = item.critical
                    ? Theme.of(context).colorScheme.error
                    : context.palette.primary;
                final icon = switch (item.destination) {
                  NotificationDestination.messages => Icons.chat_bubble_outline,
                  NotificationDestination.announcement =>
                    Icons.campaign_outlined,
                  NotificationDestination.form ||
                  NotificationDestination.submission =>
                    Icons.assignment_outlined,
                  NotificationDestination.verification =>
                    Icons.fact_check_outlined,
                  NotificationDestination.emergency => Icons.emergency_outlined,
                };
                return ListTile(
                  enabled: !_saving && feed.readsReady,
                  leading: CircleAvatar(
                    backgroundColor: color.withValues(alpha: .1),
                    child: Icon(icon, color: color),
                  ),
                  title: Text(
                    item.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: unread ? FontWeight.bold : FontWeight.w500,
                    ),
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        item.date == null
                            ? 'Date unavailable'
                            : formatShortDateTime(item.date!.toLocal()),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                  trailing: unread
                      ? Icon(
                          Icons.circle,
                          size: 10,
                          color: context.palette.primary,
                        )
                      : null,
                  onTap: () => _read([item.id], open: item),
                );
              }, childCount: visible.length),
            ),
          if (widget.onViewAll != null)
            SliverToBoxAdapter(
              child: TextButton(
                onPressed: widget.onViewAll,
                child: const Text('View all notifications'),
              ),
            ),
        ],
      );
    },
  );
}

class LiveNotificationsListPage extends StatelessWidget {
  const LiveNotificationsListPage({
    super.key,
    required this.feed,
    required this.onOpen,
  });
  final NotificationFeed feed;
  final ValueChanged<LiveNotification> onOpen;
  @override
  Widget build(BuildContext context) => Scaffold(
    body: MediaQuery.sizeOf(context).width < 700
        ? NotificationList(
            feed: feed,
            onOpen: onOpen,
            fullPage: true,
            showTitle: !LnuShellScope.hidesAppBar(context),
          )
        : LnuPageLayout(
            maxWidth: 900,
            child: SizedBox(
              height: (MediaQuery.sizeOf(context).height - 100).clamp(
                300.0,
                900.0,
              ),
              child: Card(
                child: NotificationList(
                  feed: feed,
                  onOpen: onOpen,
                  fullPage: true,
                ),
              ),
            ),
          ),
  );
}
