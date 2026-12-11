import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../demo/communication_demo_data.dart';
import '../../demo/enrollment_verification_data.dart';
import 'auth_service.dart';
import 'community_repository.dart';
import 'direct_message_repository.dart';
import 'directory_forms_repository.dart';
import 'form_results_repository.dart';
import 'live_session.dart';
import 'notification_preferences.dart';
import 'notification_read_repository.dart';
import 'published_form_repository.dart';

enum NotificationDestination {
  messages,
  announcement,
  form,
  verification,
  emergency,
  submission,
}

class LiveNotification {
  const LiveNotification({
    required this.id,
    required this.title,
    required this.description,
    required this.destination,
    this.date,
    this.critical = false,
    this.form,
    this.formId,
    this.kind,
    this.studentId,
    this.conversationId,
    this.sourceRead = false,
  });
  final String id, title, description;
  final NotificationDestination destination;
  final DateTime? date;
  final bool critical;
  final bool sourceRead;
  final PublishedForm? form;
  final String? formId, studentId, conversationId;
  final PublishedFormKind? kind;
}

class NotificationFeed extends ChangeNotifier {
  NotificationFeed(this.user, {this.verificationOnly = false}) {
    _listen(NotificationReadRepository.instance.watchReadIds(user.uid), (
      Set<String> value,
    ) {
      readIds = value;
      readsReady = true;
    }, 'read status');
    _listen(NotificationPreferencesRepository.instance.watch(user.uid), (
      NotificationPreferences value,
    ) {
      preferences = value;
      preferencesReady = true;
    }, 'preferences');
    if (!verificationOnly) {
      _listen(
        DirectMessageRepository.instance.inbox(
          uid: user.uid,
          isGuidance: user.isGuidance,
        ),
        (List<DirectConversationStatus> value) {
          messages = value;
        },
        'messages',
      );
    }
    LiveSession.emergencyReports.addListener(_refresh);
    LiveSession.roster.addListener(_rosterChanged);
    LiveSession.reportsReady.addListener(_refresh);
    LiveSession.announcementsReady.addListener(_refresh);
    LiveSession.feedError.addListener(_refresh);
    AnnouncementStore.notifier.addListener(_refresh);
    if (verificationOnly) {
      return;
    } else if (user.isGuidance) {
      _listen(
        DirectoryFormsRepository.instance.watchForms(),
        _setForms,
        'forms',
      );
    } else {
      _updateStudentForms();
      DirectMessageRepository.instance
          .contacts()
          .then((items) {
            if (_disposed) return;
            contacts = {for (final item in items) item.uid: item.displayName};
            notifyListeners();
          })
          .catchError((Object error) {
            if (_disposed) return;
            debugPrint('Could not load guidance names: $error');
            errors.add('guidance names');
            notifyListeners();
          });
    }
  }
  final AppUser user;
  final bool verificationOnly;
  final List<StreamSubscription<dynamic>> _subscriptions = [];
  final Map<PublishedFormKind, StreamSubscription<List<PublishedForm>>>
  _studentFormSubs = {};
  (int, String)? _studentAssignment;
  final Map<String, StreamSubscription<List<PublishedForm>>> _versionSubs = {};
  final Map<String, StreamSubscription<List<FormSubmission>>> _responseSubs =
      {};
  final Map<String, PublishedForm> _versions = {};
  final Map<String, List<FormSubmission>> _responses = {};
  final Map<PublishedFormKind, List<PublishedForm>> forms = {};
  final Set<String> errors = {};
  Set<String> readIds = {};
  NotificationPreferences? preferences;
  List<DirectConversationStatus> messages = [];
  Map<String, String> contacts = {};
  bool readsReady = false, preferencesReady = false, _disposed = false;
  final unread = ValueNotifier<int>(0);

  void _listen<T>(Stream<T> stream, void Function(T) onData, String label) {
    _subscriptions.add(
      stream.listen(
        (value) {
          onData(value);
          errors.remove(label);
          _refresh();
        },
        onError: (Object error) {
          debugPrint('Notification $label failed: $error');
          errors.add(label);
          _refresh();
        },
      ),
    );
  }

  void _rosterChanged() {
    if (!user.isGuidance && !verificationOnly) _updateStudentForms();
    _refresh();
  }

  void _updateStudentForms() {
    final roster = LiveSession.roster.value;
    final assignment = roster.length == 1
        ? (roster.single.yearLevel, roster.single.college)
        : null;
    if (assignment == _studentAssignment) return;
    _studentAssignment = assignment;
    for (final sub in _studentFormSubs.values) {
      sub.cancel();
    }
    _studentFormSubs.clear();
    forms.clear();
    for (final kind in PublishedFormKind.values) {
      final label = '${kind.name} forms';
      errors.remove(label);
      if (assignment == null) continue;
      _studentFormSubs[kind] = PublishedFormRepository.instance
          .watchPublished(
            kind: kind,
            yearLevel: assignment.$1,
            department: assignment.$2,
          )
          .listen(
            (value) {
              forms[kind] = value;
              errors.remove(label);
              _refresh();
            },
            onError: (Object error) {
              debugPrint('Notification $label failed: $error');
              errors.add(label);
              _refresh();
            },
          );
    }
  }

  void _setForms(List<DirectoryForm> items) {
    final ids = items.map((item) => item.id).toSet();
    for (final id in _versionSubs.keys.toList()) {
      if (!ids.contains(id)) {
        _versionSubs.remove(id)?.cancel();
        errors.remove('versions:$id');
        _setVersions(id, []);
      }
    }
    for (final item in items) {
      if (_versionSubs.containsKey(item.id)) continue;
      _versionSubs[item.id] = FormResultsRepository.instance
          .watchVersions(item.id, item.kind)
          .listen(
            (versions) {
              _setVersions(item.id, versions);
              errors.remove('versions:${item.id}');
              _refresh();
            },
            onError: (Object error) {
              debugPrint('Notification versions failed: $error');
              errors.add('versions:${item.id}');
              _refresh();
            },
          );
    }
  }

  void _setVersions(String formId, List<PublishedForm> versions) {
    final ids = versions.map((form) => '${form.id}:${form.version}').toSet();
    for (final key
        in _versions.keys
            .where((key) => _versions[key]!.id == formId && !ids.contains(key))
            .toList()) {
      _responseSubs.remove(key)?.cancel();
      errors.remove('submissions:$key');
      _versions.remove(key);
      _responses.remove(key);
    }
    for (final form in versions) {
      final key = '${form.id}:${form.version}';
      _versions[key] = form;
      _responseSubs.putIfAbsent(
        key,
        () => FormResultsRepository.instance
            .watchSubmissions(form.id, form.version)
            .listen(
              (items) {
                _responses[key] = items;
                errors.remove('submissions:$key');
                _refresh();
              },
              onError: (Object error) {
                debugPrint('Notification submissions failed: $error');
                errors.add('submissions:$key');
                _refresh();
              },
            ),
      );
    }
  }

  void _refresh() {
    if (!_disposed) {
      unread.value = ready ? unreadCount : 0;
      notifyListeners();
    }
  }

  bool get ready => readsReady && preferencesReady;
  bool isRead(LiveNotification item) =>
      item.sourceRead || readIds.contains(item.id);
  int get unreadCount => items.where((item) => !isRead(item)).length;

  List<LiveNotification> get items {
    final result = <LiveNotification>[];
    final prefs = preferences;
    if (prefs?.allows(NotificationCategory.message) == true) {
      for (final status in messages) {
        if (status.hidden || status.inbox.archived) continue;
        final c = status.conversation;
        final name = user.isGuidance
            ? LiveSession.roster.value
                      .where((r) => r.uid == c.studentUid)
                      .firstOrNull
                      ?.fullName ??
                  c.studentName
            : contacts[c.guidanceUid] ?? c.guidanceEmail;
        for (final message in status.messages) {
          if (message.senderUid == user.uid ||
              message.createdAt == null ||
              (status.inbox.hiddenAt != null &&
                  !message.createdAt!.isAfter(status.inbox.hiddenAt!))) {
            continue;
          }
          result.add(
            LiveNotification(
              id: 'message:${c.id}:${message.id}',
              title: 'Message from $name',
              description: message.text,
              date: message.createdAt,
              destination: NotificationDestination.messages,
              conversationId: c.id,
              sourceRead: status.ownReceipt?.includes(message) ?? false,
            ),
          );
        }
      }
    }
    final student = LiveSession.roster.value
        .where((record) => record.uid == user.uid)
        .firstOrNull;
    if (!user.isGuidance &&
        student != null &&
        prefs?.allows(NotificationCategory.announcement) == true) {
      for (final item in AnnouncementStore.publishedFor(student.yearLabel)) {
        result.add(
          LiveNotification(
            id: 'announcement:${item.id}',
            title: item.title,
            description: item.author.isEmpty
                ? item.body
                : 'Posted by ${item.author}\n${item.body}',
            date: item.createdAt,
            destination: NotificationDestination.announcement,
          ),
        );
      }
    }
    if (!user.isGuidance &&
        prefs?.allows(NotificationCategory.assessment) == true) {
      for (final group in forms.values) {
        for (final form in group) {
          result.add(
            LiveNotification(
              id: 'form:${form.id}:${form.version}',
              title: form.title,
              description: form.kind == PublishedFormKind.assessment
                  ? 'Assessment assigned to you'
                  : 'Teacher evaluation assigned to you',
              date: form.startAt,
              destination: NotificationDestination.form,
              form: form,
            ),
          );
        }
      }
    }
    if (prefs?.allows(NotificationCategory.all) == true) {
      for (final r in LiveSession.roster.value) {
        if (user.isGuidance && r.status == EnrollmentStatus.pending) {
          result.add(
            LiveNotification(
              id: 'verification:${r.uid}:${r.submittedAt?.microsecondsSinceEpoch}',
              title: 'Student verification request',
              description: '${r.fullName} · ${r.studentId}',
              date: r.submittedAt,
              destination: NotificationDestination.verification,
              studentId: r.studentId,
            ),
          );
        } else if (!user.isGuidance &&
            (r.status == EnrollmentStatus.verified ||
                r.status == EnrollmentStatus.rejected)) {
          result.add(
            LiveNotification(
              id: 'verification:${r.uid}:${r.status.name}:${r.reviewedAt?.microsecondsSinceEpoch}',
              title:
                  'Enrollment ${r.status == EnrollmentStatus.verified ? 'approved' : 'rejected'}',
              description:
                  r.rejectionReason ??
                  'Your enrollment verification was approved.',
              date: r.reviewedAt,
              destination: NotificationDestination.verification,
            ),
          );
        }
      }
    }
    if (user.isGuidance && prefs?.allows(NotificationCategory.all) == true) {
      for (final entry in _responses.entries) {
        final form = _versions[entry.key];
        if (form == null) continue;
        for (final submission in entry.value) {
          final student = LiveSession.roster.value
              .where((r) => r.uid == submission.studentUid)
              .firstOrNull;
          result.add(
            LiveNotification(
              id: 'submission:${form.id}:${form.version}:${submission.studentUid}',
              title: form.kind == PublishedFormKind.assessment
                  ? 'Assessment submission'
                  : 'Teacher evaluation submission',
              description: '${student?.fullName ?? 'Student'} · ${form.title}',
              date: submission.submittedAt,
              destination: NotificationDestination.submission,
              formId: form.id,
              kind: form.kind,
            ),
          );
        }
      }
    }
    if (!verificationOnly && LiveSession.reportsReady.value) {
      for (final report in LiveSession.emergencyReports.value) {
        final date = report.updatedAt ?? report.createdAt;
        result.add(
          LiveNotification(
            id: 'emergency:${report.id}:${date?.microsecondsSinceEpoch}:${report.status}',
            title: user.isGuidance
                ? 'Urgent Emergency Support'
                : 'Emergency Support update',
            description: user.isGuidance
                ? '${report.studentName} · ${report.category}'
                : EmergencyReport.statusLabel(report.status),
            date: date,
            critical: true,
            destination: NotificationDestination.emergency,
          ),
        );
      }
    }
    result.sort((a, b) {
      if (a.critical != b.critical) return a.critical ? -1 : 1;
      return (b.date ?? DateTime.fromMillisecondsSinceEpoch(0)).compareTo(
        a.date ?? DateTime.fromMillisecondsSinceEpoch(0),
      );
    });
    return result;
  }

  Future<void> markRead(Iterable<String> ids) =>
      NotificationReadRepository.instance.markRead(user.uid, ids);

  @override
  void dispose() {
    _disposed = true;
    for (final subscription in [
      ..._subscriptions,
      ..._studentFormSubs.values,
      ..._versionSubs.values,
      ..._responseSubs.values,
    ]) {
      subscription.cancel();
    }
    LiveSession.emergencyReports.removeListener(_refresh);
    LiveSession.roster.removeListener(_rosterChanged);
    LiveSession.reportsReady.removeListener(_refresh);
    LiveSession.announcementsReady.removeListener(_refresh);
    LiveSession.feedError.removeListener(_refresh);
    AnnouncementStore.notifier.removeListener(_refresh);
    unread.dispose();
    super.dispose();
  }
}
