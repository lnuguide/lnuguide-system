import 'dart:async';

import '../../../core/live/direct_message_repository.dart';
import '../../../core/live/live_session.dart';
import '../../../core/live/notification_feed.dart';

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../shared/widgets/lnu_shell_scope.dart';
import '../../chatbot/presentation/guidance_assistant_panel.dart';
import 'web/student_bottom_nav.dart';
import 'web/student_inbox_panel.dart';
import '../../messaging/presentation/direct_messaging_page.dart';
import '../../messaging/presentation/live_direct_messaging_page.dart';
import 'web/student_web_home.dart';
import 'web/live_student_web_dashboard.dart';
import 'web/student_web_top_bar.dart';
import 'web/student_web_theme.dart';
import '../../../core/theme/app_colors.dart';
import '../../../demo/messaging_demo_data.dart';
import '../../../demo/student_assessment_data.dart';
import '../../../demo/communication_demo_data.dart';
import '../../../shared/widgets/lnu_page_layout.dart';
import 'assessment_preview_page.dart';
import 'enrollment_verification_page.dart';
import 'student_profile_page.dart';
import '../../settings/presentation/settings_page.dart';
import '../../communications/presentation/notifications_page.dart';
import '../../communications/presentation/notification_popup.dart';
import '../../communications/presentation/student_announcements_page.dart';
import 'live_published_forms.dart';
import '../../emergency/presentation/emergency_report_preview_page.dart';

class StudentDashboardPage extends StatefulWidget {
  const StudentDashboardPage({super.key});

  @override
  State<StudentDashboardPage> createState() => _StudentDashboardPageState();
}

class _StudentDashboardPageState extends State<StudentDashboardPage> {
  final _workspaceNavigatorKey = GlobalKey<NavigatorState>();
  final _inbox = StudentInboxState();
  final _assistant = GuidanceAssistantController();
  final _messageUnread = ValueNotifier<int>(
    LiveSession.isLive
        ? 0
        : MessagingDemoData.conversationsFor(MessagingDemoRole.student)
              .fold<int>(0, (sum, c) => sum + c.unreadCount),
  );
  int _selectedIndex = 0;
  StreamSubscription<List<DirectConversationStatus>>? _unreadSubscription;
  int _navigationRequest = 0;
  bool _showingDestinationPage = false;
  bool _assistantOpen = false;
  bool _inboxOpen = false;
  bool _profileEditOpen = false;
  NotificationFeed? _notifications;
  String _pageTitle = _dashboardTitle;

  static const _dashboardTitle = 'Dashboard';

  @override
  void initState() {
    super.initState();
    final user = LiveSession.user;
    if (user != null) {
      _notifications = NotificationFeed(user);
      _unreadSubscription = DirectMessageRepository.instance
          .inbox(uid: user.uid, isGuidance: false)
          .listen(
            (items) {
              _messageUnread.value = items.fold(
                0,
                (total, item) => total + item.unreadCount,
              );
            },
            onError: (Object error) {
              debugPrint('Could not load unread message counts: $error');
              if (mounted) {
                ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Could not update unread message counts. Check your connection.',
                    ),
                  ),
                );
              }
            },
          );
    }
  }

  @override
  void dispose() {
    _unreadSubscription?.cancel();
    _notifications?.dispose();
    _inbox.dispose();
    _messageUnread.dispose();
    _assistant.dispose();
    super.dispose();
  }

  void _navigateTo(
    int index,
    WidgetBuilder builder, {
    String? title,
    String? subtitle,
  }) {
    final navigator = _workspaceNavigatorKey.currentState!;
    final request = ++_navigationRequest;
    navigator.popUntil((route) => route.isFirst);
    setState(() {
      _selectedIndex = index;
      _showingDestinationPage = true;
      _profileEditOpen = false;
      _pageTitle = title ?? _dashboardTitle;
    });
    navigator
        .push(
          PageRouteBuilder<void>(
            pageBuilder: (context, animation, secondaryAnimation) =>
                LnuShellScope(child: builder(context)),
            transitionDuration: Duration.zero,
            reverseTransitionDuration: Duration.zero,
          ),
        )
        .whenComplete(() {
          if (mounted && request == _navigationRequest) {
            setState(() {
              _selectedIndex = 0;
              _showingDestinationPage = false;
              _pageTitle = _dashboardTitle;
            });
          }
        });
  }

  void _openAnnouncements(BuildContext context) {
    _navigateTo(
      1,
      (context) => const StudentAnnouncementsPage(),
      title: 'Announcements',
      subtitle: 'Dashboard / Announcements',
    );
  }

  void _openNotifications(BuildContext context) {
    if (MediaQuery.sizeOf(context).width < 700) {
      if (_notifications != null) {
        showFullScreenNotifications(
          context,
          feed: _notifications!,
          onOpen: _openNotification,
        );
      } else {
        Navigator.of(context, rootNavigator: true).push<void>(
          MaterialPageRoute<void>(
            builder: (_) =>
                const NotificationsPage(role: CommunicationDemoRole.student),
          ),
        );
      }
      return;
    }
    _navigateTo(
      3,
      (context) => _notifications == null
          ? const NotificationsPage(role: CommunicationDemoRole.student)
          : LiveNotificationsListPage(
              feed: _notifications!,
              onOpen: _openNotification,
            ),
      title: 'Notifications',
      subtitle: 'Dashboard / Notifications',
    );
  }

  void _openMessaging(BuildContext context) {
    _navigateTo(
      2,
      (context) => LiveSession.isLive
          ? const LiveDirectMessagingPage()
          : DirectMessagingPage(
              role: MessagingDemoRole.student,
              unreadSink: _messageUnread,
            ),
      title: 'Direct Messaging',
      subtitle: 'Dashboard / Direct Messaging',
    );
  }

  void _openEmergencyPreview(BuildContext context) {
    _navigateTo(
      5,
      (context) => const EmergencyReportPreviewPage(),
      title: 'Emergency Support',
      subtitle: 'Dashboard / Emergency Support',
    );
  }

  void _showProfile(BuildContext context) {
    _navigateTo(
      0,
      (context) => StudentProfilePage(
        onEditVisibilityChanged: (open) {
          if (mounted) setState(() => _profileEditOpen = open);
        },
      ),
      title: 'Profile',
      subtitle: 'Dashboard / Profile',
    );
  }

  void _openVerification(BuildContext context) {
    _navigateTo(
      0,
      (context) => const EnrollmentVerificationPage(),
      title: 'Enrollment verification',
      subtitle: 'Dashboard / Enrollment verification',
    );
  }

  void _openSettings(BuildContext context) {
    _navigateTo(
      0,
      (context) => const SettingsPage(),
      title: 'Settings',
      subtitle: 'Dashboard / Settings',
    );
  }

  /// The inbox draws its own header on phones, so the shared sub-page bar is
  /// skipped there instead of repeating the title and a back arrow.
  bool get _hidesSubPageBar {
    if (!_showingDestinationPage) return false;
    if (MediaQuery.sizeOf(context).width >= 700) return false;
    return _pageTitle == _messagingTitle;
  }

  static const _messagingTitle = 'Direct Messaging';

  StudentNavTab? get _activeTab {
    if (_inboxOpen) return StudentNavTab.notifications;
    if (!_showingDestinationPage) return StudentNavTab.dashboard;
    return switch (_pageTitle) {
      'Direct Messaging' => StudentNavTab.messages,
      'Notifications' || 'Announcements' => StudentNavTab.notifications,
      'Profile' => StudentNavTab.profile,
      _ => null,
    };
  }

  void _openInbox(BuildContext context) {
    if (MediaQuery.sizeOf(context).width < 700) {
      if (LiveSession.isLive) {
        _openNotifications(context);
      } else {
        final navigator = Navigator.of(context, rootNavigator: true);
        navigator.push<void>(
          MaterialPageRoute<void>(
            builder: (_) => Scaffold(
              appBar: AppBar(title: const Text('Notifications')),
              body: StudentInboxPanel(
                inbox: _inbox,
                fullPage: true,
                onOpenAnnouncements: () {
                  navigator.pop();
                  _openAnnouncements(context);
                },
                onOpenNotifications: () {
                  navigator.pop();
                  _openNotifications(context);
                },
              ),
            ),
          ),
        );
      }
      return;
    }
    if (LiveSession.isLive) {
      setState(() => _inboxOpen = true);
      showNotificationPopup(
        context,
        feed: _notifications!,
        onOpen: _openNotification,
        onViewAll: () => _openNotifications(context),
      ).whenComplete(() {
        if (mounted) setState(() => _inboxOpen = false);
      });
      return;
    }

    setState(() => _inboxOpen = true);
    showStudentInboxPanel(
      context,
      inbox: _inbox,
      onOpenAnnouncements: () => _openAnnouncements(context),
      onOpenNotifications: () => _openNotifications(context),
    ).whenComplete(() {
      if (mounted) setState(() => _inboxOpen = false);
    });
  }

  void _openNotification(LiveNotification item) {
    switch (item.destination) {
      case NotificationDestination.messages:
        _navigateTo(
          2,
          (_) => LiveDirectMessagingPage(
            initialConversationId: item.conversationId,
          ),
          title: 'Direct Messaging',
        );
      case NotificationDestination.announcement:
        _openAnnouncements(context);
      case NotificationDestination.form:
        _navigateTo(
          0,
          (_) => LiveFormPage(form: item.form!),
          title: item.form!.title,
        );
      case NotificationDestination.verification:
        _openVerification(context);
      case NotificationDestination.emergency:
        _openEmergencyPreview(context);
      case NotificationDestination.submission:
        break;
    }
  }

  void _onNavTab(BuildContext context, StudentNavTab tab) {
    switch (tab) {
      case StudentNavTab.dashboard:
        ++_navigationRequest;
        _workspaceNavigatorKey.currentState!.popUntil((r) => r.isFirst);
        setState(() {
          _selectedIndex = 0;
          _showingDestinationPage = false;
          _pageTitle = _dashboardTitle;
        });
      case StudentNavTab.messages:
        _openMessaging(context);
      case StudentNavTab.notifications:
        _openInbox(context);
      case StudentNavTab.profile:
        _showProfile(context);
    }
  }

  Widget _buildShell(BuildContext context, {required bool phone}) {
    final palette = context.palette;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final onDashboard = !_showingDestinationPage;
    final media = MediaQuery.of(context);
    final keyboardOpen = media.viewInsets.bottom > 0;
    final showLauncher =
        !_assistantOpen && _selectedIndex != 2 && !(phone && keyboardOpen);
    final panelHeight =
        (media.size.height - media.viewInsets.bottom - (phone ? 84 : 140))
            .clamp(phone ? 160.0 : 320.0, 580.0);

    return Theme(
      data: studentWebTheme(context, compact: phone),
      child: Builder(
        builder: (context) => _desktopScaffold(
          context,
          palette: palette,
          reduceMotion: reduceMotion,
          onDashboard: onDashboard,
          showLauncher: showLauncher,
          panelHeight: panelHeight,
          phone: phone,
        ),
      ),
    );
  }

  Widget _desktopScaffold(
    BuildContext context, {
    required LnuPalette palette,
    required bool reduceMotion,
    required bool onDashboard,
    required bool showLauncher,
    required double panelHeight,
    required bool phone,
  }) {
    final bottomNav = MediaQuery.sizeOf(context).width < 700;
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    final showNav = bottomNav && !keyboardOpen;
    final navHeight = showNav
        ? StudentBottomNav.height + MediaQuery.paddingOf(context).bottom
        : 0.0;
    final inset = phone ? 12.0 : 24.0;
    final panelWidth = phone
        ? (MediaQuery.sizeOf(context).width - inset * 2).clamp(0.0, 380.0)
        : 380.0;
    return Scaffold(
      backgroundColor: palette.background,
      body: Stack(
        children: [
          Column(
            children: [
              Material(
                color: phone ? palette.surface : Colors.transparent,
                child: SafeArea(
                  bottom: false,
                  left: phone,
                  right: phone,
                  top: phone,
                  child: StudentWebTopBar(
                    unreadCount: _notifications?.unread ?? _inbox.unread,
                    messageUnread: _messageUnread,
                    onMessages: () => _openMessaging(context),
                    onEmergency: () => _openEmergencyPreview(context),
                    onBell: () => _openInbox(context),
                    onProfile: () => _showProfile(context),
                    onVerification: () => _openVerification(context),
                    onSettings: () => _openSettings(context),
                    onExit: () => LiveSession.isLive
                        ? LiveSession.signOut(context)
                        : Navigator.of(context).maybePop(),
                  ),
                ),
              ),
              if (!onDashboard &&
                  !(phone && _profileEditOpen) &&
                  !_hidesSubPageBar)
                _SubPageBar(
                  title: _pageTitle,
                  onBack: () => _workspaceNavigatorKey.currentState?.maybePop(),
                ),
              Expanded(
                child: NavigatorPopHandler<void>(
                  onPopWithResult: (_) =>
                      _workspaceNavigatorKey.currentState?.pop(),
                  child: MediaQuery(
                    // The phone header already handles the status bar; keep the
                    // floating assistant button clear of the page content.
                    data: MediaQuery.of(context).copyWith(
                      // The outer Scaffold already resizes for the keyboard.
                      // Nested page Scaffolds must not apply the inset again.
                      viewInsets: MediaQuery.viewInsetsOf(context)
                          .copyWith(bottom: 0),
                      padding: phone
                          ? MediaQuery.paddingOf(context).copyWith(
                              top: 0,
                              bottom:
                                  (bottomNav
                                      ? 0
                                      : MediaQuery.paddingOf(context).bottom) +
                                  (showLauncher ? 72 : 0),
                            )
                          : MediaQuery.paddingOf(context),
                    ),
                    child: Navigator(
                      key: _workspaceNavigatorKey,
                      onGenerateRoute: (settings) => MaterialPageRoute<void>(
                        builder: _buildDashboardContent,
                      ),
                    ),
                  ),
                ),
              ),
              if (showNav)
                StudentBottomNav(
                  active: _activeTab,
                  messageUnread: _messageUnread,
                  notificationUnread: _notifications?.unread ?? _inbox.unread,
                  onSelected: (tab) => _onNavTab(context, tab),
                ),
            ],
          ),
          Positioned(
            right: inset,
            bottom: inset + navHeight,
            child: AnimatedSwitcher(
              duration: reduceMotion
                  ? Duration.zero
                  : const Duration(milliseconds: 180),
              transitionBuilder: (child, animation) => FadeTransition(
                opacity: animation,
                child: ScaleTransition(
                  alignment: Alignment.bottomRight,
                  scale: Tween<double>(begin: 0.9, end: 1).animate(animation),
                  child: child,
                ),
              ),
              child: _assistantOpen
                  ? SizedBox(
                      key: const ValueKey('assistant-panel'),
                      width: panelWidth,
                      height: panelHeight,
                      child: GuidanceAssistantPanel(
                        controller: _assistant,
                        onMinimize: () =>
                            setState(() => _assistantOpen = false),
                        onClose: () => setState(() {
                          _assistantOpen = false;
                          _assistant.reset();
                        }),
                        onContactGuidance: () {
                          setState(() => _assistantOpen = false);
                          _openMessaging(context);
                        },
                      ),
                    )
                  : showLauncher
                  ? GuidanceAssistantLauncher(
                      key: const ValueKey('assistant-launcher'),
                      onPressed: () => setState(() => _assistantOpen = true),
                    )
                  : const SizedBox.shrink(key: ValueKey('assistant-off')),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return _buildShell(context, phone: width < 1000);
  }

  Widget _buildDashboardContent(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final isDesktop = width >= 1000;

    if (isDesktop) {
      return const StudentWebHome();
    }

    if (LiveSession.isLive) {
      return ValueListenableBuilder(
        valueListenable: LiveSession.roster,
        builder: (context, roster, _) => roster.isEmpty
            ? const Center(child: Text('Could not load your student profile.'))
            : LiveStudentWebDashboard(
                key: ValueKey(
                  '${roster.first.uid}-${roster.first.yearLevel}-${roster.first.college}',
                ),
                student: roster.first,
                mobile: true,
              ),
      );
    }

    return LnuPageLayout(
      maxWidth: 1040,
      child: StudentWebHome(
        mobile: true,
        onOpenAssessment: (id) {
          final assessment = StudentAssessmentDemoData.byId(id);
          _navigateTo(
            0,
            (context) => AssessmentPreviewPage(assessment: assessment),
            title: assessment.title,
          );
        },
        onOpenEvaluation: (id) {
          final assessment = StudentAssessmentDemoData.evaluationById(id);
          _navigateTo(
            0,
            (context) => AssessmentPreviewPage(assessment: assessment),
            title: assessment.title,
          );
        },
      ),
    );
  }
}

class _SubPageBar extends StatelessWidget {
  const _SubPageBar({required this.title, required this.onBack});

  final String title;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Material(
      color: palette.background,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 4, 16, 0),
        child: Row(
          children: [
            IconButton(
              tooltip: 'Back to dashboard',
              onPressed: onBack,
              icon: const Icon(Symbols.arrow_back_rounded),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: palette.text,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
