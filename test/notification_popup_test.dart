import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lnu_guide/core/live/auth_service.dart';
import 'package:lnu_guide/core/live/community_repository.dart';
import 'package:lnu_guide/core/live/direct_message_repository.dart';
import 'package:lnu_guide/core/live/directory_forms_repository.dart';
import 'package:lnu_guide/core/live/form_results_repository.dart';
import 'package:lnu_guide/core/live/live_session.dart';
import 'package:lnu_guide/core/live/notification_feed.dart';
import 'package:lnu_guide/core/live/notification_preferences.dart';
import 'package:lnu_guide/core/live/notification_read_repository.dart';
import 'package:lnu_guide/core/live/published_form_repository.dart';
import 'package:lnu_guide/core/live/student_repository.dart';
import 'package:lnu_guide/demo/communication_demo_data.dart';
import 'package:lnu_guide/demo/enrollment_verification_data.dart';
import 'package:lnu_guide/features/communications/presentation/notification_popup.dart';

class Reads implements NotificationReadRepository {
  final _stream = StreamController<Set<String>>.broadcast();
  final saved = <String>{};
  @override
  Stream<Set<String>> watchReadIds(String uid) async* {
    yield Set.of(saved);
    yield* _stream.stream;
  }

  @override
  Future<void> markRead(String uid, Iterable<String> ids) async {
    saved.addAll(ids);
    _stream.add(Set.of(saved));
  }
}

class Preferences implements NotificationPreferencesRepository {
  Preferences(this.value);
  NotificationPreferences value;
  @override
  Stream<NotificationPreferences> watch(String uid) => Stream.value(value);
  @override
  Future<void> set(
    String uid,
    NotificationCategory category,
    bool value,
  ) async {}
}

class Messages implements DirectMessageRepository {
  @override
  Stream<List<DirectConversationStatus>> inbox({
    required String uid,
    required bool isGuidance,
  }) => Stream.value([]);
  @override
  Future<List<GuidanceContact>> contacts() async => [];
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class Forms extends PublishedFormRepository {
  @override
  Stream<List<PublishedForm>> watchPublished({
    required PublishedFormKind kind,
    required int yearLevel,
    required String department,
  }) => Stream.value([]);
}

class Directory implements DirectoryFormsRepository {
  @override
  Stream<List<DirectoryForm>> watchForms() => Stream.value([]);
}

class DirectoryWithForm implements DirectoryFormsRepository {
  @override
  Stream<List<DirectoryForm>> watchForms() => Stream.value([
    const DirectoryForm('a_form', PublishedFormKind.assessment),
  ]);
}

class Results implements FormResultsRepository {
  final form = PublishedForm(
    id: 'a_form',
    version: 1,
    kind: PublishedFormKind.assessment,
    title: 'Interest',
    description: '',
    instructions: '',
    eligibleYears: const [1],
    startAt: DateTime(2026),
    deadlineAt: DateTime(2027),
    questions: const [],
  );
  @override
  Stream<List<PublishedForm>> watchVersions(
    String formId,
    PublishedFormKind kind,
  ) => Stream.value([form]);
  @override
  Stream<List<FormSubmission>> watchSubmissions(String formId, int version) =>
      Stream.value([
        FormSubmission(
          studentUid: 'student',
          submittedAt: DateTime(2026),
          response: const SavedFormResponse(submitted: true, answers: {}),
        ),
      ]);
}

class TwoForms implements DirectoryFormsRepository {
  @override
  Stream<List<DirectoryForm>> watchForms() => Stream.value([
    const DirectoryForm('broken', PublishedFormKind.assessment),
    const DirectoryForm('a_form', PublishedFormKind.assessment),
  ]);
}

class PartlyFailingResults extends Results {
  @override
  Stream<List<PublishedForm>> watchVersions(
    String formId,
    PublishedFormKind kind,
  ) => formId == 'broken'
      ? Stream.error(StateError('Version feed unavailable'))
      : super.watchVersions(formId, kind);
}

void main() {
  final oldReads = NotificationReadRepository.instance;
  final oldPrefs = NotificationPreferencesRepository.instance;
  final oldMessages = DirectMessageRepository.instance;
  final oldForms = PublishedFormRepository.instance;
  final oldDirectory = DirectoryFormsRepository.instance;
  final oldResults = FormResultsRepository.instance;
  late Reads reads;
  setUp(() {
    reads = Reads();
    NotificationReadRepository.instance = reads;
    NotificationPreferencesRepository.instance = Preferences(
      const NotificationPreferences(),
    );
    DirectMessageRepository.instance = Messages();
    PublishedFormRepository.instance = Forms();
    DirectoryFormsRepository.instance = Directory();
    LiveSession.roster.value = [
      const StudentRecord(
        uid: 'student',
        studentId: 'ID-1',
        fullName: 'Sample Student',
        email: 'student@example.com',
        contactNumber: '1234567',
        college: 'College',
        program: 'Program',
        yearLevel: 1,
        status: EnrollmentStatus.verified,
      ),
    ];
    AnnouncementStore.notifier.value = const [
      DemoAnnouncementItem(
        id: 'a1',
        title: 'Announcement',
        body: 'Details',
        date: 'Today',
        audience: 'All students',
        category: 'General',
      ),
    ];
    LiveSession.reportsReady.value = true;
    LiveSession.emergencyReports.value = [
      EmergencyReport(
        id: 'e1',
        studentUid: 'student',
        studentName: 'Sample Student',
        studentId: 'ID-1',
        category: 'Safety',
        description: '',
        status: 'new',
        followUpNote: '',
        createdAt: DateTime(2026),
      ),
    ];
  });
  tearDown(() async {
    NotificationReadRepository.instance = oldReads;
    NotificationPreferencesRepository.instance = oldPrefs;
    DirectMessageRepository.instance = oldMessages;
    PublishedFormRepository.instance = oldForms;
    DirectoryFormsRepository.instance = oldDirectory;
    FormResultsRepository.instance = oldResults;
    LiveSession.clear();
    await reads._stream.close();
  });

  testWidgets('student popup filters, persists reads, and navigates', (
    tester,
  ) async {
    const user = AppUser(
      uid: 'student',
      email: 'student@example.com',
      role: 'student',
    );
    final feed = NotificationFeed(user);
    LiveNotification? opened;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            height: 600,
            child: NotificationList(
              feed: feed,
              onOpen: (item) => opened = item,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(feed.items.first.critical, isTrue);
    expect(find.text('Announcement'), findsOneWidget);
    await tester.tap(find.text('Announcement'));
    await tester.pumpAndSettle();
    expect(opened?.destination, NotificationDestination.announcement);
    expect(reads.saved, contains('announcement:a1'));
    await tester.tap(find.text('Unread'));
    await tester.pumpAndSettle();
    expect(find.text('Announcement'), findsNothing);
    await tester.tap(find.text('Mark all as read'));
    await tester.pumpAndSettle();
    expect(find.text('No notifications to show'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    feed.dispose();
    final restored = NotificationFeed(user);
    await tester.pump();
    await tester.pump();
    expect(restored.unreadCount, 0);
    restored.dispose();
  });

  testWidgets(
    'guidance retains critical alerts when preferences are disabled',
    (tester) async {
      NotificationPreferencesRepository.instance = Preferences(
        const NotificationPreferences(all: false),
      );
      const user = AppUser(
        uid: 'guidance',
        email: 'g@example.com',
        role: 'guidance',
      );
      final feed = NotificationFeed(user);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              height: 600,
              child: NotificationList(feed: feed, onOpen: (_) {}),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Urgent Emergency Support'), findsOneWidget);
      expect(feed.items.every((item) => item.critical), isTrue);
      await tester.pumpWidget(const SizedBox());
      feed.dispose();
    },
  );

  testWidgets('guidance receives real submission and verification entries', (
    tester,
  ) async {
    DirectoryFormsRepository.instance = DirectoryWithForm();
    FormResultsRepository.instance = Results();
    LiveSession.roster.value = [
      const StudentRecord(
        uid: 'student',
        studentId: 'ID-1',
        fullName: 'Sample Student',
        email: 'student@example.com',
        contactNumber: '1234567',
        college: 'College',
        program: 'Program',
        yearLevel: 1,
        status: EnrollmentStatus.pending,
      ),
    ];
    final feed = NotificationFeed(
      const AppUser(uid: 'guidance', email: 'g@example.com', role: 'guidance'),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            height: 600,
            child: NotificationList(feed: feed, onOpen: (_) {}),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Student verification request'), findsOneWidget);
    expect(find.text('Assessment submission'), findsOneWidget);
    expect(feed.items.first.critical, isTrue);
    expect(
      feed.items
          .where(
            (item) => item.destination == NotificationDestination.submission,
          )
          .single
          .formId,
      'a_form',
    );
    await tester.pumpWidget(const SizedBox());
    feed.dispose();
  });

  testWidgets('a failed form feed remains visible when another succeeds', (
    tester,
  ) async {
    DirectoryFormsRepository.instance = TwoForms();
    FormResultsRepository.instance = PartlyFailingResults();
    NotificationPreferencesRepository.instance = Preferences(
      const NotificationPreferences(assessment: false),
    );
    final feed = NotificationFeed(
      const AppUser(uid: 'guidance', email: 'g@example.com', role: 'guidance'),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            height: 600,
            child: NotificationList(feed: feed, onOpen: (_) {}),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(feed.errors, contains('versions:broken'));
    expect(find.text('Assessment submission'), findsOneWidget);
    expect(
      find.textContaining('Some notifications could not load'),
      findsOneWidget,
    );
    await tester.pumpWidget(const SizedBox());
    feed.dispose();
  });

  testWidgets('live popup fits a small landscape screen with large text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(640, 320);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final feed = NotificationFeed(
      const AppUser(
        uid: 'student',
        email: 'student@example.com',
        role: 'student',
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(2)),
          child: child!,
        ),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showNotificationPopup(
                context,
                feed: feed,
                onOpen: (_) {},
                onViewAll: () {},
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Notifications'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    feed.dispose();
  });
}
