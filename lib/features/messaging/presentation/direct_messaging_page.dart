import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/theme/app_colors.dart';
import '../../../demo/messaging_demo_data.dart';
import '../../../shared/widgets/lnu_read_receipt.dart';

/// Desktop version of Direct Messaging for students and guidance personnel: a
/// conversation list on the left and the active conversation on the right.
/// Messages stay on screen only.
class DirectMessagingPage extends StatefulWidget {
  const DirectMessagingPage({super.key, required this.role, this.unreadSink});

  final MessagingDemoRole role;

  /// Receives the total unread count so the header badge can follow it.
  final ValueNotifier<int>? unreadSink;

  @override
  State<DirectMessagingPage> createState() => _DirectMessagingPageState();
}

class _Conversation {
  _Conversation(DemoConversation source)
    : name = source.name,
      subtitle = source.subtitle,
      initials = source.initials,
      updatedAt = source.updatedAt,
      unread = source.unreadCount,
      messages = List.of(source.messages);

  final String name;
  final String subtitle;
  final String initials;
  String updatedAt;
  int unread;
  final List<DemoChatMessage> messages;

  String get preview => messages.isEmpty ? '' : messages.last.text;
}

class _DirectMessagingPageState extends State<DirectMessagingPage> {
  static const _narrowBreakpoint = 760.0;

  final _composer = TextEditingController();
  final _composerFocus = FocusNode();
  final _search = TextEditingController();
  final _scroll = ScrollController();
  late final List<_Conversation> _conversations;
  int _selected = 0;
  bool _threadOpen = false;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _conversations = MessagingDemoData.conversationsFor(widget.role)
        .map(_Conversation.new)
        .toList();
    // The first conversation is already on screen, so it counts as read.
    _conversations[_selected].unread = 0;
    _reportUnread();
  }

  @override
  void dispose() {
    _composer.dispose();
    _composerFocus.dispose();
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  List<int> get _visible {
    final q = _query.trim().toLowerCase();
    return [
      for (var i = 0; i < _conversations.length; i++)
        if (q.isEmpty ||
            _conversations[i].name.toLowerCase().contains(q) ||
            _conversations[i].preview.toLowerCase().contains(q))
          i,
    ];
  }

  void _reportUnread() {
    final sink = widget.unreadSink;
    if (sink == null) return;
    final total = _conversations.fold<int>(0, (sum, c) => sum + c.unread);
    // Deferred so the header badge is not rebuilt while this page builds.
    WidgetsBinding.instance.addPostFrameCallback((_) => sink.value = total);
  }

  void _select(int index) {
    setState(() {
      _selected = index;
      _threadOpen = true;
      _conversations[index].unread = 0;
    });
    _reportUnread();
    _jumpToLatest();
  }

  void _send() {
    final text = _composer.text.trim();
    if (text.isEmpty) return;
    setState(() {
      final conversation = _conversations[_selected];
      conversation.messages.add(
        DemoChatMessage(text: text, timestamp: _timeNow(), isOutgoing: true),
      );
      conversation.updatedAt = 'Now';
      _composer.clear();
    });
    _jumpToLatest(animate: true);
    _composerFocus.requestFocus();
  }

  String _timeNow() {
    final now = TimeOfDay.now();
    final hour = now.hourOfPeriod == 0 ? 12 : now.hourOfPeriod;
    final minute = now.minute.toString().padLeft(2, '0');
    return '$hour:$minute ${now.period == DayPeriod.am ? 'AM' : 'PM'}';
  }

  void _jumpToLatest({bool animate = false}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      final end = _scroll.position.maxScrollExtent;
      if (animate) {
        _scroll.animateTo(
          end,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      } else {
        _scroll.jumpTo(end);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final phone = MediaQuery.sizeOf(context).width < _narrowBreakpoint;
    return PopScope(
      // On phones the shell back button first returns from a thread to the list.
      canPop: !(phone && _threadOpen),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && phone && _threadOpen) {
          setState(() => _threadOpen = false);
        }
      },
      child: Scaffold(
        backgroundColor: palette.background,
        body: LayoutBuilder(
          builder: (context, constraints) {
            final narrow = constraints.maxWidth < _narrowBreakpoint;
            final list = _ConversationPanel(
              conversations: _conversations,
              visible: _visible,
              selected: narrow && !_threadOpen ? -1 : _selected,
              search: _search,
              compact: narrow,
              onQuery: (value) => setState(() => _query = value),
              onSelect: _select,
            );
            final thread = _visible.isEmpty
                ? const _EmptyState(
                    icon: Symbols.forum_rounded,
                    title: 'No conversations found',
                    message: 'Try a different name or keyword.',
                  )
                : _ThreadPanel(
                    conversation: _conversations[_selected],
                    scroll: _scroll,
                    composer: _composer,
                    focus: _composerFocus,
                    onSend: _send,
                    // Phones have no inbox title bar, so an open conversation
                    // keeps its own way back to the list.
                    onBack: narrow
                        ? () => setState(() => _threadOpen = false)
                        : null,
                  );
            return Padding(
              padding: EdgeInsets.fromLTRB(
                narrow ? 12 : 24,
                12,
                narrow ? 12 : 24,
                narrow ? 12 : 20,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1180),
                  child: Column(
                    children: [
                      const _DemoNote(),
                      const SizedBox(height: 10),
                      Expanded(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: palette.surface,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: palette.border),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(13),
                            child: narrow
                                ? (_threadOpen && _visible.isNotEmpty
                                      ? thread
                                      : list)
                                : Row(
                                    children: [
                                      SizedBox(width: 320, child: list),
                                      VerticalDivider(
                                        width: 1,
                                        color: palette.border,
                                      ),
                                      Expanded(child: thread),
                                    ],
                                  ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _DemoNote extends StatelessWidget {
  const _DemoNote();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Row(
      children: [
        Icon(Symbols.info_rounded, size: 18, color: palette.muted),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            'Demo Mode: messages and replies stay on this screen and are not sent or saved.',
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: palette.muted),
          ),
        ),
      ],
    );
  }
}

class _ConversationPanel extends StatelessWidget {
  const _ConversationPanel({
    required this.conversations,
    required this.visible,
    required this.selected,
    required this.search,
    required this.compact,
    required this.onQuery,
    required this.onSelect,
  });

  final List<_Conversation> conversations;
  final List<int> visible;
  final int selected;
  final TextEditingController search;

  /// Phones use the short labels from the mobile design.
  final bool compact;
  final ValueChanged<String> onQuery;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    // Short landscape phones scroll the header with the list instead of overflowing.
    final short = MediaQuery.sizeOf(context).height < 480;
    final header = <Widget>[
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Text(
          compact ? 'Inbox' : 'Conversations',
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
        child: TextField(
          controller: search,
          onChanged: onQuery,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: compact ? 'Search' : 'Search conversations',
            isDense: true,
            prefixIcon: const Icon(Symbols.search_rounded, size: 20),
            filled: true,
            fillColor: palette.background,
            contentPadding: const EdgeInsets.symmetric(vertical: 10),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide.none,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide.none,
            ),
          ),
        ),
      ),
      Divider(height: 1, color: palette.border),
    ];
    final tiles = [
      for (final index in visible)
        _ConversationTile(
          conversation: conversations[index],
          selected: index == selected,
          onTap: () => onSelect(index),
        ),
    ];
    if (short) {
      return ListView(
        children: [
          ...header,
          if (visible.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: _EmptyState(
                icon: Symbols.search_off_rounded,
                title: 'No matches',
                message: 'No conversation matches your search.',
              ),
            )
          else
            ...tiles,
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ...header,
        Expanded(
          child: visible.isEmpty
              ? const _EmptyState(
                  icon: Symbols.search_off_rounded,
                  title: 'No matches',
                  message: 'No conversation matches your search.',
                )
              : ListView.builder(
                  itemCount: visible.length,
                  itemBuilder: (context, i) => _ConversationTile(
                    conversation: conversations[visible[i]],
                    selected: visible[i] == selected,
                    onTap: () => onSelect(visible[i]),
                  ),
                ),
        ),
      ],
    );
  }
}

class _ConversationTile extends StatelessWidget {
  const _ConversationTile({
    required this.conversation,
    required this.selected,
    required this.onTap,
  });

  final _Conversation conversation;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final unread = conversation.unread > 0;
    return Semantics(
      button: true,
      selected: selected,
      label:
          '${conversation.name}, ${conversation.preview}'
          '${unread ? ', ${conversation.unread} unread' : ''}',
      excludeSemantics: true,
      child: Material(
        color: selected
            ? palette.primary.withValues(alpha: 0.08)
            : Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              border: Border(
                left: BorderSide(
                  color: selected ? palette.primary : Colors.transparent,
                  width: 3,
                ),
              ),
            ),
            child: Row(
              children: [
                _Avatar(initials: conversation.initials),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              conversation.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.titleSmall?.copyWith(
                                fontWeight: unread
                                    ? FontWeight.w700
                                    : FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            conversation.updatedAt,
                            maxLines: 1,
                            style: textTheme.labelSmall?.copyWith(
                              color: palette.muted,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              conversation.preview,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.bodySmall?.copyWith(
                                color: unread ? palette.text : palette.muted,
                                fontWeight: unread
                                    ? FontWeight.w600
                                    : FontWeight.normal,
                              ),
                            ),
                          ),
                          if (unread) ...[
                            const SizedBox(width: 8),
                            Container(
                              constraints: const BoxConstraints(minWidth: 20),
                              height: 20,
                              alignment: Alignment.center,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                              ),
                              decoration: BoxDecoration(
                                color: palette.primary,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                '${conversation.unread}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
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

class _ThreadPanel extends StatelessWidget {
  const _ThreadPanel({
    required this.conversation,
    required this.scroll,
    required this.composer,
    required this.focus,
    required this.onSend,
    required this.onBack,
  });

  final _Conversation conversation;
  final ScrollController scroll;
  final TextEditingController composer;
  final FocusNode focus;
  final VoidCallback onSend;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final messages = conversation.messages;
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: palette.border)),
          ),
          child: Row(
            children: [
              if (onBack != null)
                IconButton(
                  tooltip: 'Back to conversations',
                  onPressed: onBack,
                  icon: const Icon(Symbols.arrow_back_rounded),
                ),
              _Avatar(initials: conversation.initials, size: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      conversation.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleSmall
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      conversation.subtitle,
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
        Expanded(
          child: ColoredBox(
            color: palette.background,
            child: messages.isEmpty
                ? const _EmptyState(
                    icon: Symbols.chat_bubble_rounded,
                    title: 'No messages yet',
                    message: 'Write a message below to start the conversation.',
                  )
                : ListView.builder(
                    controller: scroll,
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                    itemCount: messages.length,
                    itemBuilder: (context, i) {
                      final message = messages[i];
                      final next = i + 1 < messages.length
                          ? messages[i + 1]
                          : null;
                      final endsGroup =
                          next == null || next.isOutgoing != message.isOutgoing;
                      return _Bubble(
                        message: message,
                        showTime: endsGroup,
                        showReceipt: i == latestOutgoingIndex(messages),
                      );
                    },
                  ),
          ),
        ),
        _Composer(controller: composer, focusNode: focus, onSend: onSend),
      ],
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({
    required this.message,
    required this.showTime,
    required this.showReceipt,
  });

  final DemoChatMessage message;
  final bool showTime;
  final bool showReceipt;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final outgoing = message.isOutgoing;
    return Align(
      alignment: outgoing ? Alignment.centerRight : Alignment.centerLeft,
      child: Padding(
        padding: EdgeInsets.only(bottom: showTime ? 12 : 3),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Column(
            crossAxisAlignment: outgoing
                ? CrossAxisAlignment.end
                : CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: outgoing
                      ? palette.primary.withValues(alpha: 0.12)
                      : palette.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: outgoing
                        ? palette.primary.withValues(alpha: 0.25)
                        : palette.border,
                  ),
                ),
                child: Text(message.text),
              ),
              if (showTime) ...[
                const SizedBox(height: 3),
                Text(
                  message.timestamp,
                  style: Theme.of(context).textTheme.labelSmall
                      ?.copyWith(color: palette.muted, fontSize: 10.5),
                ),
              ],
              if (showReceipt) ...[
                const SizedBox(height: 2),
                LnuReadReceipt(message: message),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Composer extends StatelessWidget {
  const _Composer({
    required this.controller,
    required this.focusNode,
    required this.onSend,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border(top: BorderSide(color: palette.border)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: TextField(
              controller: controller,
              focusNode: focusNode,
              minLines: 1,
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                hintText: 'Write a demo message...',
                isDense: true,
                filled: true,
                fillColor: palette.background,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(22),
                  borderSide: BorderSide.none,
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(22),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          IconButton.filled(
            tooltip: 'Add message to local preview',
            onPressed: onSend,
            icon: const Icon(Symbols.send_rounded, size: 20),
          ),
        ],
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.initials, this.size = 44});

  final String initials;
  final double size;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return CircleAvatar(
      radius: size / 2,
      backgroundColor: palette.primary.withValues(alpha: 0.1),
      child: Text(
        initials,
        style: TextStyle(
          color: palette.primary,
          fontWeight: FontWeight.w700,
          fontSize: size * 0.3,
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 36, color: palette.muted),
            const SizedBox(height: 10),
            Text(
              title,
              style: Theme.of(context).textTheme.titleSmall
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: palette.muted),
            ),
          ],
        ),
      ),
    );
  }
}
