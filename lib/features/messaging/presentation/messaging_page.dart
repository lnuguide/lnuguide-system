import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/theme/app_colors.dart';
import '../../../demo/messaging_demo_data.dart';
import '../../../shared/widgets/lnu_read_receipt.dart';
import '../../../shared/widgets/lnu_shell_scope.dart';

class MessagingPage extends StatefulWidget {
  const MessagingPage({super.key, required this.role, this.unreadSink});

  final MessagingDemoRole role;

  /// Optional: receives the total unread count so a header badge can follow it.
  final ValueNotifier<int>? unreadSink;

  @override
  State<MessagingPage> createState() => _MessagingPageState();
}

class _MessagingPageState extends State<MessagingPage> {
  static const _mobileBreakpoint = 760.0;
  final _messageController = TextEditingController();
  final _messageFocusNode = FocusNode();
  final _listScrollController = ScrollController();
  late final List<_ConversationState> _conversations;
  int _selectedIndex = 0;
  bool _mobileThreadOpen = false;

  bool get _isStudent => widget.role == MessagingDemoRole.student;

  @override
  void initState() {
    super.initState();
    _conversations = MessagingDemoData.conversationsFor(widget.role)
        .map(_ConversationState.new)
        .toList();
  }

  @override
  void dispose() {
    _messageController.dispose();
    _messageFocusNode.dispose();
    _listScrollController.dispose();
    super.dispose();
  }

  void _selectConversation(int index) {
    setState(() {
      _selectedIndex = index;
      _mobileThreadOpen = true;
      _conversations[index].unreadCount = 0;
    });
    _reportUnread();
  }

  void _reportUnread() {
    widget.unreadSink?.value = _conversations.fold<int>(
      0,
      (sum, c) => sum + c.unreadCount,
    );
  }

  void _sendLocalMessage() {
    final text = _messageController.text.trim();
    if (text.isEmpty) return;

    setState(() {
      _conversations[_selectedIndex].messages.add(
        DemoChatMessage(text: text, timestamp: _timeNow(), isOutgoing: true),
      );
      _conversations[_selectedIndex].preview = text;
      _conversations[_selectedIndex].updatedAt = 'Now';
      _messageController.clear();
    });
    _scrollToLatest();
    _messageFocusNode.requestFocus();
  }

  String _timeNow() {
    final now = TimeOfDay.now();
    final hour = now.hourOfPeriod == 0 ? 12 : now.hourOfPeriod;
    final minute = now.minute.toString().padLeft(2, '0');
    final suffix = now.period == DayPeriod.am ? 'AM' : 'PM';
    return '$hour:$minute $suffix';
  }

  void _scrollToLatest() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_listScrollController.hasClients) {
        _listScrollController.animateTo(
          _listScrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  // On short landscape screens the notice scrolls with the content so the
  // conversation and composer keep enough room.
  bool get _isShortScreen => MediaQuery.sizeOf(context).height < 500;

  // Layout decisions use the space this page really gets, because the guidance
  // sidebar takes part of the screen width on phones.
  bool _compactLayout = false;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        _compactLayout = constraints.maxWidth < _mobileBreakpoint;
        return _buildScaffold(context, _compactLayout);
      },
    );
  }

  Widget _buildScaffold(BuildContext context, bool isCompact) {
    return Scaffold(
      // Phones show the inbox full screen without a second title bar or back
      // arrow; the shell navigation returns to the dashboard.
      appBar: isCompact || LnuShellScope.hidesAppBar(context)
          ? null
          : AppBar(
              title: const Text('Direct Messaging'),
              actions: const [
                Padding(
                  padding: EdgeInsets.only(right: 16),
                  child: Center(child: _DemoBadge()),
                ),
              ],
            ),
      body: Column(
        children: [
          if (!_isShortScreen) const _DemoNotice(),
          Expanded(
            child: isCompact
                ? _mobileThreadOpen
                      ? _buildThread(_conversations[_selectedIndex])
                      : _buildConversationList(isCompact: true)
                : _buildDesktopLayout(),
          ),
        ],
      ),
    );
  }

  Widget _buildDesktopLayout() {
    return Row(
      children: [
        SizedBox(width: 330, child: _buildConversationList(isCompact: false)),
        const VerticalDivider(width: 1),
        Expanded(child: _buildThread(_conversations[_selectedIndex])),
      ],
    );
  }

  Widget _buildConversationList({required bool isCompact}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
          child: Text(
            isCompact
                ? 'Inbox'
                : _isStudent
                ? 'Guidance conversations'
                : 'Student conversations',
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
        Expanded(
          child: ListView.separated(
            itemCount: _conversations.length + (_isShortScreen ? 1 : 0),
            separatorBuilder: (context, index) =>
                const Divider(height: 1, indent: 76),
            itemBuilder: (context, index) {
              if (_isShortScreen) {
                if (index == 0) return const _DemoNotice();
                index -= 1;
              }
              final conversation = _conversations[index];
              return _ConversationTile(
                conversation: conversation,
                selected: !isCompact && index == _selectedIndex,
                onTap: () => _selectConversation(index),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildThread(_ConversationState conversation) {
    return Column(
      children: [
        // Phones have no inbox title bar, so an open conversation keeps its own
        // slim bar with the only way back to the conversation list.
        if (_compactLayout)
          _MobileThreadBar(
            conversation: conversation,
            onBack: () => setState(() => _mobileThreadOpen = false),
          )
        else
          _ThreadHeader(conversation: conversation),
        Expanded(
          child: ListView.builder(
            controller: _listScrollController,
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
            itemCount: conversation.messages.length + (_isShortScreen ? 1 : 0),
            itemBuilder: (context, index) {
              if (_isShortScreen) {
                if (index == 0) {
                  return const Padding(
                    padding: EdgeInsets.only(bottom: 12),
                    child: _DemoNotice(),
                  );
                }
                index -= 1;
              }
              return _MessageBubble(
                message: conversation.messages[index],
                showReceipt:
                    index == latestOutgoingIndex(conversation.messages),
              );
            },
          ),
        ),
        _MessageComposer(
          controller: _messageController,
          focusNode: _messageFocusNode,
          onSend: _sendLocalMessage,
        ),
      ],
    );
  }
}

class _ConversationState {
  _ConversationState(DemoConversation conversation)
    : id = conversation.id,
      name = conversation.name,
      subtitle = conversation.subtitle,
      initials = conversation.initials,
      updatedAt = conversation.updatedAt,
      unreadCount = conversation.unreadCount,
      messages = List.of(conversation.messages),
      preview = conversation.messages.isEmpty
          ? ''
          : conversation.messages.last.text;

  final String id;
  final String name;
  final String subtitle;
  final String initials;
  String updatedAt;
  int unreadCount;
  String preview;
  final List<DemoChatMessage> messages;
}

class _ConversationTile extends StatelessWidget {
  const _ConversationTile({
    required this.conversation,
    required this.selected,
    required this.onTap,
  });

  final _ConversationState conversation;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? context.palette.primary.withValues(alpha: 0.06)
          : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          child: Row(
            children: [
              _Avatar(initials: conversation.initials),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          flex: 3,
                          child: Text(
                            conversation.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleSmall
                                ?.copyWith(fontWeight: FontWeight.w600),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          flex: 2,
                          child: Text(
                            conversation.updatedAt,
                            maxLines: 1,
                            textAlign: TextAlign.end,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(color: context.palette.muted),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      conversation.preview,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: conversation.unreadCount > 0
                            ? context.palette.text
                            : context.palette.muted,
                        fontWeight: conversation.unreadCount > 0
                            ? FontWeight.w600
                            : FontWeight.normal,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      conversation.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelSmall
                          ?.copyWith(color: context.palette.muted),
                    ),
                  ],
                ),
              ),
              if (conversation.unreadCount > 0) ...[
                const SizedBox(width: 8),
                Container(
                  constraints: const BoxConstraints(minWidth: 20),
                  height: 20,
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  decoration: BoxDecoration(
                    color: context.palette.primary,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    '${conversation.unreadCount}',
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
        ),
      ),
    );
  }
}

class _MobileThreadBar extends StatelessWidget {
  const _MobileThreadBar({required this.conversation, required this.onBack});

  final _ConversationState conversation;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(4, 6, 16, 6),
      decoration: BoxDecoration(
        color: context.palette.surface,
        border: Border(bottom: BorderSide(color: context.palette.border)),
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Back to conversations',
            onPressed: onBack,
            icon: const Icon(Symbols.arrow_back_rounded),
          ),
          _Avatar(initials: conversation.initials, size: 34),
          const SizedBox(width: 10),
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
                  style: Theme.of(context).textTheme.labelSmall
                      ?.copyWith(color: context.palette.muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ThreadHeader extends StatelessWidget {
  const _ThreadHeader({required this.conversation});

  final _ConversationState conversation;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: BoxDecoration(
        color: context.palette.surface,
        border: Border(bottom: BorderSide(color: context.palette.border)),
      ),
      child: Row(
        children: [
          _Avatar(initials: conversation.initials, size: 40),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  conversation.name,
                  style: Theme.of(context).textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                Text(
                  conversation.subtitle,
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: context.palette.muted),
                ),
              ],
            ),
          ),
          Icon(Symbols.lock_rounded, color: context.palette.muted, size: 18),
          const SizedBox(width: 6),
          Text(
            'Demo thread',
            style: Theme.of(context).textTheme.labelSmall
                ?.copyWith(color: context.palette.muted),
          ),
        ],
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({required this.message, this.showReceipt = false});

  final DemoChatMessage message;
  final bool showReceipt;

  @override
  Widget build(BuildContext context) {
    final outgoing = message.isOutgoing;
    final background = outgoing
        ? context.palette.primary
        : context.palette.surface;

    return Align(
      alignment: outgoing ? Alignment.centerRight : Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.sizeOf(context).width < 560 ? 290 : 440,
          ),
          child: Column(
            crossAxisAlignment: outgoing
                ? CrossAxisAlignment.end
                : CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 11,
                ),
                decoration: BoxDecoration(
                  color: background,
                  borderRadius: BorderRadius.only(
                    topLeft: const Radius.circular(16),
                    topRight: const Radius.circular(16),
                    bottomLeft: Radius.circular(outgoing ? 16 : 4),
                    bottomRight: Radius.circular(outgoing ? 4 : 16),
                  ),
                  border: outgoing
                      ? null
                      : Border.all(color: context.palette.border),
                ),
                child: Text(
                  message.text,
                  style: TextStyle(
                    color: outgoing ? Colors.white : context.palette.text,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                message.timestamp,
                style: Theme.of(context).textTheme.labelSmall
                    ?.copyWith(color: context.palette.muted, fontSize: 10),
              ),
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

class _MessageComposer extends StatelessWidget {
  const _MessageComposer({
    required this.controller,
    required this.focusNode,
    required this.onSend,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
      decoration: BoxDecoration(
        color: context.palette.surface,
        border: Border(top: BorderSide(color: context.palette.border)),
      ),
      child: SafeArea(
        top: false,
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
                textInputAction: TextInputAction.newline,
                decoration: InputDecoration(
                  hintText: 'Write a demo message...',
                  filled: true,
                  fillColor: context.palette.background,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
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
                onSubmitted: (_) => onSend(),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              tooltip: 'Add message to local preview',
              onPressed: onSend,
              icon: const Icon(Symbols.send_rounded),
            ),
          ],
        ),
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.initials, this.size = 46});

  final String initials;
  final double size;

  @override
  Widget build(BuildContext context) {
    return CircleAvatar(
      radius: size / 2,
      backgroundColor: context.palette.primary.withValues(alpha: 0.1),
      child: Text(
        initials,
        style: TextStyle(
          color: context.palette.primary,
          fontWeight: FontWeight.w700,
          fontSize: size * 0.3,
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
        'DEMO MODE',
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
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      color: const Color(0xFFFFF7E6),
      child: const Row(
        children: [
          Icon(Symbols.info_rounded, size: 18, color: AppColors.darkMaroon),
          SizedBox(width: 9),
          Expanded(
            child: Text(
              'Demo Mode: messages and replies stay on this screen and are not sent or saved.',
              style: TextStyle(fontSize: 12, color: AppColors.darkText),
            ),
          ),
        ],
      ),
    );
  }
}
