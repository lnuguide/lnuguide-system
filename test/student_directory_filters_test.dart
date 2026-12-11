import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lnu_guide/core/live/auth_service.dart';
import 'package:lnu_guide/core/live/live_session.dart';
import 'package:lnu_guide/core/live/student_account_status.dart';
import 'package:lnu_guide/core/live/student_repository.dart';
import 'package:lnu_guide/core/live/student_status_admin.dart';
import 'package:lnu_guide/demo/enrollment_verification_data.dart';
import 'package:lnu_guide/features/guidance/presentation/student_directory_page.dart';
import 'package:lnu_guide/shared/widgets/lnu_shell_scope.dart';

class FakeStudentStatusAdmin implements StudentStatusAdmin {
  bool head = false;
  final calls = <String>[];
  List<StudentStatusAudit> events = [];
  bool historyFails = false;
  @override
  Future<bool> canManageStudentStatus() async => head;
  @override
  Future<List<StudentStatusAudit>> history(String studentUid) async {
    if (historyFails) {
      throw const StudentStatusAdminException('History unavailable.');
    }
    return events;
  }

  @override
  Future<void> restrict({
    required String studentUid,
    required String status,
    required String reason,
    required String verificationReference,
  }) async {
    calls.add('$studentUid:$status:$reason:$verificationReference');
  }
}

void main() {
  testWidgets(
    'live directory filters account status separately from verification',
    (tester) async {
      tester.view.physicalSize = const Size(1600, 1100);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(() {
        LiveSession.user = null;
        LiveSession.roster.value = const [];
      });
      final oldAdmin = StudentStatusAdmin.instance;
      StudentStatusAdmin.instance = FakeStudentStatusAdmin();
      addTearDown(() => StudentStatusAdmin.instance = oldAdmin);
      LiveSession.user = const AppUser(
        uid: 'g1',
        email: 'g@gmail.com',
        role: 'guidance',
      );
      LiveSession.roster.value = [
        for (final (uid, name, status) in [
          ('s1', 'Active Student', StudentAccountStatus.active),
          ('s2', 'Graduated Student', StudentAccountStatus.graduated),
        ])
          StudentRecord(
            uid: uid,
            studentId: uid,
            fullName: name,
            email: '$uid@gmail.com',
            contactNumber: '123456789',
            college: 'College',
            program: 'BSIT',
            yearLevel: 1,
            status: EnrollmentStatus.verified,
            accountStatusOverride: status,
          ),
      ];
      await tester.pumpWidget(
        const MaterialApp(home: LnuShellScope(child: StudentDirectoryPage())),
      );
      await tester.pumpAndSettle();
      expect(find.byTooltip('Change status'), findsNothing);
      expect(find.byTooltip('Status history'), findsNothing);
      expect(find.text('Account: Active'), findsOneWidget);
      expect(find.text('Account: Graduated'), findsOneWidget);
      await tester.tap(find.text('All accounts'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Graduated').last);
      await tester.pumpAndSettle();
      expect(find.text('Graduated Student'), findsOneWidget);
      expect(find.text('Active Student'), findsNothing);
      await tester.tap(find.text('Reset filters'));
      await tester.pumpAndSettle();
      expect(find.text('Active Student'), findsOneWidget);
    },
  );

  testWidgets('directory search and pagination remain coordinated', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1600, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    setUpDemo() => EnrollmentVerificationDemoData.reset();
    setUpDemo();
    addTearDown(setUpDemo);

    await tester.pumpWidget(
      const MaterialApp(home: LnuShellScope(child: StudentDirectoryPage())),
    );
    expect(find.text('1–5 of 5'), findsOneWidget);
    await tester.tap(find.byType(DropdownButton<int>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('3').last);
    await tester.pumpAndSettle();
    expect(find.text('1–3 of 5'), findsOneWidget);
    await tester.tap(find.byTooltip('Next page'));
    await tester.pumpAndSettle();
    expect(find.text('4–5 of 5'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'Morgan');
    await tester.pumpAndSettle();
    expect(find.text('Morgan Lee'), findsOneWidget);
    expect(find.text('1–1 of 1'), findsOneWidget);
    expect(find.text('Alex Rivera'), findsNothing);
  });

  testWidgets('head confirms a referenced student restriction', (tester) async {
    tester.view.physicalSize = const Size(1600, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final oldAdmin = StudentStatusAdmin.instance;
    final admin = FakeStudentStatusAdmin()..head = true;
    StudentStatusAdmin.instance = admin;
    addTearDown(() {
      StudentStatusAdmin.instance = oldAdmin;
      LiveSession.user = null;
      LiveSession.roster.value = const [];
    });

    LiveSession.user = const AppUser(
      uid: 'g1',
      email: 'g@gmail.com',
      role: 'guidance',
    );
    LiveSession.roster.value = const [
      StudentRecord(
        uid: 'student',
        studentId: 'S1',
        fullName: 'Sample Student',
        email: 's@gmail.com',
        contactNumber: '123456789',
        college: 'College',
        program: 'BSIT',
        yearLevel: 1,
        status: EnrollmentStatus.verified,
      ),
    ];
    await tester.pumpWidget(
      const MaterialApp(home: LnuShellScope(child: StudentDirectoryPage())),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Status history'));
    await tester.pumpAndSettle();
    expect(find.text('No recorded status changes.'), findsOneWidget);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Change status'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(CheckboxListTile));
    await tester.pump();
    await tester.tap(find.text('Continue'));
    await tester.pump();
    expect(find.text('Enter at least 10 characters.'), findsOneWidget);
    expect(
      find.text('Enter a reference of at least 6 characters.'),
      findsOneWidget,
    );
    expect(admin.calls, isEmpty);
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Reason'),
      'Verified official record',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Official verification reference'),
      'REG-2026-001',
    );
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Confirm restriction'), findsOneWidget);
    expect(admin.calls, isEmpty);
    await tester.tap(find.text('Restrict account'));
    await tester.pumpAndSettle();
    expect(admin.calls, [
      'student:inactive:Verified official record:REG-2026-001',
    ]);
    expect(find.text('Student status updated.'), findsOneWidget);
  });

  testWidgets('head restriction form opens on a narrow screen', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final oldAdmin = StudentStatusAdmin.instance;
    StudentStatusAdmin.instance = FakeStudentStatusAdmin()..head = true;
    addTearDown(() {
      StudentStatusAdmin.instance = oldAdmin;
      LiveSession.user = null;
      LiveSession.roster.value = const [];
    });
    LiveSession.user = const AppUser(
      uid: 'g1',
      email: 'g@gmail.com',
      role: 'guidance',
    );
    LiveSession.roster.value = const [
      StudentRecord(
        uid: 'student',
        studentId: 'S1',
        fullName: 'Sample Student',
        email: 's@gmail.com',
        contactNumber: '123456789',
        college: 'College',
        program: 'BSIT',
        yearLevel: 1,
        status: EnrollmentStatus.verified,
      ),
    ];
    await tester.pumpWidget(const MaterialApp(home: StudentDirectoryPage()));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Change status'));
    await tester.tap(find.text('Change status'));
    await tester.pumpAndSettle();
    expect(find.text('Change status: Sample Student'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('head can review student status history and retry errors', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final oldAdmin = StudentStatusAdmin.instance;
    final admin = FakeStudentStatusAdmin()
      ..head = true
      ..historyFails = true
      ..events = [
        StudentStatusAudit(
          actorEmail: 'head@gmail.com',
          actorUid: 'head',
          previousStatus: 'active',
          newStatus: 'graduated',
          reason: 'Official record checked',
          verificationReference: 'REG-123',
          createdAt: DateTime(2026, 1, 1),
          revocationStatus: 'completed',
        ),
      ];
    StudentStatusAdmin.instance = admin;
    addTearDown(() {
      StudentStatusAdmin.instance = oldAdmin;
      LiveSession.user = null;
      LiveSession.roster.value = const [];
    });
    LiveSession.user = const AppUser(
      uid: 'g1',
      email: 'g@gmail.com',
      role: 'guidance',
    );
    LiveSession.roster.value = const [
      StudentRecord(
        uid: 'student',
        studentId: 'S1',
        fullName: 'Sample Student',
        email: 's@gmail.com',
        contactNumber: '123456789',
        college: 'College',
        program: 'BSIT',
        yearLevel: 1,
        status: EnrollmentStatus.verified,
      ),
    ];
    await tester.pumpWidget(const MaterialApp(home: StudentDirectoryPage()));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Status history'));
    await tester.tap(find.text('Status history'));
    await tester.pumpAndSettle();
    expect(find.text('History unavailable.'), findsOneWidget);
    admin.historyFails = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Changed by: head@gmail.com (head)'), findsOneWidget);
    expect(find.text('Active → Graduated'), findsOneWidget);
    expect(find.text('Reason: Official record checked'), findsOneWidget);
    expect(find.text('Verification reference: REG-123'), findsOneWidget);
    expect(find.text('Session revocation: completed'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
