import 'package:flutter/material.dart';

import '../../../core/live/community_repository.dart';
import '../../../core/live/direct_message_repository.dart';
import '../../../core/live/live_session.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/lnu_shell_scope.dart';

class LiveDirectMessagingPage extends StatefulWidget {
  const LiveDirectMessagingPage({super.key, this.initialConversationId});
  final String? initialConversationId;

  @override
  State<LiveDirectMessagingPage> createState() =>
      _LiveDirectMessagingPageState();
}

class _LiveDirectMessagingPageState extends State<LiveDirectMessagingPage>
    with WidgetsBindingObserver {
  final _composer = TextEditingController();
  final _repository = DirectMessageRepository.instance;
  late final _user = LiveSession.user!;
  late final _conversations = _repository.inbox(
    uid: _user.uid,
    isGuidance: _user.isGuidance,
  );
  DirectConversation? _selected;
  bool _initialSelectionApplied = false;
  bool _sending = false;
  bool _opening = false;
  String? _error;
  String _search = '';
  bool _showArchived = false;
  String? _reading;
  String? _readFailure;
  Map<String, GuidanceContact> _contacts = {};
  bool _loadingContacts = false;
  int _contactRequest = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (!_user.isGuidance) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _loadContacts();
      });
    }
  }

  Future<void> _loadContacts() async {
    if (_loadingContacts) return;
    _loadingContacts = true;
    final request = ++_contactRequest;
    try {
      final contacts = await _repository.contacts();
      if (mounted && request == _contactRequest) {
        setState(
          () => _contacts = {
            for (final contact in contacts) contact.uid: contact,
          },
        );
      }
    } catch (error) {
      debugPrint('Could not load Guidance names: $error');
      if (mounted && request == _contactRequest) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(
            content: const Text(
              'Could not load Guidance names. Email addresses are shown instead.',
            ),
            action: SnackBarAction(label: 'Retry', onPressed: _loadContacts),
          ),
        );
      }
    } finally {
      _loadingContacts = false;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      setState(() {});
      if (!_user.isGuidance) _loadContacts();
    }
  }

  @override
  void dispose() {
    _composer.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _select(DirectConversation conversation) {
    setState(() {
      _selected = conversation;
      _composer.clear();
      _error = null;
      _readFailure = null;
    });
  }

  Future<void> _start(List<DirectConversationStatus> conversations) async {
    if (_opening) return;
    setState(() => _opening = true);
    final request = ++_contactRequest;
    try {
      final contacts = await _repository.contacts();
      if (!mounted) return;
      if (request == _contactRequest) {
        setState(
          () => _contacts = {
            for (final contact in contacts) contact.uid: contact,
          },
        );
      }
      final contact = await showDialog<GuidanceContact>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Choose Guidance Personnel'),
          content: SizedBox(
            width: 420,
            child: contacts.isEmpty
                ? const Text(
                    'No Guidance accounts are available yet. Guidance Personnel must sign in before they appear here.',
                  )
                : SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final contact in contacts)
                          ListTile(
                            title: Text(contact.displayName),
                            subtitle: contact.displayName == contact.email
                                ? null
                                : Text(contact.email),
                            onTap: () => Navigator.pop(context, contact),
                          ),
                      ],
                    ),
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
          ],
        ),
      );
      if (contact == null || !mounted) return;
      final existing = conversations.where(
        (c) => c.conversation.guidanceUid == contact.uid,
      );
      if (existing.isNotEmpty) {
        final status = existing.first;
        if (status.hidden || status.inbox.archived) {
          await _repository.restore(
            conversationId: status.conversation.id,
            uid: _user.uid,
          );
        }
        if (mounted) _select(status.conversation);
        return;
      }

      final student = LiveSession.roster.value.where((r) => r.uid == _user.uid);
      if (student.length != 1) {
        throw StateError('Student profile is unavailable.');
      }
      await _repository.start(
        studentUid: _user.uid,
        studentName: student.single.fullName,
        studentId: student.single.studentId,
        contact: contact,
      );
      if (!mounted) return;
      _select(
        DirectConversation(
          id: '${_user.uid}__${contact.uid}',
          studentUid: _user.uid,
          guidanceUid: contact.uid,
          studentName: student.single.fullName,
          studentId: student.single.studentId,
          guidanceEmail: contact.email,
        ),
      );
    } catch (error) {
      debugPrint('Could not start conversation: $error');
      if (mounted) {
        setState(
          () => _error = 'Could not open the conversation. Check your connection and try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  Future<void> _changeInbox(
    DirectConversationStatus status,
    String action,
  ) async {
    if (action == 'delete') {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Delete from your inbox?'),
          content: const Text(
            'This hides the conversation only for you. Messages are retained and it reappears when the other person sends a new message.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Delete from inbox'),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
    }
    try {
      if (action == 'delete') {
        await _repository.hide(
          conversationId: status.conversation.id,
          uid: _user.uid,
        );
      } else {
        await _repository.setArchived(
          conversationId: status.conversation.id,
          uid: _user.uid,
          archived: action == 'archive',
        );
      }
      if (mounted && _selected?.id == status.conversation.id) {
        setState(() {
          _selected = null;
          _error = null;
        });
      }
    } catch (error) {
      debugPrint('Could not update inbox: $error');
      if (mounted) {
        setState(
          () => _error = 'Could not update your inbox. Check your connection and try again.',
        );
      }
    }
  }

  void _markVisibleRead(DirectConversationStatus status) {
    if (status.messages.isEmpty ||
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed ||
        ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    final latest = status.messages.first;
    if (latest.createdAt == null ||
        (status.ownReceipt?.includes(latest) ?? false)) {
      return;
    }
    final key = '${status.conversation.id}:${latest.id}';
    if (_reading == key || _readFailure == key) return;
    _reading = key;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted ||
          _selected?.id != status.conversation.id ||
          WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed ||
          ModalRoute.of(context)?.isCurrent != true) {
        if (_reading == key) _reading = null;
        return;
      }
      try {
        await _repository.markRead(
          conversationId: status.conversation.id,
          uid: _user.uid,
          message: latest,
        );
      } catch (error) {
        debugPrint('Could not update read receipt: $error');
        if (mounted) {
          setState(() {
            _readFailure = key;
            _error = 'Could not update read status. Check your connection.';
          });
        }
      } finally {
        if (_reading == key) _reading = null;
      }
    });
  }

  Future<void> _send() async {
    final selected = _selected;
    final text = _composer.text.trim();
    if (selected == null || _sending || text.isEmpty) return;
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await _repository.send(
        conversationId: selected.id,
        senderUid: _user.uid,
        text: text,
      );
      if (mounted &&
          _selected?.id == selected.id &&
          _composer.text.trim() == text) {
        _composer.clear();
      }
    } catch (error) {
      debugPrint('Could not send message: $error');
      if (mounted) {
        setState(
          () =>
              _error = 'Message not sent. Check your connection and try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: LiveSession.roster,
    builder: (context, _) => _buildPage(context),
  );

  Widget _buildPage(BuildContext context) {
    final palette = context.palette;
    // Phones open the inbox full screen: the shell already provides navigation,
    // so no second title bar or back arrow is drawn here.
    final phone = MediaQuery.sizeOf(context).width < 700;
    return Scaffold(
      appBar: phone || LnuShellScope.hidesAppBar(context)
          ? null
          : AppBar(title: const Text('Direct Messaging')),
      backgroundColor: palette.background,
      body: StreamBuilder<List<DirectConversationStatus>>(
        stream: _conversations,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(
              child: Text(
                'Could not load conversations. Check your connection and reopen this page.',
              ),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final conversations = snapshot.requireData;
          if (!_initialSelectionApplied &&
              widget.initialConversationId != null) {
            _initialSelectionApplied = true;
            _selected = conversations
                .where(
                  (status) =>
                      status.conversation.id == widget.initialConversationId,
                )
                .firstOrNull
                ?.conversation;
          }
          final selected = conversations.where(
            (status) => status.conversation.id == _selected?.id,
          );
          return LayoutBuilder(
            builder: (context, constraints) {
              final narrow = constraints.maxWidth < 760;
              final list = _conversationList(conversations);
              final thread = _selected == null || selected.isEmpty
                  ? _empty(
                      Icons.forum_outlined,
                      'Your conversations',
                      'Select a conversation to view messages.',
                    )
                  : _thread(narrow, selected.first);
              return Padding(
                padding: EdgeInsets.all(narrow ? 8 : 20),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1200),
                    child: Container(
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        color: palette.surface,
                        border: Border.all(color: palette.border),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: narrow
                          ? (_selected == null ? list : thread)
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
              );
            },
          );
        },
      ),
    );
  }

  String _name(DirectConversation conversation) => _user.isGuidance
      ? LiveSession.roster.value
                .where((student) => student.uid == conversation.studentUid)
                .firstOrNull
                ?.fullName ??
            conversation.studentName
      : _contacts[conversation.guidanceUid]?.displayName ??
            conversation.guidanceEmail;

  Widget _avatar(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    final initials = parts
        .where((p) => p.isNotEmpty)
        .take(2)
        .map((p) => p.characters.first.toUpperCase())
        .join();
    return CircleAvatar(
      radius: 22,
      backgroundColor: context.palette.primary.withValues(alpha: 0.1),
      child: Text(
        initials.isEmpty ? '?' : initials,
        style: TextStyle(
          color: context.palette.primary,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _empty(IconData icon, String title, String message) => Center(
    child: SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 30,
              backgroundColor: context.palette.primary.withValues(alpha: 0.08),
              child: Icon(icon, size: 28, color: context.palette.primary),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(color: context.palette.muted),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _conversationList(List<DirectConversationStatus> conversations) {
    final palette = context.palette;
    final compact = MediaQuery.sizeOf(context).width < 700;
    final visible = conversations
        .where(
          (c) =>
              !c.hidden &&
              c.inbox.archived == _showArchived &&
              (_name(c.conversation)
                      .toLowerCase()
                      .contains(_search.toLowerCase()) ||
                  (!_user.isGuidance &&
                      c.conversation.guidanceEmail.toLowerCase().contains(
                        _search.toLowerCase(),
                      )) ||
                  (_user.isGuidance &&
                      c.conversation.studentId.toLowerCase().contains(
                        _search.toLowerCase(),
                      ))),
        )
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 16, 14),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  compact ? 'Inbox' : 'Conversations',
                  style: Theme.of(context).textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              if (!_user.isGuidance)
                IconButton.filled(
                  tooltip: 'New conversation',
                  onPressed: _opening ? null : () => _start(conversations),
                  icon: _opening
                      ? const Icon(Icons.hourglass_empty)
                      : const Icon(Icons.edit_outlined),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
          child: TextField(
            onChanged: (value) => setState(() => _search = value.trim()),
            decoration: InputDecoration(
              hintText: compact ? 'Search' : 'Search conversations',
              prefixIcon: const Icon(Icons.search),
              filled: true,
              fillColor: palette.background,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
              isDense: true,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Wrap(
            spacing: 8,
            children: [
              ChoiceChip(
                label: const Text('Inbox'),
                selected: !_showArchived,
                onSelected: (_) => setState(() => _showArchived = false),
              ),
              ChoiceChip(
                label: const Text('Archived'),
                selected: _showArchived,
                onSelected: (_) => setState(() => _showArchived = true),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Divider(height: 1, color: palette.border),
        if (_error != null && _selected == null)
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        Expanded(
          child: visible.isEmpty
              ? _empty(
                  Icons.chat_bubble_outline,
                  _search.isNotEmpty
                      ? 'No matches'
                      : _showArchived
                      ? 'No archived conversations'
                      : 'No conversations found',
                  conversations.isEmpty && !_showArchived
                      ? (_user.isGuidance
                            ? 'Students can contact you here.'
                            : 'Choose Guidance Personnel to start a conversation.')
                      : 'Try a different name or student ID.',
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(8),
                  itemCount: visible.length,
                  itemBuilder: (context, index) {
                    final status = visible[index];
                    final conversation = status.conversation;
                    final selected = _selected?.id == conversation.id;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Material(
                        color: selected
                            ? palette.primary.withValues(alpha: 0.08)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(14),
                        child: ListTile(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          selected: selected,
                          leading: _avatar(_name(conversation)),
                          title: Text(
                            _name(conversation),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            _user.isGuidance
                                ? conversation.studentId
                                : 'Guidance Personnel',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (status.unreadCount > 0)
                                Badge(label: Text('${status.unreadCount}')),
                              PopupMenuButton<String>(
                                tooltip: 'Conversation actions',
                                onSelected: (action) =>
                                    _changeInbox(status, action),
                                itemBuilder: (_) => [
                                  PopupMenuItem(
                                    value: _showArchived
                                        ? 'unarchive'
                                        : 'archive',
                                    child: Text(
                                      _showArchived ? 'Unarchive' : 'Archive',
                                    ),
                                  ),
                                  const PopupMenuItem(
                                    value: 'delete',
                                    child: Text('Delete from inbox'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          onTap: () => _select(conversation),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _thread(bool narrow, DirectConversationStatus status) {
    _markVisibleRead(status);
    final messages = status.messages;
    return Column(
      children: [
        ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 8,
          ),
          leading: narrow
              ? IconButton(
                  tooltip: 'Back to conversations',
                  onPressed: () => setState(() {
                    _selected = null;
                    _error = null;
                  }),
                  icon: const Icon(Icons.arrow_back),
                )
              : _avatar(_name(_selected!)),
          title: Text(
            _name(_selected!),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          subtitle: Text(
            _user.isGuidance ? _selected!.studentId : 'Guidance Personnel',
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: Builder(
            builder: (context) {
              if (messages.isEmpty) {
                return _empty(
                  Icons.chat_bubble_outline,
                  'Start the conversation',
                  'No messages yet. Write the first message below.',
                );
              }
              return ListView.builder(
                reverse: true,
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 16,
                ),
                itemCount: messages.length,
                itemBuilder: (context, index) {
                  final message = messages[index];
                  final own = message.senderUid == _user.uid;
                  return Align(
                    alignment: own
                        ? Alignment.centerRight
                        : Alignment.centerLeft,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 480),
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: own
                              ? Theme.of(context).colorScheme.primary
                              : context.palette.background,
                          border: own
                              ? null
                              : Border.all(color: context.palette.border),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SelectableText(
                              message.text,
                              style: TextStyle(
                                color: own
                                    ? Theme.of(context).colorScheme.onPrimary
                                    : context.palette.text,
                              ),
                            ),
                            if (message.createdAt != null)
                              const SizedBox(height: 5),
                            if (message.createdAt != null)
                              Text(
                                formatShortDateTime(
                                  message.createdAt!.toLocal(),
                                ),
                                style: Theme.of(context).textTheme.labelSmall
                                    ?.copyWith(
                                      color: own
                                          ? Theme.of(context)
                                                .colorScheme
                                                .onPrimary
                                                .withValues(alpha: 0.8)
                                          : context.palette.muted,
                                    ),
                              ),
                            if (own &&
                                status.otherReceipt != null &&
                                status.otherReceipt!.includes(message))
                              Text(
                                'Seen',
                                style: Theme.of(context).textTheme.labelSmall
                                    ?.copyWith(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onPrimary
                                          .withValues(alpha: 0.8),
                                    ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
                if (_readFailure != null)
                  TextButton(
                    onPressed: () => setState(() {
                      _readFailure = null;
                      _error = null;
                    }),
                    child: const Text('Retry'),
                  ),
              ],
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _composer,
                  maxLength: 4000,
                  minLines: 1,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    hintText: 'Write a message',
                    counterText: '',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.all(Radius.circular(16)),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                tooltip: 'Send message',
                onPressed: _sending ? null : _send,
                icon: _sending
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.send_rounded),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
