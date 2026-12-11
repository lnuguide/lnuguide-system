import 'dart:async';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lnu_guide/app.dart';
import 'package:lnu_guide/core/live/auth_service.dart';
import 'package:lnu_guide/core/live/community_repository.dart';
import 'package:lnu_guide/core/live/direct_message_repository.dart';
import 'package:lnu_guide/core/live/directory_forms_repository.dart';
import 'package:lnu_guide/core/live/notification_preferences.dart';
import 'package:lnu_guide/core/live/notification_read_repository.dart';
import 'package:lnu_guide/core/live/form_publication_repository.dart';
import 'package:lnu_guide/core/live/guidance_profile_repository.dart';
import 'package:lnu_guide/core/live/live_session.dart';
import 'package:lnu_guide/core/live/published_form_repository.dart';
import 'package:lnu_guide/core/live/student_repository.dart';
import 'package:lnu_guide/core/live/student_account_status.dart';
import 'package:lnu_guide/demo/communication_demo_data.dart';
import 'package:lnu_guide/demo/enrollment_verification_data.dart';
import 'package:lnu_guide/features/auth/presentation/session_gate.dart';
import 'package:lnu_guide/features/communications/presentation/notification_popup.dart';
import 'package:lnu_guide/features/guidance/presentation/guidance_dashboard_page.dart';
import 'package:lnu_guide/shared/widgets/lnu_text_field.dart';

class FakeInbox implements DirectMessageRepository {
  FakeInbox([this.items = const []]);
  final List<DirectConversationStatus> items;
  @override
  Future<List<GuidanceContact>> contacts() async => [];
  @override
  Stream<List<DirectConversationStatus>> inbox({
    required String uid,
    required bool isGuidance,
  }) => Stream.value(items);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeReads implements NotificationReadRepository {
  @override
  Stream<Set<String>> watchReadIds(String uid) => Stream.value({});
  @override
  Future<void> markRead(String uid, Iterable<String> ids) async {}
}

class FakePreferences implements NotificationPreferencesRepository {
  @override
  Stream<NotificationPreferences> watch(String uid) =>
      Stream.value(const NotificationPreferences());
  @override
  Future<void> set(
    String uid,
    NotificationCategory category,
    bool value,
  ) async {}
}

class FakeDirectoryForms implements DirectoryFormsRepository {
  @override
  Stream<List<DirectoryForm>> watchForms() => Stream.value([]);
}

class FakeFormPublications implements FormPublicationRepository {
  @override
  Stream<Map<String, FormPublication>> watch() => Stream.value({});

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeGuidanceProfile implements GuidanceProfileRepository {
  @override
  Stream<GuidanceProfile?> watch(String uid) => Stream.value(null);
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakePublishedForms extends PublishedFormRepository {
  @override
  Stream<List<PublishedForm>> watchPublished({
    required PublishedFormKind kind,
    required int yearLevel,
    required String department,
  }) => Stream.value([]);
}

class FakeAuth implements AuthService {
  final _controller = StreamController<AppUser?>.broadcast();
  AppUser? _user;
  final requested = <String>[];
  AuthException? requestError;
  AuthException? signOutError;
  AuthException? guidanceAccessError;
  String goodCode = '123456';
  AppUser signedInAs = const AppUser(
    uid: 'u1',
    email: 'kim@gmail.com',
    role: 'student',
  );

  @override
  bool get available => true;
  @override
  AppUser? get currentUser => _user;
  @override
  Stream<AppUser?> get userChanges async* {
    yield _user;
    yield* _controller.stream;
  }

  @override
  Future<void> requestOtp(String email) async {
    if (requestError != null) throw requestError!;
    requested.add(email);
  }

  @override
  Future<AppUser> verifyOtp(
    String email,
    String code, {
    required String expectedRole,
  }) async {
    if (code != goodCode) {
      throw const AuthException('That code is incorrect.');
    }
    if (signedInAs.role != expectedRole) {
      throw const AuthException(
        'This account cannot use the selected login option.',
      );
    }
    _user = signedInAs;
    _controller.add(_user);
    return _user!;
  }

  @override
  Future<void> signOut() async {
    if (signOutError != null) throw signOutError!;
    _user = null;
    _controller.add(null);
  }

  @override
  Future<void> verifyGuidanceAccess(AppUser user) async {
    if (guidanceAccessError != null) throw guidanceAccessError!;
  }
}

class FakeStudents implements StudentRepository {
  @override
  Future<void> submitStudentLoad(
    AppUser user,
    Uint8List bytes,
    String fileName,
  ) async {}
  @override
  Future<Uint8List?> loadStudentLoad(String uid) async => qrResult?.future;
  final own = StreamController<StudentRecord?>.broadcast();
  final all = StreamController<List<StudentRecord>>.broadcast();
  StudentRecord? current;
  StudentProfileInput? saved;
  final decisions = <String>[];
  Completer<Uint8List?>? qrResult;

  @override
  Stream<StudentRecord?> watchOwn(String uid) async* {
    yield current;
    yield* own.stream;
  }

  @override
  Stream<List<StudentRecord>> watchAll() async* {
    yield [?current];
    yield* all.stream;
  }

  @override
  Future<void> saveProfile(
    AppUser user,
    StudentProfileInput input, {
    String? previousStudentId,
  }) async {
    saved = input;
    current = StudentRecord(
      uid: user.uid,
      studentId: input.studentId,
      fullName: input.fullName,
      email: user.email,
      contactNumber: input.contactNumber,
      college: input.college,
      program: input.program,
      yearLevel: input.yearLevel,
      status: EnrollmentStatus.notSubmitted,
    );
    own.add(current);
  }

  @override
  Future<void> submitQr(AppUser user, Uint8List bytes, String fileName) async {}

  @override
  Future<Uint8List?> loadQr(String uid) async => qrResult?.future;

  @override
  Future<void> decide({
    required String uid,
    required bool approve,
    String? reason,
    required String reviewerEmail,
  }) async {
    decisions.add('$uid:$approve:$reviewerEmail');
  }
}

StudentRecord record(
  EnrollmentStatus status, {
  String? reason,
  String college = 'College of Computer Studies',
  String? loadFileName,
  StudentAccountStatus? accountStatus,
}) => StudentRecord(
  uid: 'u1',
  studentId: '2021-0001',
  fullName: 'Kim Reyes',
  email: 'kim@gmail.com',
  contactNumber: '09171234567',
  college: college,
  program: 'BSIT',
  yearLevel: 3,
  status: status,
  accountStatusOverride: accountStatus,
  rejectionReason: reason,
  loadFileName: loadFileName,
);

class FakeAnnouncements implements AnnouncementRepository {
  final items = StreamController<List<DemoAnnouncementItem>>.broadcast();
  bool? publishedOnly;

  @override
  Stream<List<DemoAnnouncementItem>> watch({required bool publishedOnly}) {
    this.publishedOnly = publishedOnly;
    return items.stream;
  }

  @override
  Future<void> save(
    DemoAnnouncementItem item, {
    required String authorEmail,
  }) async {}

  @override
  Future<void> delete(String id) async {}

  @override
  Future<void> archive(String id) async {}
}

class FakeReports implements EmergencyReportRepository {
  final reports = StreamController<List<EmergencyReport>>.broadcast();
  String? watchedUid;

  @override
  Stream<List<EmergencyReport>> watchOwn(String uid) {
    watchedUid = uid;
    return reports.stream;
  }

  @override
  Stream<List<EmergencyReport>> watchAll() => reports.stream;

  @override
  Future<void> submit({
    required String uid,
    required String studentName,
    required String studentId,
    required String category,
    required String description,
  }) async {}

  @override
  Future<void> update({
    required String id,
    required String status,
    required String followUpNote,
    required String reviewerEmail,
    String? priority,
  }) async {}

  @override
  Future<void> delete(String id) async {}
}

void main() {
  late FakeAuth auth;
  late FakeStudents students;
  late FakeAnnouncements announcements;
  late FakeReports reports;
  final originalAuth = AuthService.instance;
  final originalStudents = StudentRepository.instance;
  final originalAnnouncements = AnnouncementRepository.instance;
  final originalReports = EmergencyReportRepository.instance;
  final originalMessaging = DirectMessageRepository.instance;
  final originalForms = PublishedFormRepository.instance;
  final originalPublications = FormPublicationRepository.instance;
  final originalGuidanceProfile = GuidanceProfileRepository.instance;
  final originalReads = NotificationReadRepository.instance;
  final originalPreferences = NotificationPreferencesRepository.instance;
  final originalDirectoryForms = DirectoryFormsRepository.instance;

  setUp(() {
    DirectMessageRepository.instance = FakeInbox();
    PublishedFormRepository.instance = FakePublishedForms();
    FormPublicationRepository.instance = FakeFormPublications();
    GuidanceProfileRepository.instance = FakeGuidanceProfile();
    NotificationReadRepository.instance = FakeReads();
    NotificationPreferencesRepository.instance = FakePreferences();
    DirectoryFormsRepository.instance = FakeDirectoryForms();
    auth = FakeAuth();
    students = FakeStudents();
    announcements = FakeAnnouncements();
    reports = FakeReports();
    AuthService.instance = auth;
    StudentRepository.instance = students;
    AnnouncementRepository.instance = announcements;
    EmergencyReportRepository.instance = reports;
  });

  tearDown(() {
    DirectMessageRepository.instance = originalMessaging;
    PublishedFormRepository.instance = originalForms;
    FormPublicationRepository.instance = originalPublications;
    GuidanceProfileRepository.instance = originalGuidanceProfile;
    NotificationReadRepository.instance = originalReads;
    NotificationPreferencesRepository.instance = originalPreferences;
    DirectoryFormsRepository.instance = originalDirectoryForms;
    AuthService.instance = originalAuth;
    StudentRepository.instance = originalStudents;
    AnnouncementRepository.instance = originalAnnouncements;
    EmergencyReportRepository.instance = originalReports;
    LiveSession.clear();
  });

  testWidgets('verified student only subscribes to published announcements', (
    tester,
  ) async {
    auth._user = auth.signedInAs;
    students.current = record(EnrollmentStatus.verified);
    await tester.pumpWidget(const LnuGuideApp(home: SessionGate()));
    await tester.pumpAndSettle();
    expect(announcements.publishedOnly, isTrue);
    expect(reports.watchedUid, auth.signedInAs.uid);
    expect(AnnouncementStore.notifier.value, isEmpty);
    announcements.items.add(const [
      DemoAnnouncementItem(
        id: 'a1',
        title: 'Real news',
        body: 'b',
        date: 'Nov 7, 2026',
        audience: 'All students',
        category: 'General',
      ),
    ]);
    await tester.pump();
    expect(AnnouncementStore.notifier.value.single.title, 'Real news');
    expect(CommunicationDemoData.studentNotifications, isEmpty);
  });

  testWidgets('pending student does not start live feeds', (tester) async {
    auth._user = auth.signedInAs;
    students.current = record(EnrollmentStatus.pending);
    await tester.pumpWidget(const LnuGuideApp(home: SessionGate()));
    await tester.pumpAndSettle();
    expect(announcements.publishedOnly, isNull);
    expect(reports.watchedUid, isNull);
  });

  testWidgets('denied guidance session clears private routes and signs out', (
    tester,
  ) async {
    auth._user = const AppUser(
      uid: 'g1',
      email: 'g@gmail.com',
      role: 'guidance',
    );
    await tester.pumpWidget(const LnuGuideApp(home: SessionGate()));
    await tester.pumpAndSettle();
    expect(LiveSession.user?.uid, 'g1');
    final context = tester.element(find.byType(SessionGate));
    Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: Text('Private guidance screen')),
      ),
    );
    await tester.pumpAndSettle();
    students.all.addError(
      FirebaseException(plugin: 'cloud_firestore', code: 'permission-denied'),
    );
    await tester.pumpAndSettle();
    expect(auth.currentUser, isNull);
    expect(LiveSession.user, isNull);
    expect(find.text('Private guidance screen'), findsNothing);
    expect(find.text('Welcome to LNUGuide'), findsWidgets);
  });

  testWidgets('denied guidance session retries sign-out failure', (
    tester,
  ) async {
    auth._user = const AppUser(
      uid: 'g1',
      email: 'g@gmail.com',
      role: 'guidance',
    );
    await tester.pumpWidget(const LnuGuideApp(home: SessionGate()));
    await tester.pumpAndSettle();
    auth.signOutError = const AuthException('Sign out failed.');
    students.all.addError(
      FirebaseException(plugin: 'cloud_firestore', code: 'permission-denied'),
    );
    await tester.pumpAndSettle();
    expect(LiveSession.user, isNull);
    expect(
      find.textContaining('your session could not be ended'),
      findsOneWidget,
    );
    auth.signOutError = null;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(auth.currentUser, isNull);
  });

  testWidgets('restricted student is signed out after an active session', (
    tester,
  ) async {
    auth._user = auth.signedInAs;
    students.current = record(EnrollmentStatus.verified);
    await tester.pumpWidget(const LnuGuideApp(home: SessionGate()));
    await tester.pumpAndSettle();
    expect(auth.currentUser, isNotNull);
    final context = tester.element(find.byType(SessionGate));
    Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: Text('Private pushed screen')),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Private pushed screen'), findsOneWidget);

    students.own.add(
      record(
        EnrollmentStatus.verified,
        accountStatus: StudentAccountStatus.graduated,
      ),
    );
    await tester.pumpAndSettle();
    expect(auth.currentUser, isNull);
    expect(LiveSession.user, isNull);
    expect(find.text('Private pushed screen'), findsNothing);
    expect(find.text('Welcome to LNUGuide'), findsWidgets);
  });

  testWidgets('restricted sign-out failure blocks access and can be retried', (
    tester,
  ) async {
    auth._user = auth.signedInAs;
    students.current = record(EnrollmentStatus.verified);
    await tester.pumpWidget(const LnuGuideApp(home: SessionGate()));
    await tester.pumpAndSettle();
    auth.signOutError = const AuthException('Sign out failed.');
    students.own.add(
      record(
        EnrollmentStatus.verified,
        accountStatus: StudentAccountStatus.inactive,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Could not end your session'), findsOneWidget);
    expect(find.textContaining('Welcome back, Kim'), findsNothing);
    expect(LiveSession.user, isNull);
    students.own.add(record(EnrollmentStatus.verified));
    await tester.pumpAndSettle();
    expect(find.textContaining('Could not end your session'), findsOneWidget);
    auth.signOutError = null;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(auth.currentUser, isNull);
    expect(find.text('Welcome to LNUGuide'), findsWidgets);
  });

  test(
    'late QR load cannot restore a previous session or old status',
    () async {
      final oldLoad = Completer<Uint8List?>();
      students.qrResult = oldLoad;
      LiveSession.applyStudent(
        auth.signedInAs,
        record(EnrollmentStatus.pending, loadFileName: 'load.pdf'),
      );
      LiveSession.clear();
      oldLoad.complete(Uint8List.fromList([1, 2, 3]));
      await Future<void>.delayed(Duration.zero);
      expect(
        EnrollmentVerificationDemoData.requests.value.containsKey('2021-0001'),
        isFalse,
      );

      final newLoad = Completer<Uint8List?>();
      students.qrResult = newLoad;
      LiveSession.applyStudent(
        auth.signedInAs,
        record(EnrollmentStatus.pending, loadFileName: 'load.pdf'),
      );
      LiveSession.applyStudent(
        auth.signedInAs,
        record(EnrollmentStatus.verified, loadFileName: 'load.pdf'),
      );
      newLoad.complete(Uint8List.fromList([4, 5, 6]));
      await Future<void>.delayed(Duration.zero);
      final request = EnrollmentVerificationDemoData.forStudent('2021-0001');
      expect(request.status, EnrollmentStatus.verified);
      expect(request.loadDocument, [4, 5, 6]);
    },
  );

  test('QR lookup errors are surfaced for retry', () async {
    students.qrResult = Completer<Uint8List?>();
    LiveSession.applyStudent(
      auth.signedInAs,
      record(EnrollmentStatus.pending, loadFileName: 'load.pdf'),
    );
    students.qrResult!.completeError(
      const StudentRepositoryException('Access denied'),
    );
    await Future<void>.delayed(Duration.zero);
    expect(
      LiveSession.loadErrors.value['u1'],
      'Could not load the Student Load. Try again.',
    );
  });

  Future<void> signIn(
    WidgetTester tester, {
    String email = 'kim@gmail.com',
    String role = 'student',
  }) async {
    await tester.ensureVisible(
      find.text(
        role == 'student' ? 'Login as Student' : 'Login as Guidance Personnel',
      ),
    );
    await tester.tap(
      find.text(
        role == 'student' ? 'Login as Student' : 'Login as Guidance Personnel',
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, email);
    await tester.ensureVisible(find.text('Continue'));
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
  }

  testWidgets('wrong role cannot start a session', (tester) async {
    await tester.pumpWidget(const LnuGuideApp(home: SessionGate()));
    await tester.pumpAndSettle();
    await signIn(tester, role: 'guidance');
    await tester.enterText(find.byType(TextFormField).first, '123456');
    await tester.ensureVisible(find.text('Verify'));
    await tester.tap(find.text('Verify'));
    await tester.pumpAndSettle();
    expect(auth.currentUser, isNull);
    expect(
      find.text('This account cannot use the selected login option.'),
      findsOneWidget,
    );
  });

  for (final size in [const Size(320, 640), const Size(1400, 900)]) {
    testWidgets('unified login displays the university seal at $size', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(const LnuGuideApp(home: SessionGate()));
      await tester.pumpAndSettle();
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is Image &&
              widget.image is AssetImage &&
              (widget.image as AssetImage).assetName ==
                  'assets/images/lnu_university_seal.png',
        ),
        findsOneWidget,
      );
      expect(find.text('Login as Student'), findsOneWidget);
      expect(find.text('Login as Guidance Personnel'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('student login selects the student dashboard', (tester) async {
    students.current = record(EnrollmentStatus.verified);
    await tester.pumpWidget(const LnuGuideApp(home: SessionGate()));
    await tester.pumpAndSettle();
    await signIn(tester);
    await tester.enterText(find.byType(TextFormField).first, '123456');
    await tester.ensureVisible(find.text('Verify'));
    await tester.tap(find.text('Verify'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Welcome back, Kim'), findsOneWidget);
    expect(auth.currentUser?.role, 'student');
  });

  testWidgets('guidance login selects the guidance dashboard', (tester) async {
    auth.signedInAs = const AppUser(
      uid: 'g1',
      email: 'g@gmail.com',
      role: 'guidance',
    );
    await tester.pumpWidget(const LnuGuideApp(home: SessionGate()));
    await tester.pumpAndSettle();
    await signIn(tester, email: 'g@gmail.com', role: 'guidance');
    await tester.enterText(find.byType(TextFormField).first, '123456');
    await tester.ensureVisible(find.text('Verify'));
    await tester.tap(find.text('Verify'));
    await tester.pumpAndSettle();
    expect(auth.currentUser?.role, 'guidance');
    expect(find.byType(GuidanceDashboardPage), findsOneWidget);
  });

  testWidgets(
    'signing out before switching roles removes the student session',
    (tester) async {
      students.current = record(EnrollmentStatus.verified);
      await tester.pumpWidget(const LnuGuideApp(home: SessionGate()));
      await tester.pumpAndSettle();
      await signIn(tester);
      await tester.enterText(find.byType(TextFormField).first, '123456');
      await tester.ensureVisible(find.text('Verify'));
      await tester.tap(find.text('Verify'));
      await tester.pumpAndSettle();
      expect(LiveSession.user?.role, 'student');

      await auth.signOut();
      await tester.pumpAndSettle();
      expect(LiveSession.user, isNull);
      auth.signedInAs = const AppUser(
        uid: 'g1',
        email: 'g@gmail.com',
        role: 'guidance',
      );
      await signIn(tester, email: 'g@gmail.com', role: 'guidance');
      await tester.enterText(find.byType(TextFormField).first, '123456');
      await tester.ensureVisible(find.text('Verify'));
      await tester.tap(find.text('Verify'));
      await tester.pumpAndSettle();
      expect(LiveSession.user?.uid, 'g1');
      expect(find.byType(GuidanceDashboardPage), findsOneWidget);
    },
  );

  testWidgets('login role can be changed without keeping the OTP step', (
    tester,
  ) async {
    await tester.pumpWidget(const LnuGuideApp(home: SessionGate()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Login as Student'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Choose another login'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Login as Guidance Personnel'));
    await tester.pumpAndSettle();
    expect(find.text('Guidance Personnel login'), findsOneWidget);
    expect(find.text('Verify your email'), findsNothing);
  });

  testWidgets('guidance access fails closed when verification fails', (
    tester,
  ) async {
    auth._user = const AppUser(
      uid: 'g1',
      email: 'g@gmail.com',
      role: 'guidance',
    );
    auth.guidanceAccessError = const AuthException('Access denied.');
    await tester.pumpWidget(const LnuGuideApp(home: SessionGate()));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Could not verify Guidance access'),
      findsOneWidget,
    );
    expect(LiveSession.user, isNull);
  });

  testWidgets('rejects non-gmail addresses before calling the server', (
    tester,
  ) async {
    await tester.pumpWidget(const LnuGuideApp(home: SessionGate()));
    await tester.pumpAndSettle();
    await signIn(tester, email: 'kim@school.edu');
    expect(find.text('Enter a valid @gmail.com address.'), findsOneWidget);
    expect(auth.requested, isEmpty);
  });

  testWidgets('shows a server error when the code cannot be sent', (
    tester,
  ) async {
    auth.requestError = const AuthException('Email could not be sent.');
    await tester.pumpWidget(const LnuGuideApp(home: SessionGate()));
    await tester.pumpAndSettle();
    await signIn(tester);
    expect(find.text('Email could not be sent.'), findsOneWidget);
    expect(find.text('Verify your email'), findsNothing);
  });

  testWidgets('wrong code shows an error and stays on the OTP form', (
    tester,
  ) async {
    await tester.pumpWidget(const LnuGuideApp(home: SessionGate()));
    await tester.pumpAndSettle();
    await signIn(tester);
    expect(auth.requested, ['kim@gmail.com']);
    expect(find.text('Verify your email'), findsOneWidget);
    expect(find.text('Resend OTP in 60s'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).first, '000000');
    await tester.tap(find.text('Verify'));
    await tester.pumpAndSettle();
    expect(find.text('That code is incorrect.'), findsOneWidget);
    expect(find.text('Verify your email'), findsOneWidget);
  });

  testWidgets('new student fills the information form, then QR step', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const LnuGuideApp(home: SessionGate()));
    await tester.pumpAndSettle();
    await signIn(tester);
    await tester.enterText(find.byType(TextFormField).first, '123456');
    await tester.tap(find.text('Verify'));
    await tester.pumpAndSettle();

    expect(find.text('Student information'), findsNothing);
    expect(find.text('Sign out'), findsOneWidget);
    expect(find.text('STEP 1 OF 2 · STUDENT SETUP'), findsOneWidget);
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Enter your Student ID.'), findsOneWidget);
    expect(find.text('Enter your college.'), findsOneWidget);

    Finder field(String label) => find.descendant(
      of: find.byWidgetPredicate(
        (widget) => widget is LnuTextField && widget.label == label,
      ),
      matching: find.byType(TextFormField),
    );
    await tester.enterText(field('Student ID'), '2021-0001');
    await tester.enterText(field('Full name'), 'Kim Reyes');
    await tester.enterText(field('Contact number'), '09171234567');
    await tester.enterText(field('College'), '  Custom College  ');
    await tester.enterText(field('Program'), 'BSIT');
    await tester.tap(find.text('Year level'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('3rd Year').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(students.saved?.studentId, '2021-0001');
    expect(students.saved?.yearLevel, 3);
    expect(students.saved?.college, 'Custom College');
    expect(find.text('Enrollment Verification'), findsWidgets);
    expect(find.text('Sign out'), findsOneWidget);
  });

  testWidgets('pending student sees status and cannot resubmit', (
    tester,
  ) async {
    auth._user = auth.signedInAs;
    students.current = record(
      EnrollmentStatus.pending,
      loadFileName: 'load.pdf',
    );
    await tester.pumpWidget(const LnuGuideApp(home: SessionGate()));
    await tester.pumpAndSettle();
    expect(find.text('Choose Student Load'), findsNothing);
    expect(find.text('Edit my information'), findsNothing);
  });

  testWidgets('rejected student sees reason and can edit information', (
    tester,
  ) async {
    auth._user = auth.signedInAs;
    students.current = record(
      EnrollmentStatus.rejected,
      reason: 'QR image was blurry.',
      college: 'Previously entered custom college',
    );
    await tester.pumpWidget(const LnuGuideApp(home: SessionGate()));
    await tester.pumpAndSettle();
    expect(find.textContaining('QR image was blurry.'), findsWidgets);
    await tester.ensureVisible(find.text('Edit my information'));
    await tester.tap(find.text('Edit my information'));
    await tester.pumpAndSettle();
    expect(find.text('Edit your information'), findsOneWidget);
    expect(find.text('2021-0001'), findsOneWidget);
    expect(find.text('Previously entered custom college'), findsOneWidget);
    await tester.ensureVisible(find.text('Save changes'));
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();
    expect(students.saved?.college, 'Previously entered custom college');
  });

  testWidgets('student information fits a narrow mobile screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    auth._user = auth.signedInAs;
    await tester.pumpWidget(const LnuGuideApp(home: SessionGate()));
    await tester.pumpAndSettle();
    expect(find.text('STEP 1 OF 2 · STUDENT SETUP'), findsOneWidget);
    for (final helper in [
      'e.g., Juan Miguel Santos Dela Cruz (First Name, Middle Name, Last Name).',
      'e.g., 23-9076-592.',
      'Use your verified Gmail address.',
      'e.g., 09123456789.',
      'e.g., College of Information and Computing Studies.',
      'e.g., Bachelor of Science in Information Technology.',
      'Select your current year level as indicated on your Student Load.',
      'Please ensure that all academic and personal information matches the details indicated on your official Student Load or enrollment document.',
    ]) {
      expect(find.text(helper), findsOneWidget);
      await tester.ensureVisible(find.text(helper));
      await tester.pump();
      expect(tester.takeException(), isNull);
    }
    await tester.ensureVisible(find.text('College'));
    expect(find.text('College'), findsOneWidget);
    final college = find.descendant(
      of: find.byWidgetPredicate(
        (widget) => widget is LnuTextField && widget.label == 'College',
      ),
      matching: find.byType(TextFormField),
    );
    final program = find.descendant(
      of: find.byWidgetPredicate(
        (widget) => widget is LnuTextField && widget.label == 'Program',
      ),
      matching: find.byType(TextFormField),
    );
    expect(
      tester
          .widget<LnuTextField>(
            find.byWidgetPredicate(
              (widget) => widget is LnuTextField && widget.label == 'College',
            ),
          )
          .maxLines,
      2,
    );
    expect(
      tester
          .widget<LnuTextField>(
            find.byWidgetPredicate(
              (widget) => widget is LnuTextField && widget.label == 'Program',
            ),
          )
          .maxLines,
      2,
    );
    await tester.enterText(
      college,
      'College of Information and Computing Studies',
    );
    await tester.enterText(
      program,
      'Bachelor of Science in Information Technology',
    );
    expect(
      tester.widget<TextFormField>(college).controller!.text,
      'College of Information and Computing Studies',
    );
    expect(
      tester.widget<TextFormField>(program).controller!.text,
      'Bachelor of Science in Information Technology',
    );
    await tester.ensureVisible(find.text('Continue'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('verified student goes straight to the dashboard', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    auth._user = auth.signedInAs;
    students.current = record(EnrollmentStatus.verified);
    await tester.pumpWidget(const LnuGuideApp(home: SessionGate()));
    await tester.pumpAndSettle();
    expect(find.textContaining('Welcome back, Kim'), findsOneWidget);
    expect(find.text('STUDENT DEMO'), findsNothing);
    expect(find.text('Student Interest Assessment'), findsNothing);
    expect(
      find.text('No forms assigned to your year level.'),
      findsNWidgets(2),
    );
    expect(find.text('Alex Rivera'), findsNothing);
    await tester.tap(find.byTooltip('Direct Messaging'));
    await tester.pumpAndSettle();
    expect(find.text('No conversations found'), findsOneWidget);
  });

  testWidgets('switching student accounts displays the new record only', (
    tester,
  ) async {
    auth._user = auth.signedInAs;
    students.current = record(EnrollmentStatus.verified);
    await tester.pumpWidget(const LnuGuideApp(home: SessionGate()));
    await tester.pumpAndSettle();
    expect(find.textContaining('Welcome back, Kim'), findsOneWidget);

    students.current = const StudentRecord(
      uid: 'u2',
      studentId: '2022-0002',
      fullName: 'Pat Santos',
      email: 'pat@gmail.com',
      contactNumber: '09171234568',
      college: 'College of Education',
      program: 'Education',
      yearLevel: 5,
      status: EnrollmentStatus.verified,
    );
    auth._user = const AppUser(
      uid: 'u2',
      email: 'pat@gmail.com',
      role: 'student',
    );
    auth._controller.add(auth._user);
    await tester.pumpAndSettle();
    expect(find.textContaining('Welcome back, Pat'), findsOneWidget);
    expect(find.textContaining('Welcome back, Kim'), findsNothing);
    expect(LiveSession.roster.value.single.uid, 'u2');
    expect(reports.watchedUid, 'u2');
  });

  testWidgets('student profile name updates the dashboard in real time', (
    tester,
  ) async {
    auth._user = auth.signedInAs;
    students.current = record(EnrollmentStatus.verified);
    await tester.pumpWidget(const LnuGuideApp(home: SessionGate()));
    await tester.pumpAndSettle();
    expect(find.textContaining('Welcome back, Kim'), findsOneWidget);
    students.own.add(
      const StudentRecord(
        uid: 'u1',
        studentId: '2021-0001',
        fullName: 'Taylor Student',
        email: 'kim@gmail.com',
        contactNumber: '09171234567',
        college: 'College',
        program: 'Program',
        yearLevel: 1,
        status: EnrollmentStatus.verified,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Welcome back, Taylor'), findsOneWidget);
    expect(find.textContaining('Welcome back, Kim'), findsNothing);
  });

  testWidgets('mobile conversation stays usable when keyboard opens', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    DirectMessageRepository.instance = FakeInbox([
      const DirectConversationStatus(
        conversation: DirectConversation(
          id: 'u1__g1',
          studentUid: 'u1',
          guidanceUid: 'g1',
          studentName: 'Kim Reyes',
          studentId: '2021-0001',
          guidanceEmail: 'counselor@example.com',
        ),
        inbox: DirectInboxState(),
        messages: [],
        ownReceipt: null,
        otherReceipt: null,
        uid: 'u1',
      ),
    ]);
    auth._user = auth.signedInAs;
    students.current = record(EnrollmentStatus.verified);
    await tester.pumpWidget(const LnuGuideApp(home: SessionGate()));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Direct Messaging'));
    await tester.pumpAndSettle();
    // Phones label the conversation list "Inbox" (heading plus the filter).
    expect(find.text('Inbox'), findsWidgets);
    expect(find.text('Conversations'), findsNothing);
    expect(find.text('Your conversations'), findsNothing);
    await tester.tap(find.text('counselor@example.com').first);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextField, 'Write a message'));
    tester.view.viewInsets = const FakeViewPadding(bottom: 320);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final composer = find.widgetWithText(TextField, 'Write a message');
    final send = find.byTooltip('Send message');
    expect(composer, findsOneWidget);
    expect(send, findsOneWidget);
    expect(tester.getBottomLeft(composer).dy, lessThanOrEqualTo(524));
    expect(tester.getBottomLeft(send).dy, lessThanOrEqualTo(524));
    await tester.enterText(composer, 'Hello');
    expect(tester.takeException(), isNull);
  });

  testWidgets('mobile notifications use a full page and can return home', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    auth._user = auth.signedInAs;
    students.current = record(EnrollmentStatus.verified);
    await tester.pumpWidget(const LnuGuideApp(home: SessionGate()));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Notifications'));
    await tester.pumpAndSettle();
    final list = tester.widget<NotificationList>(find.byType(NotificationList));
    expect(list.fullPage, isTrue);
    expect(list.showTitle, isFalse);
    expect(find.text('Notifications'), findsOneWidget);
    expect(find.text('View all notifications'), findsNothing);
    expect(find.text('Mark all as read'), findsOneWidget);
    expect(find.text('Unread'), findsOneWidget);
    expect(find.byTooltip('Direct Messaging'), findsNothing);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.textContaining('Welcome back, Kim'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('live guidance notifications use a full page and return home', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    auth._user = const AppUser(
      uid: 'g1',
      email: 'guidance@example.com',
      role: 'guidance',
    );
    await tester.pumpWidget(const LnuGuideApp(home: SessionGate()));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Notifications'));
    await tester.pumpAndSettle();
    final list = tester.widget<NotificationList>(find.byType(NotificationList));
    expect(list.fullPage, isTrue);
    expect(list.showTitle, isFalse);
    expect(find.text('Notifications'), findsOneWidget);
    expect(find.byTooltip('Inbox'), findsNothing);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byTooltip('Inbox'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('mobile edit profile has one header and returns to profile', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    auth._user = auth.signedInAs;
    students.current = record(EnrollmentStatus.verified);
    await tester.pumpWidget(const LnuGuideApp(home: SessionGate()));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Profile'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Edit profile'));
    await tester.tap(find.text('Edit profile'));
    await tester.pumpAndSettle();
    expect(find.text('Edit profile'), findsOneWidget);
    expect(find.text('Profile'), findsNothing);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Profile'), findsOneWidget);
    // The shell bar is the only page title on phones.
    expect(find.text('Your profile'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('guidance sign-in opens the dashboard with the live roster', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    auth._user = const AppUser(
      uid: 'g1',
      email: 'yadao.mershella.g@gmail.com',
      role: 'guidance',
    );
    students.current = record(EnrollmentStatus.pending);
    await tester.pumpWidget(const LnuGuideApp(home: SessionGate()));
    await tester.pumpAndSettle();
    expect(LiveSession.roster.value.single.studentId, '2021-0001');
    expect(find.byTooltip('Manage Guidance Personnel'), findsNothing);
    expect(find.text('Registered students'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Semantics &&
            widget.properties.label ==
                'Registered students: 0. Verified students',
      ),
      findsOneWidget,
    );
    students.all.add([
      record(EnrollmentStatus.verified),
      record(EnrollmentStatus.verified),
      record(EnrollmentStatus.notSubmitted),
      record(EnrollmentStatus.pending),
      record(EnrollmentStatus.rejected),
    ]);
    await tester.pumpAndSettle();
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Semantics &&
            widget.properties.label ==
                'Registered students: 2. Verified students',
      ),
      findsOneWidget,
    );
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Semantics &&
            widget.properties.label ==
                'Unverified students: 3. Students not verified',
      ),
      findsOneWidget,
    );
    students.all.add([record(EnrollmentStatus.verified)]);
    await tester.pumpAndSettle();
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Semantics &&
            widget.properties.label ==
                'Registered students: 1. Verified students',
      ),
      findsOneWidget,
    );
    expect(find.text('Assessment submissions'), findsOneWidget);
    expect(find.text('Unread messages'), findsOneWidget);
    expect(find.text('Published announcements'), findsOneWidget);
    expect(find.text('Emergency Support'), findsOneWidget);
    expect(find.text('Jamie Santos'), findsNothing);
    expect(find.text('1,248'), findsNothing);
    expect(find.text('Loading or unavailable'), findsNWidgets(2));
    announcements.items.add(const [
      DemoAnnouncementItem(
        id: 'published',
        title: 'Published',
        body: 'Body',
        date: 'Nov 7, 2026',
        audience: 'All students',
        category: 'General',
      ),
      DemoAnnouncementItem(
        id: 'draft',
        title: 'Draft',
        body: 'Body',
        date: 'Nov 7, 2026',
        audience: 'All students',
        category: 'General',
        isPublished: false,
      ),
    ]);
    reports.reports.add(const []);
    await tester.pumpAndSettle();
    expect(find.text('Loading or unavailable'), findsNothing);
    expect(find.text('Published items'), findsOneWidget);
    expect(find.text('Reports received'), findsOneWidget);
    expect(find.text('0'), findsNWidgets(5));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'live guidance mobile navigation excludes retired personnel controls',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      auth._user = const AppUser(
        uid: 'g1',
        email: 'guidance@gmail.com',
        role: 'guidance',
      );
      await tester.pumpWidget(const LnuGuideApp(home: SessionGate()));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Expand navigation'));
      await tester.pumpAndSettle();
      expect(find.text('Manage Guidance Personnel'), findsNothing);
      expect(find.byTooltip('Manage Guidance Personnel'), findsNothing);
      expect(find.text('Student and Teacher Directory'), findsWidgets);
      expect(find.text('Direct Messaging'), findsWidgets);
      expect(find.text('Emergency Support'), findsWidgets);
      expect(tester.takeException(), isNull);
    },
  );
}
