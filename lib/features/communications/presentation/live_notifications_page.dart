import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/live/community_repository.dart';
import '../../../core/live/direct_message_repository.dart';
import '../../../core/live/live_session.dart';
import '../../../core/live/notification_preferences.dart';
import '../../../core/live/philippine_time.dart';
import '../../../core/live/published_form_repository.dart';
import '../../../demo/communication_demo_data.dart';
import '../../../demo/student_dashboard_data.dart';
import '../../../shared/widgets/lnu_card.dart';
import '../../../shared/widgets/lnu_page_layout.dart';
import '../../../shared/widgets/lnu_shell_scope.dart';
import '../../student/presentation/live_published_forms.dart';

class LiveNotificationsPage extends StatefulWidget {
  const LiveNotificationsPage({super.key});
  @override
  State<LiveNotificationsPage> createState() => _LiveNotificationsPageState();
}

class _LiveNotificationsPageState extends State<LiveNotificationsPage> {
  late final _user = LiveSession.user!;
  late final _preferences = NotificationPreferencesRepository.instance.watch(
    _user.uid,
  );
  late final _messages = DirectMessageRepository.instance.inbox(
    uid: _user.uid,
    isGuidance: _user.isGuidance,
  );
  late final Future<List<GuidanceContact>>? _guidanceContacts = _user.isGuidance
      ? null
      : DirectMessageRepository.instance.contacts();
  Stream<List<PublishedForm>>? _assessment;
  Stream<List<PublishedForm>>? _evaluation;
  (int, String)? _assignment;

  @override
  void initState() {
    super.initState();
    LiveSession.roster.addListener(_updateAssignment);
    _updateAssignment();
  }

  void _updateAssignment() {
    final roster = LiveSession.roster.value;
    final assignment = !_user.isGuidance && roster.length == 1
        ? (roster.single.yearLevel, roster.single.college)
        : null;
    if (_assignment == assignment) return;
    _assignment = assignment;
    setState(() {
      _assessment = assignment == null
          ? null
          : PublishedFormRepository.instance.watchPublished(
              kind: PublishedFormKind.assessment,
              yearLevel: assignment.$1,
              department: assignment.$2,
            );
      _evaluation = assignment == null
          ? null
          : PublishedFormRepository.instance.watchPublished(
              kind: PublishedFormKind.evaluation,
              yearLevel: assignment.$1,
              department: assignment.$2,
            );
    });
  }

  @override
  void dispose() {
    LiveSession.roster.removeListener(_updateAssignment);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: LnuShellScope.hidesAppBar(context)
        ? null
        : AppBar(title: const Text('Notifications')),
    body: LnuPageLayout(
      maxWidth: 900,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Notifications',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 8),
          const Text(
            'Current updates from your account. Push delivery is not connected.',
          ),
          const SizedBox(height: 16),
          _emergency(),
          const SizedBox(height: 12),
          StreamBuilder<NotificationPreferences>(
            stream: _preferences,
            builder: (context, snapshot) {
              final preferences = snapshot.hasError ? null : snapshot.data;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (snapshot.hasError)
                    const Text(
                      'Could not load notification preferences. Reopen this page to retry.',
                    )
                  else if (!snapshot.hasData)
                    const Center(child: CircularProgressIndicator()),
                  ...[
                    StreamBuilder<List<DirectConversationStatus>>(
                      key: const ValueKey('message-stream'),
                      stream: _messages,
                      builder: (context, data) {
                        if (preferences?.allows(NotificationCategory.message) !=
                            true) {
                          return const SizedBox.shrink();
                        }
                        if (data.hasError) {
                          return const _StatusCard(
                            'Could not load message updates.',
                          );
                        }
                        if (!data.hasData) {
                          return const LinearProgressIndicator();
                        }
                        return _MessageUpdates(
                          statuses: data.requireData,
                          isGuidance: _user.isGuidance,
                          contacts: _guidanceContacts,
                        );
                      },
                    ),
                  ],
                  if (!_user.isGuidance &&
                      preferences?.allows(NotificationCategory.announcement) ==
                          true) ...[
                    const SizedBox(height: 12),
                    ListenableBuilder(
                      listenable: Listenable.merge([
                        AnnouncementStore.notifier,
                        LiveSession.announcementsReady,
                        LiveSession.feedError,
                      ]),
                      builder: (context, _) {
                        if (!LiveSession.announcementsReady.value) {
                          return const _StatusCard(
                            'Announcement updates are unavailable or loading.',
                          );
                        }
                        final items = AnnouncementStore.publishedFor(
                          StudentDashboardDemoData.profile.yearLevel,
                        );
                        return _StatusCard(
                          items.isEmpty
                              ? 'No current announcements.'
                              : 'Announcements: ${items.map((item) => item.title).join(', ')}',
                        );
                      },
                    ),
                  ],
                  if (!_user.isGuidance &&
                      _assessment != null &&
                      _evaluation != null) ...[
                    const SizedBox(height: 12),
                    _forms(
                      _assessment!,
                      'Assessments',
                      preferences?.allows(NotificationCategory.assessment) ==
                          true,
                    ),
                    const SizedBox(height: 12),
                    _forms(
                      _evaluation!,
                      'Teacher evaluations',
                      preferences?.allows(NotificationCategory.assessment) ==
                          true,
                    ),
                  ],
                  if (!_user.isGuidance &&
                      (_assessment == null || _evaluation == null))
                    const _StatusCard('Student profile is unavailable.'),
                ],
              );
            },
          ),
        ],
      ),
    ),
  );

  Widget _emergency() => ListenableBuilder(
    listenable: Listenable.merge([
      LiveSession.emergencyReports,
      LiveSession.reportsReady,
      LiveSession.feedError,
    ]),
    builder: (context, _) {
      if (!LiveSession.reportsReady.value) {
        return const _StatusCard(
          'Emergency Support updates are unavailable or loading. Contact the Guidance Office directly if urgent.',
        );
      }
      final reports = LiveSession.emergencyReports.value;
      if (reports.isEmpty) {
        return const _StatusCard('No Emergency Support updates.');
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final report in reports)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _StatusCard(
                _user.isGuidance
                    ? 'Emergency Support · ${report.studentName} · ${EmergencyReport.statusLabel(report.status)}'
                    : 'Emergency Support · ${EmergencyReport.statusLabel(report.status)}',
              ),
            ),
        ],
      );
    },
  );

  Widget _forms(
    Stream<List<PublishedForm>> stream,
    String label,
    bool visible,
  ) => StreamBuilder<List<PublishedForm>>(
    key: ValueKey('form-stream-$label'),
    stream: stream,
    builder: (context, snapshot) {
      if (!visible) return const SizedBox.shrink();
      if (snapshot.hasError) {
        return _StatusCard('Could not load $label updates.');
      }
      if (!snapshot.hasData) return const LinearProgressIndicator();
      final forms = snapshot.requireData;
      if (forms.isEmpty) return _StatusCard('No assigned $label.');
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(label, style: Theme.of(context).textTheme.titleMedium),
          for (final form in forms)
            _FormNotification(
              key: ValueKey('${form.id}-${form.version}'),
              form: form,
              uid: _user.uid,
            ),
        ],
      );
    },
  );
}

class _MessageUpdates extends StatelessWidget {
  const _MessageUpdates({
    required this.statuses,
    required this.isGuidance,
    required this.contacts,
  });
  final List<DirectConversationStatus> statuses;
  final bool isGuidance;
  final Future<List<GuidanceContact>>? contacts;

  @override
  Widget build(BuildContext context) => FutureBuilder<List<GuidanceContact>>(
    future: contacts,
    builder: (context, contactSnapshot) => ListenableBuilder(
      listenable: LiveSession.roster,
      builder: (context, _) {
        final names = {
          for (final contact in contactSnapshot.data ?? <GuidanceContact>[])
            contact.uid: contact.displayName,
        };
        final rows =
            <({DirectConversationStatus status, DirectMessage message})>[];
        for (final status in statuses) {
          if (status.hidden || status.inbox.archived) continue;
          for (final message in status.messages) {
            if (message.senderUid == status.uid) continue;
            final hiddenAt = status.inbox.hiddenAt;
            if (hiddenAt != null &&
                (message.createdAt == null ||
                    !message.createdAt!.isAfter(hiddenAt))) {
              continue;
            }
            rows.add((status: status, message: message));
          }
        }
        rows.sort((a, b) {
          final at = a.message.createdAt;
          final bt = b.message.createdAt;
          final order = at == null
              ? (bt == null ? 0 : 1)
              : (bt == null ? -1 : bt.compareTo(at));
          return order != 0 ? order : a.message.id.compareTo(b.message.id);
        });
        if (rows.isEmpty) return const _StatusCard('No received messages.');
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Messages', style: Theme.of(context).textTheme.titleMedium),
            if (!isGuidance && contactSnapshot.hasError)
              const Text(
                'Guidance names could not be loaded; email addresses are shown.',
              ),
            for (final row in rows) ...[
              Builder(
                builder: (context) {
                  final conversation = row.status.conversation;
                  final rosterName = LiveSession.roster.value
                      .where(
                        (student) => student.uid == conversation.studentUid,
                      )
                      .firstOrNull
                      ?.fullName;
                  final name = isGuidance
                      ? (rosterName == null || rosterName.trim().isEmpty
                            ? conversation.studentName
                            : rosterName)
                      : names[conversation.guidanceUid] ??
                            conversation.guidanceEmail;
                  final read =
                      row.status.ownReceipt?.includes(row.message) ?? false;
                  final date = row.message.createdAt;
                  return LnuCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 4),
                        SelectableText(row.message.text),
                        const SizedBox(height: 6),
                        Text(
                          '${read ? 'Read' : 'Unread'} · ${date == null ? 'Date unavailable' : formatShortDateTime(date.toLocal())}',
                        ),
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(height: 8),
            ],
          ],
        );
      },
    ),
  );
}

class _FormNotification extends StatefulWidget {
  const _FormNotification({super.key, required this.form, required this.uid});
  final PublishedForm form;
  final String uid;
  @override
  State<_FormNotification> createState() => _FormNotificationState();
}

class _FormNotificationState extends State<_FormNotification> {
  Timer? _clock;
  @override
  void initState() {
    super.initState();
    _scheduleClock();
  }

  void _scheduleClock() {
    _clock?.cancel();
    final now = DateTime.now();
    final next = now.isBefore(widget.form.startAt)
        ? widget.form.startAt
        : widget.form.deadlineAt;
    if (now.isBefore(next)) {
      _clock = Timer(next.difference(now), () {
        if (mounted) setState(_scheduleClock);
      });
    }
  }

  @override
  void didUpdateWidget(covariant _FormNotification oldWidget) {
    super.didUpdateWidget(oldWidget);
    _scheduleClock();
  }

  @override
  void dispose() {
    _clock?.cancel();
    super.dispose();
  }

  late final _response = PublishedFormRepository.instance.watchOwnResponse(
    formId: widget.form.id,
    version: widget.form.version,
    uid: widget.uid,
  );
  @override
  Widget build(BuildContext context) => StreamBuilder<SavedFormResponse?>(
    stream: _response,
    builder: (context, snapshot) {
      final form = widget.form;
      final submitted = snapshot.data?.submitted == true;
      final now = DateTime.now();
      final open =
          !now.isBefore(form.startAt) &&
          !formDeadlinePassed(form.deadlineAt, now);
      final ready =
          !snapshot.hasError &&
          snapshot.connectionState != ConnectionState.waiting;
      final status = snapshot.hasError
          ? 'Submission status unavailable'
          : !ready
          ? 'Loading status…'
          : submitted
          ? 'Submitted'
          : formDeadlinePassed(form.deadlineAt, now)
          ? 'Closed'
          : snapshot.data == null
          ? 'Not started'
          : 'In progress';
      final action = submitted
          ? 'View submission'
          : snapshot.data == null
          ? 'Start'
          : 'Continue';
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: LnuCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                form.title,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text(
                '$status · Deadline ${formatManilaDateTime(form.deadlineAt)}',
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: !ready || (!submitted && !open)
                    ? null
                    : () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => LiveFormPage(form: form),
                        ),
                      ),
                child: Text(
                  !submitted && !open && ready
                      ? (formDeadlinePassed(form.deadlineAt, now)
                            ? 'Submission Closed – Deadline has passed'
                            : 'Not open yet')
                      : action,
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _StatusCard extends StatelessWidget {
  const _StatusCard(this.message);
  final String message;
  @override
  Widget build(BuildContext context) => LnuCard(child: Text(message));
}
