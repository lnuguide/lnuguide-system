import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lnu_guide/core/live/auth_service.dart';
import 'package:lnu_guide/core/live/community_repository.dart';
import 'package:lnu_guide/core/live/direct_message_repository.dart';
import 'package:lnu_guide/core/live/live_session.dart';
import 'package:lnu_guide/core/live/notification_preferences.dart';
import 'package:lnu_guide/core/live/published_form_repository.dart';
import 'package:lnu_guide/core/live/student_repository.dart';
import 'package:lnu_guide/demo/communication_demo_data.dart';
import 'package:lnu_guide/demo/enrollment_verification_data.dart';
import 'package:lnu_guide/demo/student_dashboard_data.dart';
import 'package:lnu_guide/features/communications/presentation/live_notifications_page.dart';
import 'package:lnu_guide/features/settings/presentation/live_notification_preferences.dart';

class _Preferences implements NotificationPreferencesRepository {
  final updates = StreamController<NotificationPreferences>.broadcast();
  final writes = <(String, NotificationCategory, bool)>[];
  bool fail = false;
  @override
  Stream<NotificationPreferences> watch(String uid) => updates.stream;
  @override
  Future<void> set(
    String uid,
    NotificationCategory category,
    bool value,
  ) async {
    if (fail) throw StateError('offline');
    writes.add((uid, category, value));
  }
}

class _Messages implements DirectMessageRepository {
  _Messages([this.items = const []]);
  final List<DirectConversationStatus> items;
  @override
  Stream<List<DirectConversationStatus>> inbox({
    required String uid,
    required bool isGuidance,
  }) => Stream.value(items);
  @override
  Future<List<GuidanceContact>> contacts() async => [
    const GuidanceContact(
      uid: 'g',
      email: 'g@example.com',
      name: 'Guidance Name',
    ),
  ];
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Forms extends PublishedFormRepository {
  @override
  Stream<PublishedForm?> watchForm(String formId) => watchPublished(
    kind: PublishedFormKind.values.byName(formId),
    yearLevel: 1,
    department: 'College',
  ).map((forms) => forms.single);

  @override
  Stream<SavedFormResponse?> watchOwnResponse({
    required String formId,
    required int version,
    required String uid,
  }) => Stream.value(null);
  @override
  Stream<List<PublishedForm>> watchPublished({
    required PublishedFormKind kind,
    required int yearLevel,
    required String department,
  }) => Stream.value([
    PublishedForm(
      id: kind.name,
      version: 1,
      kind: kind,
      title: 'Real ${kind.name}',
      description: '',
      instructions: '',
      eligibleYears: [yearLevel],
      startAt: DateTime(2025),
      deadlineAt: DateTime(2027),
      questions: const [
        PublishedQuestion(
          id: 'q',
          prompt: 'A question',
          type: PublishedQuestionType.shortAnswer,
          required: true,
          choices: [],
        ),
      ],
    ),
  ]);
}

void main() {
  test('critical emergency updates bypass all preferences', () {
    final preferences = NotificationPreferences.fromMap({
      'all': false,
      'message': false,
      'announcement': false,
      'assessment': false,
      'emergency': false,
    });

    for (final category in NotificationCategory.values) {
      expect(preferences.allows(category), isFalse);
      expect(preferences.allows(category, critical: true), isTrue);
    }
    expect(
      () => NotificationPreferences.fromMap({'all': 'false'}),
      throwsFormatException,
    );
  });

  test('category settings independently filter noncritical updates', () {
    const prefs = NotificationPreferences(
      message: false,
      announcement: true,
      assessment: false,
    );
    expect(prefs.allows(NotificationCategory.message), isFalse);
    expect(prefs.allows(NotificationCategory.announcement), isTrue);
    expect(prefs.allows(NotificationCategory.assessment), isFalse);
  });

  for (final guidance in [false, true]) {
    testWidgets(
      '${guidance ? 'Guidance' : 'Student'} settings persist changes and expose unsupported push',
      (tester) async {
        final old = NotificationPreferencesRepository.instance;
        final fake = _Preferences();
        NotificationPreferencesRepository.instance = fake;
        addTearDown(() async {
          await tester.pumpWidget(const SizedBox());
          await fake.updates.close();
          NotificationPreferencesRepository.instance = old;
        });
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: LiveNotificationPreferences(
                  uid: 'uid',
                  isGuidance: guidance,
                ),
              ),
            ),
          ),
        );
        fake.updates.add(const NotificationPreferences());
        await tester.pumpAndSettle();
        expect(
          find.text('Announcement notifications'),
          guidance ? findsNothing : findsOneWidget,
        );
        expect(
          find.text('Assessment notifications'),
          guidance ? findsNothing : findsOneWidget,
        );
        final email = find.widgetWithText(
          SwitchListTile,
          'Email notifications',
        );
        expect(email, findsOneWidget);
        expect(tester.widget<SwitchListTile>(email).value, isTrue);
        await tester.tap(email);
        await tester.pumpAndSettle();
        expect(fake.writes, [('uid', NotificationCategory.email, false)]);
        fake.writes.clear();
        fake.updates.add(const NotificationPreferences(email: false));
        await tester.pumpAndSettle();
        expect(tester.widget<SwitchListTile>(email).value, isFalse);
        await tester.tap(find.text('All notifications'));
        await tester.pumpAndSettle();
        expect(fake.writes, [('uid', NotificationCategory.all, false)]);
        fake.updates.add(const NotificationPreferences(all: false));
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<SwitchListTile>(
                find.widgetWithText(SwitchListTile, 'All notifications'),
              )
              .value,
          isFalse,
        );
        final push = find.widgetWithText(SwitchListTile, 'Push notifications');
        expect(tester.widget<SwitchListTile>(push).onChanged, isNull);
        fake.fail = true;
        await tester.tap(find.text('Message notifications'));
        await tester.pumpAndSettle();
        expect(
          find.textContaining('Could not save this preference'),
          findsOneWidget,
        );
      },
    );
  }

  testWidgets(
    'live categories filter actual source data while emergency stays visible on preference error',
    (tester) async {
      final oldPrefs = NotificationPreferencesRepository.instance;
      final oldMessages = DirectMessageRepository.instance;
      final oldForms = PublishedFormRepository.instance;
      final prefs = _Preferences();
      NotificationPreferencesRepository.instance = prefs;
      DirectMessageRepository.instance = _Messages();
      PublishedFormRepository.instance = _Forms();
      LiveSession.user = const AppUser(
        uid: 'uid',
        email: 's@example.com',
        role: 'student',
      );
      LiveSession.roster.value = [
        const StudentRecord(
          uid: 'uid',
          studentId: 'ID',
          fullName: 'Student',
          email: '',
          contactNumber: '',
          college: '',
          program: '',
          yearLevel: 1,
          status: EnrollmentStatus.verified,
        ),
      ];
      LiveSession.reportsReady.value = true;
      LiveSession.emergencyReports.value = [
        const EmergencyReport(
          id: 'e',
          studentUid: 'uid',
          studentName: 'Student',
          studentId: 'ID',
          category: '',
          description: '',
          status: 'new',
          followUpNote: '',
          createdAt: null,
        ),
      ];
      LiveSession.announcementsReady.value = true;
      StudentDashboardDemoData.profileNotifier.value =
          StudentDashboardDemoData.profile;
      AnnouncementStore.notifier.value = [
        const DemoAnnouncementItem(
          id: 'a',
          title: 'Real announcement',
          body: '',
          date: '',
          audience: 'All students',
          category: 'General',
        ),
      ];
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox());
        await prefs.updates.close();
        NotificationPreferencesRepository.instance = oldPrefs;
        DirectMessageRepository.instance = oldMessages;
        PublishedFormRepository.instance = oldForms;
        LiveSession.clear();
      });
      await tester.pumpWidget(const MaterialApp(home: LiveNotificationsPage()));
      prefs.updates.add(const NotificationPreferences());
      await tester.pumpAndSettle();
      expect(find.textContaining('Emergency Support · New'), findsOneWidget);
      expect(find.text('No received messages.'), findsOneWidget);
      expect(find.textContaining('Real announcement'), findsOneWidget);
      expect(find.text('Real assessment'), findsOneWidget);
      prefs.updates.add(const NotificationPreferences(all: false));
      await tester.pumpAndSettle();
      expect(find.textContaining('Emergency Support · New'), findsOneWidget);
      expect(find.textContaining('Real announcement'), findsNothing);
      expect(find.textContaining('Real assessment'), findsNothing);
      expect(find.text('No received messages.'), findsNothing);
      prefs.updates.addError(StateError('offline'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Emergency Support · New'), findsOneWidget);
      expect(
        find.textContaining('Could not load notification preferences'),
        findsOneWidget,
      );
    },
  );

  for (final guidance in [false, true]) {
    testWidgets(
      '${guidance ? 'Guidance' : 'Student'} sees real incoming messages and excludes hidden conversations',
      (tester) async {
        final oldPrefs = NotificationPreferencesRepository.instance;
        final oldMessages = DirectMessageRepository.instance;
        final oldForms = PublishedFormRepository.instance;
        final prefs = _Preferences();
        final uid = guidance ? 'g' : 'uid';
        final other = guidance ? 'uid' : 'g';
        final time = DateTime(2026, 1, 1);
        const conversation = DirectConversation(
          id: 'chat',
          studentUid: 'uid',
          guidanceUid: 'g',
          studentName: 'Student Name',
          studentId: 'ID',
          guidanceEmail: 'g@example.com',
        );
        final status = DirectConversationStatus(
          conversation: conversation,
          inbox: const DirectInboxState(),
          messages: [
            DirectMessage(
              id: 'in',
              senderUid: other,
              text: 'Actual incoming message',
              createdAt: time,
            ),
            DirectMessage(
              id: 'out',
              senderUid: uid,
              text: 'Own message',
              createdAt: time,
            ),
          ],
          ownReceipt: null,
          otherReceipt: null,
          uid: uid,
        );
        final hidden = DirectConversationStatus(
          conversation: conversation,
          inbox: DirectInboxState(
            hiddenAt: time.add(const Duration(minutes: 1)),
          ),
          messages: [
            DirectMessage(
              id: 'old',
              senderUid: other,
              text: 'Hidden message',
              createdAt: time,
            ),
          ],
          ownReceipt: null,
          otherReceipt: null,
          uid: uid,
        );
        NotificationPreferencesRepository.instance = prefs;
        DirectMessageRepository.instance = _Messages([status, hidden]);
        PublishedFormRepository.instance = _Forms();
        LiveSession.user = AppUser(
          uid: uid,
          email: 'person@example.com',
          role: guidance ? 'guidance' : 'student',
        );
        LiveSession.roster.value = [
          const StudentRecord(
            uid: 'uid',
            studentId: 'ID',
            fullName: 'Current Student Name',
            email: '',
            contactNumber: '',
            college: '',
            program: '',
            yearLevel: 1,
            status: EnrollmentStatus.verified,
          ),
        ];
        LiveSession.reportsReady.value = true;
        addTearDown(() async {
          await tester.pumpWidget(const SizedBox());
          await prefs.updates.close();
          NotificationPreferencesRepository.instance = oldPrefs;
          DirectMessageRepository.instance = oldMessages;
          PublishedFormRepository.instance = oldForms;
          LiveSession.clear();
        });
        await tester.pumpWidget(
          const MaterialApp(home: LiveNotificationsPage()),
        );
        prefs.updates.add(const NotificationPreferences());
        await tester.pumpAndSettle();
        expect(find.text('Actual incoming message'), findsOneWidget);
        expect(
          find.text(guidance ? 'Current Student Name' : 'Guidance Name'),
          findsOneWidget,
        );
        expect(find.textContaining('Unread ·'), findsOneWidget);
        expect(find.text('Own message'), findsNothing);
        expect(find.text('Hidden message'), findsNothing);
        if (!guidance) {
          expect(find.text('Real assessment'), findsOneWidget);
          expect(find.text('Real evaluation'), findsOneWidget);
        }
        prefs.updates.add(const NotificationPreferences(message: false));
        await tester.pumpAndSettle();
        expect(find.text('Actual incoming message'), findsNothing);
        prefs.updates.add(const NotificationPreferences());
        await tester.pumpAndSettle();
        expect(find.text('Actual incoming message'), findsOneWidget);
        if (!guidance) {
          final start = find.widgetWithText(OutlinedButton, 'Start').first;
          await tester.ensureVisible(start);
          await tester.tap(start);
          await tester.pumpAndSettle();
          expect(find.textContaining('1 questions · Deadline'), findsOneWidget);
        }
      },
    );
  }
}
