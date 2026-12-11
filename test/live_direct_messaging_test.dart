import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lnu_guide/core/live/auth_service.dart';
import 'package:lnu_guide/core/live/direct_message_repository.dart';
import 'package:lnu_guide/core/live/live_session.dart';
import 'package:lnu_guide/core/live/student_repository.dart';
import 'package:lnu_guide/demo/enrollment_verification_data.dart';
import 'package:lnu_guide/features/messaging/presentation/live_direct_messaging_page.dart';

class FakeMessages implements DirectMessageRepository {
  bool failSend = false;
  bool failContacts = false;
  bool archived = false;
  bool hidden = false;
  int readCalls = 0;
  DirectReceipt? ownReceipt;
  DirectReceipt? otherReceipt;
  final time = DateTime.utc(2026, 1, 1);
  GuidanceContact? started;
  final updates = StreamController<void>.broadcast();
  final sent = <String>[];
  @override
  Future<List<GuidanceContact>> contacts() async {
    if (failContacts) throw StateError('offline');
    return [
      const GuidanceContact(
        uid: 'guidance',
        email: 'guidance@example.com',
        name: 'Alex Smith',
      ),
      const GuidanceContact(
        uid: 'new-guidance',
        email: 'new@example.com',
        name: 'Jamie Santos',
      ),
    ];
  }

  @override
  Stream<List<DirectConversation>> conversations({
    required String uid,
    required bool isGuidance,
  }) => Stream.value([
    const DirectConversation(
      id: 'student__guidance',
      studentUid: 'student',
      guidanceUid: 'guidance',
      studentName: 'Student One',
      studentId: 'S1',
      guidanceEmail: 'guidance@example.com',
    ),
  ]);
  @override
  Stream<List<DirectMessage>> messages(String conversationId) => Stream.value([
    const DirectMessage(
      id: 'm1',
      senderUid: 'student',
      text: 'Hello',
      createdAt: null,
    ),
  ]);
  @override
  Stream<List<DirectConversationStatus>> inbox({
    required String uid,
    required bool isGuidance,
  }) async* {
    List<DirectConversationStatus> current() => [
      for (final item in [
        const DirectConversation(
          id: 'student__guidance',
          studentUid: 'student',
          guidanceUid: 'guidance',
          studentName: 'Student One',
          studentId: 'S1',
          guidanceEmail: 'guidance@example.com',
        ),
        if (started != null)
          DirectConversation(
            id: 'student__${started!.uid}',
            studentUid: 'student',
            guidanceUid: started!.uid,
            studentName: 'Student One',
            studentId: 'S1',
            guidanceEmail: started!.email,
          ),
      ])
        DirectConversationStatus(
          conversation: item,
          inbox: DirectInboxState(
            archived: archived,
            hiddenAt: hidden ? time.add(const Duration(seconds: 1)) : null,
          ),
          messages: [
            DirectMessage(
              id: 'm1',
              senderUid: 'student',
              text: 'Hello',
              createdAt: time,
            ),
          ],
          ownReceipt: ownReceipt,
          otherReceipt: otherReceipt,
          uid: uid,
        ),
    ];
    yield current();
    await for (final _ in updates.stream) {
      yield current();
    }
  }

  @override
  Future<void> hide({
    required String conversationId,
    required String uid,
  }) async {
    hidden = true;
    updates.add(null);
  }

  @override
  Future<void> restore({
    required String conversationId,
    required String uid,
  }) async {
    hidden = false;
    archived = false;
    updates.add(null);
  }

  @override
  Future<void> setArchived({
    required String conversationId,
    required String uid,
    required bool archived,
  }) async {
    this.archived = archived;
    updates.add(null);
  }

  @override
  Future<void> markRead({
    required String conversationId,
    required String uid,
    required DirectMessage message,
  }) async {
    readCalls++;
    ownReceipt = DirectReceipt(
      messageId: message.id,
      readAt: message.createdAt!,
    );
    updates.add(null);
  }

  @override
  Future<void> start({
    required String studentUid,
    required String studentName,
    required String studentId,
    required GuidanceContact contact,
  }) async {
    started = contact;
    updates.add(null);
  }

  @override
  Future<void> send({
    required String conversationId,
    required String senderUid,
    required String text,
  }) async {
    if (failSend) throw StateError('offline');
    sent.add(text);
  }
}

void main() {
  final original = DirectMessageRepository.instance;
  late FakeMessages fake;
  setUp(() {
    fake = FakeMessages();
    DirectMessageRepository.instance = fake;
    LiveSession.user = const AppUser(
      uid: 'guidance',
      email: 'guidance@example.com',
      role: 'guidance',
    );
  });
  tearDown(() {
    DirectMessageRepository.instance = original;
    LiveSession.clear();
    fake.updates.close();
  });

  testWidgets('personnel can open and send a message', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: LiveDirectMessagingPage()));
    await tester.pumpAndSettle();
    expect(find.text('Student One'), findsOneWidget);
    expect(find.text('S1'), findsOneWidget);
    await tester.tap(find.text('Student One'));
    await tester.pumpAndSettle();
    expect(find.text('Hello'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextField, 'Write a message'),
      'Reply',
    );
    await tester.tap(find.byTooltip('Send message'));
    await tester.pumpAndSettle();
    expect(fake.sent, ['Reply']);
    expect(
      tester
          .widget<TextField>(find.widgetWithText(TextField, 'Write a message'))
          .controller!
          .text,
      '',
    );
  });

  testWidgets('guidance sees current student name in existing conversations', (
    tester,
  ) async {
    StudentRecord student(String name) => StudentRecord(
      uid: 'student',
      studentId: 'S1',
      fullName: name,
      email: 's@example.com',
      contactNumber: '',
      college: '',
      program: '',
      yearLevel: 1,
      status: EnrollmentStatus.verified,
    );
    LiveSession.roster.value = [student('New Student Name')];
    await tester.pumpWidget(const MaterialApp(home: LiveDirectMessagingPage()));
    await tester.pumpAndSettle();
    expect(find.text('Student One'), findsNothing);
    await tester.tap(find.text('New Student Name'));
    await tester.pumpAndSettle();
    LiveSession.roster.value = [student('Updated Student Name')];
    await tester.pumpAndSettle();
    expect(find.text('Updated Student Name'), findsWidgets);
    expect(find.text('New Student Name'), findsNothing);
    await tester.enterText(
      find.widgetWithText(TextField, 'Search conversations'),
      'Updated',
    );
    await tester.pumpAndSettle();
    expect(find.text('Updated Student Name'), findsWidgets);
  });

  testWidgets('failed sends retain the message and show an error', (
    tester,
  ) async {
    fake.failSend = true;
    await tester.pumpWidget(const MaterialApp(home: LiveDirectMessagingPage()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Student One'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Write a message'),
      'Not sent',
    );
    await tester.tap(find.byTooltip('Send message'));
    await tester.pumpAndSettle();
    expect(
      find.text('Message not sent. Check your connection and try again.'),
      findsOneWidget,
    );
    expect(
      tester
          .widget<TextField>(find.widgetWithText(TextField, 'Write a message'))
          .controller!
          .text,
      'Not sent',
    );
    expect(fake.sent, isEmpty);
  });

  testWidgets('student chooses an individual Guidance account', (tester) async {
    LiveSession.user = const AppUser(
      uid: 'student',
      email: 's@example.com',
      role: 'student',
    );
    LiveSession.roster.value = [
      const StudentRecord(
        uid: 'student',
        studentId: 'S1',
        fullName: 'Student One',
        email: 's@example.com',
        contactNumber: '',
        college: '',
        program: '',
        yearLevel: 1,
        status: EnrollmentStatus.verified,
      ),
    ];
    await tester.pumpWidget(const MaterialApp(home: LiveDirectMessagingPage()));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('New conversation'));
    await tester.pumpAndSettle();
    expect(find.text('Jamie Santos'), findsOneWidget);
    await tester.tap(find.text('Jamie Santos'));
    await tester.pumpAndSettle();
    expect(fake.started?.uid, 'new-guidance');
    expect(find.text('Jamie Santos'), findsWidgets);
  });

  testWidgets('search filters conversations by name or student ID', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: LiveDirectMessagingPage()));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Search conversations'),
      'missing',
    );
    await tester.pumpAndSettle();
    expect(find.text('No matches'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextField, 'Search conversations'),
      'S1',
    );
    await tester.pumpAndSettle();
    expect(find.text('Student One'), findsOneWidget);
  });

  testWidgets('messaging fits phone and desktop layouts', (tester) async {
    for (final size in [const Size(320, 640), const Size(1200, 800)]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      await tester.pumpWidget(
        const MaterialApp(home: LiveDirectMessagingPage()),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Student One'));
      await tester.pumpAndSettle();
      expect(find.text('Hello'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    }
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  });

  testWidgets('archive and unarchive are private inbox actions', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: LiveDirectMessagingPage()));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Conversation actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Archive').last);
    await tester.pumpAndSettle();
    expect(fake.archived, isTrue);
    expect(find.text('Student One'), findsNothing);
    await tester.tap(find.text('Archived'));
    await tester.pumpAndSettle();
    expect(find.text('Student One'), findsOneWidget);
    await tester.tap(find.byTooltip('Conversation actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Unarchive'));
    await tester.pumpAndSettle();
    expect(fake.archived, isFalse);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Inbox'));
    await tester.pumpAndSettle();
    expect(find.text('Student One'), findsOneWidget);
  });

  testWidgets('delete confirms and hides only the inbox entry', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: LiveDirectMessagingPage()));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Conversation actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete from inbox'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Messages are retained'), findsOneWidget);
    await tester.tap(find.text('Delete from inbox').last);
    await tester.pumpAndSettle();
    expect(fake.hidden, isTrue);
    expect(find.text('Student One'), findsNothing);
  });

  testWidgets('opening a thread marks its messages read', (tester) async {
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpWidget(const MaterialApp(home: LiveDirectMessagingPage()));
    await tester.pumpAndSettle();
    expect(find.text('1'), findsOneWidget);
    await tester.tap(find.text('Student One'));
    await tester.pumpAndSettle();
    expect(fake.readCalls, 1);
    expect(find.text('1'), findsNothing);
  });

  testWidgets('shows seen for messages read by the other person', (
    tester,
  ) async {
    LiveSession.user = const AppUser(
      uid: 'student',
      email: 's@example.com',
      role: 'student',
    );
    fake.otherReceipt = DirectReceipt(messageId: 'm1', readAt: fake.time);
    await tester.pumpWidget(const MaterialApp(home: LiveDirectMessagingPage()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Alex Smith'));
    await tester.pumpAndSettle();
    expect(find.text('Seen'), findsOneWidget);
  });

  testWidgets(
    'student sees and searches the Guidance name in existing threads',
    (tester) async {
      LiveSession.user = const AppUser(
        uid: 'student',
        email: 's@example.com',
        role: 'student',
      );
      await tester.pumpWidget(
        const MaterialApp(home: LiveDirectMessagingPage()),
      );
      await tester.pumpAndSettle();
      expect(find.text('Alex Smith'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextField, 'Search conversations'),
        'Alex',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Alex Smith'));
      await tester.pumpAndSettle();
      expect(find.text('Alex Smith'), findsWidgets);
    },
  );

  testWidgets('name lookup failure shows email and supports retry', (
    tester,
  ) async {
    LiveSession.user = const AppUser(
      uid: 'student',
      email: 's@example.com',
      role: 'student',
    );
    fake.failContacts = true;
    await tester.pumpWidget(const MaterialApp(home: LiveDirectMessagingPage()));
    await tester.pumpAndSettle();
    expect(find.text('guidance@example.com'), findsOneWidget);
    expect(
      find.textContaining('Could not load Guidance names'),
      findsOneWidget,
    );
    fake.failContacts = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Alex Smith'), findsOneWidget);
  });
}
