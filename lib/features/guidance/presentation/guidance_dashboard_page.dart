import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import '../../../core/live/direct_message_repository.dart';
import '../../../core/live/form_publication_repository.dart';
import '../../../core/live/form_submission_counts.dart';
import '../../../core/live/guidance_profile_repository.dart';
import '../../../core/live/live_session.dart';
import '../../../core/live/notification_feed.dart';

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../demo/guidance_dashboard_data.dart';
import '../../../demo/enrollment_verification_data.dart';
import '../../../demo/communication_demo_data.dart';
import '../../../demo/messaging_demo_data.dart';
import '../../../shared/widgets/lnu_shell_scope.dart';
import '../../messaging/presentation/direct_messaging_page.dart';
import '../../messaging/presentation/live_direct_messaging_page.dart';
import '../../messaging/presentation/messaging_page.dart';
import '../../communications/presentation/guidance_announcements_page.dart';
import '../../communications/presentation/notifications_page.dart';
import '../../communications/presentation/notification_popup.dart';
import '../../settings/presentation/settings_page.dart';
import '../../student/presentation/web/student_web_theme.dart';
import 'assessment_management_preview_page.dart';
import 'evaluation_drafts_page.dart';
import 'emergency_reports_preview_page.dart';
import 'guidance_profile_preview_page.dart';
import 'live_guidance_profile_page.dart';
import 'student_directory_page.dart';
import 'enrollment_review_page.dart';
import 'live_form_results_page.dart';
import 'web/guidance_inbox_panel.dart';
import 'web/guidance_web_header.dart';
import 'web/guidance_web_home.dart';

class GuidanceDashboardPage extends StatefulWidget {
  const GuidanceDashboardPage({super.key});

  @override
  State<GuidanceDashboardPage> createState() => _GuidanceDashboardPageState();
}

class _GuidanceDashboardPageState extends State<GuidanceDashboardPage> {
  final _workspaceNavigatorKey = GlobalKey<NavigatorState>();
  final _inbox = GuidanceInboxState();
  final _messageUnread = ValueNotifier<int>(
    LiveSession.isLive
        ? 0
        : MessagingDemoData.conversationsFor(
            MessagingDemoRole.guidancePersonnel,
          ).fold<int>(0, (sum, c) => sum + c.unreadCount),
  );
  int _selectedIndex = 0;
  StreamSubscription<List<DirectConversationStatus>>? _unreadSubscription;
  StreamSubscription<GuidanceProfile?>? _profileSubscription;
  final _assessmentCount = ValueNotifier<int?>(null);
  final _evaluationCount = ValueNotifier<int?>(null);
  final _countError = ValueNotifier<String?>(null);
  final _countSubscriptions = <StreamSubscription<int>>[];
  int _navigationRequest = 0;
  NotificationFeed? _notifications;

  @override
  void initState() {
    super.initState();
    final user = LiveSession.user;
    if (user != null) {
      _notifications = NotificationFeed(user);
      _profileSubscription = GuidanceProfileRepository.instance
          .watch(user.uid)
          .listen(
            (profile) {
              if (profile == null) return;
              Uint8List? photo;
              if (profile.photoBase64.isNotEmpty) {
                try {
                  photo = base64Decode(profile.photoBase64);
                } on FormatException catch (error) {
                  debugPrint('Invalid guidance profile picture: $error');
                }
              }
              GuidanceDashboardDemoData.profileNotifier.value =
                  DemoGuidanceProfile(
                    fullName: profile.fullName,
                    role: 'Guidance Personnel',
                    email: user.email,
                    contactNumber: profile.contactNumber,
                    photoBytes: photo,
                  );
            },
            onError: (Object error) {
              debugPrint('Could not load guidance profile: $error');
              if (mounted) {
                ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                  const SnackBar(
                    content: Text('Could not load your Guidance profile.'),
                  ),
                );
              }
            },
          );
      for (final (prefix, target) in [
        ('a_', _assessmentCount),
        ('e_', _evaluationCount),
      ]) {
        final repository = FormPublicationRepository.instance;
        _countSubscriptions.add(
          watchFormSubmissionTotals(
            repository.watch().map(
              (forms) =>
                  forms.keys.where((id) => id.startsWith(prefix)).toList(),
            ),
            repository.watchSubmissionCount,
          ).listen(
            (count) {
              target.value = count;
              if (_assessmentCount.value != null &&
                  _evaluationCount.value != null) {
                _countError.value = null;
              }
            },
            onError: (Object error) {
              debugPrint('Could not load form submission counts: $error');
              target.value = null;
              _countError.value = 'Some submission counts could not load.';
            },
          ),
        );
      }
      _unreadSubscription = DirectMessageRepository.instance
          .inbox(uid: user.uid, isGuidance: true)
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
    _profileSubscription?.cancel();
    for (final subscription in _countSubscriptions) {
      subscription.cancel();
    }
    _assessmentCount.dispose();
    _evaluationCount.dispose();
    _countError.dispose();
    _inbox.dispose();
    _messageUnread.dispose();
    super.dispose();
  }

  void _navigateTo(int index, WidgetBuilder builder) {
    final navigator = _workspaceNavigatorKey.currentState!;
    final request = ++_navigationRequest;
    // The web header already carries the title and navigation, so pages hide
    // their own app bar there.
    final inWebShell = MediaQuery.sizeOf(context).width >= 1000;
    navigator.popUntil((route) => route.isFirst);
    setState(() {
      _selectedIndex = index;
    });
    navigator
        .push(
          PageRouteBuilder<void>(
            pageBuilder: (context, animation, secondaryAnimation) => inWebShell
                ? LnuShellScope(child: builder(context))
                : builder(context),
            transitionDuration: Duration.zero,
            reverseTransitionDuration: Duration.zero,
          ),
        )
        .whenComplete(() {
          if (mounted && request == _navigationRequest) {
            setState(() {
              _selectedIndex = 0;
            });
          }
        });
  }

  void _showDashboard() {
    ++_navigationRequest;
    _workspaceNavigatorKey.currentState!.popUntil((route) => route.isFirst);
    setState(() {
      _selectedIndex = 0;
    });
  }

  void _openDestination(BuildContext context, int index) {
    switch (index) {
      case 0:
        _showDashboard();
      case 1:
        _navigateTo(index, (context) => const StudentDirectoryPage());
      case 2:
        final webShell = MediaQuery.sizeOf(context).width >= 1000;
        _navigateTo(
          index,
          (context) => LiveSession.isLive
              ? const LiveDirectMessagingPage()
              : webShell
              ? DirectMessagingPage(
                  role: MessagingDemoRole.guidancePersonnel,
                  unreadSink: _messageUnread,
                )
              : const MessagingPage(role: MessagingDemoRole.guidancePersonnel),
        );
      case 3:
        _navigateTo(index, (context) => const GuidanceAnnouncementsPage());
      case 4:
        _navigateTo(
          index,
          (context) => _notifications == null
              ? const NotificationsPage(
                  role: CommunicationDemoRole.guidancePersonnel,
                )
              : LiveNotificationsListPage(
                  feed: _notifications!,
                  onOpen: _openNotification,
                ),
        );
      case 5:
        _navigateTo(
          index,
          (context) => LiveSession.isLive
              ? const EvaluationDraftsPage(initialEvaluation: false)
              : const AssessmentManagementPreviewPage(),
        );
      case 6:
        _navigateTo(index, (context) => const EmergencyReportsPreviewPage());
      case 7:
        _navigateTo(
          index,
          (context) => LiveSession.isLive
              ? const LiveGuidanceProfilePage()
              : const GuidanceProfilePreviewPage(),
        );
      case 8:
        _navigateTo(
          index,
          (context) => const SettingsPage(role: SettingsRole.guidance),
        );
    }
  }

  void _openNotification(LiveNotification item) {
    switch (item.destination) {
      case NotificationDestination.messages:
        _navigateTo(
          2,
          (_) => LiveDirectMessagingPage(
            initialConversationId: item.conversationId,
          ),
        );
      case NotificationDestination.verification:
        _navigateTo(
          1,
          (_) => EnrollmentReviewPage(initialStudentId: item.studentId),
        );
      case NotificationDestination.submission:
        _navigateTo(
          5,
          (_) => LiveFormResultsPage(formId: item.formId!, kind: item.kind!),
        );
      case NotificationDestination.emergency:
        _openDestination(context, 6);
      case NotificationDestination.announcement:
        _openDestination(context, 3);
      case NotificationDestination.form:
        _openDestination(context, 5);
    }
  }

  void _openNotificationPopup(BuildContext context) {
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
            builder: (_) => const NotificationsPage(
              role: CommunicationDemoRole.guidancePersonnel,
            ),
          ),
        );
      }
      return;
    }
    if (_notifications != null) {
      showNotificationPopup(
        context,
        feed: _notifications!,
        onOpen: _openNotification,
        onViewAll: () => _openDestination(context, 4),
      );
    } else {
      if (MediaQuery.sizeOf(context).width < 1000) {
        _openDestination(context, 4);
      } else {
        showGuidanceInboxPanel(
          context,
          inbox: _inbox,
          onOpenAll: () => _openDestination(context, 4),
        );
      }
    }
  }

  void _showMetricPreview(BuildContext context, DemoGuidanceMetric metric) {
    if (metric.milestone == 'UI-M5') {
      _openDestination(context, 1);
      return;
    }
    if (metric.milestone == 'UI-M6') {
      _openDestination(context, 5);
      return;
    }
    if (metric.milestone == 'UI-M7') {
      _openDestination(context, 2);
      return;
    }
    if (metric.milestone == 'UI-M8') {
      _openDestination(context, 3);
      return;
    }
    if (metric.milestone == 'UI-M10') {
      _openDestination(context, 6);
      return;
    }

    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(metric.title),
        content: Text(
          'This is a fictional demo statistic. No records are loaded or changed.',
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

  @override
  Widget build(BuildContext context) {
    final workspace = NavigatorPopHandler<void>(
      onPopWithResult: (_) => _workspaceNavigatorKey.currentState?.pop(),
      child: Navigator(
        key: _workspaceNavigatorKey,
        onGenerateRoute: (settings) =>
            MaterialPageRoute<void>(builder: _buildDashboardContent),
      ),
    );

    return _buildWebShell(workspace);
  }

  Widget _buildDashboardContent(BuildContext context) {
    if (LiveSession.isLive) {
      return ListenableBuilder(
        listenable: Listenable.merge([
          LiveSession.roster,
          LiveSession.emergencyReports,
          LiveSession.announcementsReady,
          LiveSession.reportsReady,
          LiveSession.feedError,
          AnnouncementStore.notifier,
          GuidanceDashboardDemoData.profileNotifier,
          _assessmentCount,
          _evaluationCount,
          _countError,
          _messageUnread,
        ]),
        builder: (context, _) {
          final source = GuidanceDashboardDemoData.metrics;
          DemoGuidanceMetric metric(
            int index,
            String value,
            String description,
          ) {
            final item = source[index];
            return DemoGuidanceMetric(
              title: item.title,
              value: value,
              description: description,
              icon: item.icon,
              color: item.color,
              milestone: item.milestone,
            );
          }

          return GuidanceWebHome(
            profile: GuidanceDashboardDemoData.profile,
            metrics: [
              metric(
                0,
                '${LiveSession.roster.value.where((record) => record.status == EnrollmentStatus.verified).length}',
                'Verified students',
              ),
              DemoGuidanceMetric(
                title: 'Unverified students',
                value:
                    '${LiveSession.roster.value.where((record) => record.status != EnrollmentStatus.verified).length}',
                description: 'Students not verified',
                icon: Icons.person_search_outlined,
                color: const Color(0xFF800000),
                milestone: 'UI-M5',
              ),
              metric(
                1,
                _assessmentCount.value?.toString() ?? '—',
                'Submitted responses',
              ),
              DemoGuidanceMetric(
                title: 'Teacher evaluation submissions',
                value: _evaluationCount.value?.toString() ?? '—',
                description: 'Submitted responses',
                icon: Icons.assignment_turned_in_outlined,
                color: const Color(0xFF365E8D),
                milestone: 'UI-M6',
              ),
              metric(2, '${_messageUnread.value}', 'Messages awaiting reading'),
              metric(
                3,
                LiveSession.announcementsReady.value
                    ? '${AnnouncementStore.all.where((item) => item.isPublished).length}'
                    : '—',
                LiveSession.announcementsReady.value
                    ? 'Published items'
                    : 'Loading or unavailable',
              ),
              metric(
                4,
                LiveSession.reportsReady.value
                    ? '${LiveSession.emergencyReports.value.length}'
                    : '—',
                LiveSession.reportsReady.value
                    ? 'Reports received'
                    : 'Loading or unavailable',
              ),
            ],
            notice:
                LiveSession.feedError.value ??
                _countError.value ??
                'Submission totals include all retained form versions.',
            onMetric: (item) => _showMetricPreview(context, item),
          );
        },
      );
    }
    return ValueListenableBuilder<DemoGuidanceProfile>(
      valueListenable: GuidanceDashboardDemoData.profileNotifier,
      builder: (context, profile, _) => GuidanceWebHome(
        profile: profile,
        onMetric: (metric) => _showMetricPreview(context, metric),
      ),
    );
  }

  /// Desktop layout: header and navigation above the workspace.
  Widget _buildWebShell(Widget workspace) {
    return Theme(
      data: studentWebTheme(context),
      child: Builder(
        builder: (context) => Scaffold(
          backgroundColor: context.palette.background,
          body: Column(
            children: [
              GuidanceWebHeader(
                selectedDestination: _selectedIndex,
                messageUnread: _messageUnread,
                notificationUnread: _notifications?.unread ?? _inbox.unread,
                onNavigate: (index) => _openDestination(context, index),
                onMessages: () => _openDestination(context, 2),
                onBell: () => _openNotificationPopup(context),
                onProfile: () => _openDestination(context, 7),
                onSettings: () => _openDestination(context, 8),
                onExit: () => LiveSession.isLive
                    ? LiveSession.signOut(context)
                    : Navigator.of(context).maybePop(),
              ),
              Expanded(child: workspace),
            ],
          ),
        ),
      ),
    );
  }
}
