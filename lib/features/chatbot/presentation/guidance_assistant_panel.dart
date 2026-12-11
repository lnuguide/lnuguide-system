import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/theme/app_colors.dart';
import '../../../demo/student_dashboard_data.dart';

class GuidanceFaq {
  const GuidanceFaq({
    required this.question,
    required this.answer,
    this.keywords = const [],
  });

  final String question;
  final String answer;
  final List<String> keywords;

  bool matches(String query) {
    final terms = query
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .where((term) => term.isNotEmpty);
    final haystack = '${question.toLowerCase()} ${keywords.join(' ')}';
    return terms.every(haystack.contains);
  }
}

/// Demo FAQ content only. These are general sample answers, not official
/// university policy or procedure.
const guidanceFaqs = [
  GuidanceFaq(
    question: 'What does the Guidance Office do?',
    answer: 'The Guidance Office supports students with academic, personal and career concerns. For details about specific services, please ask guidance personnel directly.',
    keywords: ['office', 'services', 'support', 'counselor'],
  ),
  GuidanceFaq(
    question: 'How do the assessments work?',
    answer: 'LNUGuide has four sample assessments: Interest, Personality Self-Reflection, Aptitude and Achievement. You read the instructions, answer the questions, then review your answers before finishing. Results shown in this demo are sample content, not validated interpretations.',
    keywords: ['assessment', 'test', 'results', 'questions'],
  ),
  GuidanceFaq(
    question: 'How can I prepare for an assessment?',
    answer: 'You can read the instructions first, choose a comfortable time, and review your responses before finishing. There are no right or wrong answers in a self-reflection activity.',
    keywords: ['assessment', 'prepare', 'tips'],
  ),
  GuidanceFaq(
    question: 'How do I contact guidance personnel?',
    answer: 'Open Messages from the sidebar to start a conversation with guidance personnel. In this demo, nothing is actually sent.',
    keywords: ['message', 'contact', 'talk', 'reach', 'chat'],
  ),
  GuidanceFaq(
    question: 'What can I discuss with a guidance counselor?',
    answer: 'Students may talk about school experiences, goals, or questions with a guidance professional. For personal support, please use the university’s official guidance channels.',
    keywords: ['counselor', 'counsellor', 'talk', 'discuss', 'personal'],
  ),
  GuidanceFaq(
    question: 'Where can I find announcements?',
    answer: 'Select the bell icon at the top right. The Announcements tab lists updates from the Guidance Office, and the Notifications tab lists your reminders.',
    keywords: ['announcement', 'updates', 'notifications', 'bell'],
  ),
  GuidanceFaq(
    question: 'Can you share a study planning tip?',
    answer: 'One idea is to break a task into smaller steps and choose a time to work on each step. This is general sample content, not individualized advice.',
    keywords: ['study', 'plan', 'tips', 'habits'],
  ),
  GuidanceFaq(
    question: 'What should I do in an emergency?',
    answer: 'Emergency reporting is not active in Demo Mode, and no report is sent. In a real emergency, please contact the university’s official emergency contacts or local emergency services.',
    keywords: ['emergency', 'urgent', 'help', 'crisis', 'safety'],
  ),
];

class AssistantMessage {
  const AssistantMessage({
    required this.text,
    required this.time,
    required this.isFromUser,
  });

  final String text;
  final String time;
  final bool isFromUser;
}

/// Keeps the conversation while the panel is minimized.
class GuidanceAssistantController extends ChangeNotifier {
  final List<AssistantMessage> messages = [];

  void ask(GuidanceFaq faq) {
    final time = _timeNow();
    messages
      ..add(AssistantMessage(text: faq.question, time: time, isFromUser: true))
      ..add(AssistantMessage(text: faq.answer, time: time, isFromUser: false));
    notifyListeners();
  }

  void reset() {
    messages.clear();
    notifyListeners();
  }

  static String _timeNow() {
    final now = TimeOfDay.now();
    final hour = now.hourOfPeriod == 0 ? 12 : now.hourOfPeriod;
    final minute = now.minute.toString().padLeft(2, '0');
    return '$hour:$minute ${now.period == DayPeriod.am ? 'AM' : 'PM'}';
  }
}

class GuidanceAssistantLauncher extends StatelessWidget {
  const GuidanceAssistantLauncher({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Guidance Assistant',
      child: Semantics(
        button: true,
        label: 'Guidance Assistant',
        excludeSemantics: true,
        child: Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [AppColors.primary, AppColors.darkMaroon],
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.22),
                blurRadius: 14,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Material(
            type: MaterialType.transparency,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onPressed,
              child: const Icon(
                Symbols.contact_support_rounded,
                color: Colors.white,
                size: 28,
                fill: 1,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class GuidanceAssistantPanel extends StatefulWidget {
  const GuidanceAssistantPanel({
    super.key,
    required this.controller,
    required this.onMinimize,
    required this.onClose,
    required this.onContactGuidance,
  });

  final GuidanceAssistantController controller;
  final VoidCallback onMinimize;
  final VoidCallback onClose;
  final VoidCallback onContactGuidance;

  @override
  State<GuidanceAssistantPanel> createState() => _GuidanceAssistantPanelState();
}

class _GuidanceAssistantPanelState extends State<GuidanceAssistantPanel> {
  final _searchController = TextEditingController();
  final _scrollController = ScrollController();
  final _lastQuestionKey = GlobalKey();

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _ask(GuidanceFaq faq) {
    widget.controller.ask(faq);
    _searchController.clear();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _lastQuestionKey.currentContext;
      if (target != null && target.mounted) {
        Scrollable.ensureVisible(
          target,
          alignment: 0,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Material(
      color: palette.surface,
      elevation: 12,
      shadowColor: Colors.black.withValues(alpha: 0.3),
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border.all(color: palette.border),
          borderRadius: BorderRadius.circular(20),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            // Short landscape phones scroll the footer with the conversation.
            final short = constraints.maxHeight < 400;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Header(onMinimize: widget.onMinimize, onClose: widget.onClose),
                Expanded(
                  child: ListenableBuilder(
                    listenable: widget.controller,
                    builder: (context, _) => short
                        ? SingleChildScrollView(
                            controller: _scrollController,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _buildConversation(context, scroll: false),
                                _buildFooter(context),
                              ],
                            ),
                          )
                        : _buildConversation(context),
                  ),
                ),
                if (!short) _buildFooter(context),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildConversation(BuildContext context, {bool scroll = true}) {
    final messages = widget.controller.messages;
    final asked = {
      for (final message in messages)
        if (message.isFromUser) message.text,
    };
    final suggestions = [
      for (final faq in guidanceFaqs)
        if (!asked.contains(faq.question)) faq,
    ].take(messages.isEmpty ? 4 : 3).toList();

    final lastQuestion = messages.lastIndexWhere((m) => m.isFromUser);

    final content = Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ValueListenableBuilder(
            valueListenable: StudentDashboardDemoData.profileNotifier,
            builder: (context, profile, _) => _Bubble(
              message: AssistantMessage(
                text:
                    'Hi ${profile.firstName}! I can answer common questions about guidance services. Pick a topic below or search the FAQs.',
                time: '',
                isFromUser: false,
              ),
            ),
          ),
          for (var i = 0; i < messages.length; i++)
            KeyedSubtree(
              key: i == lastQuestion ? _lastQuestionKey : null,
              child: _Bubble(message: messages[i]),
            ),
          if (suggestions.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.only(top: 8, bottom: 8),
              child: Text(
                messages.isEmpty ? 'Popular questions' : 'More questions',
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: context.palette.muted,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            for (final faq in suggestions)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _FaqChip(faq: faq, onTap: () => _ask(faq)),
              ),
          ],
        ],
      ),
    );
    if (!scroll) return content;
    return SingleChildScrollView(controller: _scrollController, child: content);
  }

  Widget _buildFooter(BuildContext context) {
    final palette = context.palette;
    final query = _searchController.text.trim();
    final matches = query.isEmpty
        ? const <GuidanceFaq>[]
        : [
            for (final faq in guidanceFaqs)
              if (faq.matches(query)) faq,
          ];

    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: palette.border)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (query.isNotEmpty)
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 150),
                child: matches.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Text(
                          'No FAQ matches that yet. You can ask guidance personnel directly.',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: palette.muted),
                        ),
                      )
                    : ListView(
                        shrinkWrap: true,
                        children: [
                          for (final faq in matches)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: _FaqChip(faq: faq, onTap: () => _ask(faq)),
                            ),
                        ],
                      ),
              ),
            TextField(
              controller: _searchController,
              onChanged: (_) => setState(() {}),
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Search FAQ topics',
                isDense: true,
                prefixIcon: const Icon(Symbols.search_rounded, size: 20),
                suffixIcon: query.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Clear search',
                        onPressed: () => setState(_searchController.clear),
                        icon: const Icon(Symbols.close_rounded, size: 18),
                      ),
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: TextButton.icon(
                    onPressed: widget.onContactGuidance,
                    style: TextButton.styleFrom(
                      alignment: Alignment.centerLeft,
                      minimumSize: const Size(0, 40),
                    ),
                    icon: const Icon(Symbols.forum_rounded, size: 18),
                    label: const Text('Contact guidance personnel'),
                  ),
                ),
              ],
            ),
            Text(
              'Demo FAQ content. Not official university policy.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.labelSmall
                  ?.copyWith(color: palette.muted),
            ),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.onMinimize, required this.onClose});

  final VoidCallback onMinimize;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 6, 12),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.primary, AppColors.darkMaroon],
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            padding: const EdgeInsets.all(4),
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
            child: Image.asset(
              'assets/images/logo_mark.png',
              filterQuality: FilterQuality.high,
              excludeFromSemantics: true,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Guidance Assistant',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  'Guidance FAQs · Demo content',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: Colors.white.withValues(alpha: 0.82)),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Minimize assistant',
            onPressed: onMinimize,
            color: Colors.white,
            icon: const Icon(Symbols.remove_rounded),
          ),
          IconButton(
            tooltip: 'Close assistant',
            onPressed: onClose,
            color: Colors.white,
            icon: const Icon(Symbols.close_rounded),
          ),
        ],
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.message});

  final AssistantMessage message;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isUser = message.isFromUser;
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Align(
        alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 290),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: isUser
                  ? palette.primary
                  : palette.muted.withValues(alpha: 0.12),
              borderRadius: BorderRadius.only(
                topLeft: const Radius.circular(16),
                topRight: const Radius.circular(16),
                bottomLeft: Radius.circular(isUser ? 16 : 4),
                bottomRight: Radius.circular(isUser ? 4 : 16),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  message.text,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: isUser ? Colors.white : palette.text,
                    height: 1.35,
                  ),
                ),
                if (message.time.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    isUser
                        ? message.time
                        : 'Sample FAQ answer · ${message.time}',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: isUser
                          ? Colors.white.withValues(alpha: 0.8)
                          : palette.muted,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FaqChip extends StatelessWidget {
  const _FaqChip({required this.faq, required this.onTap});

  final GuidanceFaq faq;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Material(
      color: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: palette.primary.withValues(alpha: 0.35)),
      ),
      child: InkWell(
        onTap: onTap,
        customBorder: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  faq.question,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: palette.primary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                Symbols.arrow_forward_rounded,
                size: 18,
                color: palette.primary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
