import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:lnu_guide/core/live/auth_service.dart';
import 'package:lnu_guide/core/live/live_session.dart';
import 'package:lnu_guide/core/live/student_load.dart';
import 'package:lnu_guide/core/live/student_repository.dart';
import 'package:lnu_guide/demo/enrollment_verification_data.dart';
import 'package:lnu_guide/features/guidance/presentation/enrollment_review_page.dart';
import 'package:lnu_guide/features/student/presentation/enrollment_verification_page.dart';

Uint8List samplePng() =>
    Uint8List.fromList(img.encodePng(img.Image(width: 2, height: 2)));

void main() {
  final originalPicker = EnrollmentVerificationPage.documentPicker;
  setUp(EnrollmentVerificationDemoData.reset);
  tearDown(() {
    EnrollmentVerificationDemoData.reset();
    EnrollmentVerificationPage.documentPicker = originalPicker;
  });

  test('validates document extensions, signatures, and 5 MB limit', () {
    expect(validateStudentLoad('load.png', samplePng()), isNull);
    expect(
      validateStudentLoad('load.pdf', Uint8List.fromList('%PDF-1.4'.codeUnits)),
      isNull,
    );
    expect(
      validateStudentLoad('LOAD.PDF', Uint8List.fromList('%PDF-1.4'.codeUnits)),
      isNull,
    );
    expect(
      validateStudentLoad('load.pdf', Uint8List.fromList('%PDF'.codeUnits)),
      isNotNull,
    );
    final jpg = Uint8List.fromList([0xff, 0xd8, 0xff, 0x00]);
    expect(validateStudentLoad('load.jpg', jpg), isNull);
    expect(validateStudentLoad('load.JPEG', jpg), isNull);
    expect(validateStudentLoad('load.jpg', samplePng()), isNotNull);
    expect(validateStudentLoad('load.exe', samplePng()), isNotNull);
    expect(validateStudentLoad('load.pdf', samplePng()), isNotNull);
    final maximum = Uint8List(studentLoadMaxBytes);
    maximum.setRange(0, 8, samplePng());
    expect(validateStudentLoad('load.png', maximum), isNull);
    expect(
      validateStudentLoad('load.png', Uint8List(studentLoadMaxBytes + 1)),
      isNotNull,
    );
  });

  testWidgets('mismatched PDF selection is rejected with a clear message', (
    tester,
  ) async {
    EnrollmentVerificationPage.documentPicker = () async =>
        (bytes: samplePng(), name: 'load.pdf');
    await tester.pumpWidget(
      const MaterialApp(home: EnrollmentVerificationPage()),
    );
    expect(find.text('PDF, JPG, JPEG or PNG · Maximum 5 MB'), findsOneWidget);
    await tester.ensureVisible(find.text('Choose Student Load'));
    await tester.tap(find.text('Choose Student Load'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'The file contents do not match its format. Choose a valid document.',
      ),
      findsOneWidget,
    );
    expect(find.text('load.pdf'), findsNothing);
  });

  testWidgets('student submits a Student Load', (tester) async {
    EnrollmentVerificationPage.documentPicker = () async =>
        (bytes: samplePng(), name: 'load.png');
    await tester.pumpWidget(
      const MaterialApp(home: EnrollmentVerificationPage()),
    );
    await tester.ensureVisible(find.text('Choose Student Load'));
    await tester.tap(find.text('Choose Student Load'));
    await tester.pumpAndSettle();
    expect(find.text('Replace file'), findsOneWidget);
    expect(find.text('Remove'), findsOneWidget);
    await tester.ensureVisible(find.text('Submit for Verification'));
    await tester.tap(find.text('Submit for Verification'));
    await tester.pumpAndSettle();
    expect(find.text('Pending Verification'), findsOneWidget);
    expect(find.textContaining('Submitted Student Load'), findsOneWidget);
    expect(find.text('Choose Student Load'), findsNothing);
  });

  testWidgets('rejected student can upload a corrected document', (
    tester,
  ) async {
    final id = EnrollmentVerificationDemoData.demoStudentId;
    EnrollmentVerificationDemoData.submit(id, samplePng(), 'load.png');
    EnrollmentVerificationDemoData.reject(id, 'Unreadable', 'Reviewer');
    await tester.pumpWidget(
      const MaterialApp(home: EnrollmentVerificationPage()),
    );
    expect(find.textContaining('Unreadable'), findsOneWidget);
    expect(find.text('Choose Student Load'), findsOneWidget);
    EnrollmentVerificationPage.documentPicker = () async =>
        (bytes: samplePng(), name: 'corrected.png');
    await tester.ensureVisible(find.text('Choose Student Load'));
    await tester.tap(find.text('Choose Student Load'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Submit for Verification'));
    await tester.tap(find.text('Submit for Verification'));
    await tester.pumpAndSettle();
    expect(
      EnrollmentVerificationDemoData.forStudent(id).status,
      EnrollmentStatus.pending,
    );
    expect(
      EnrollmentVerificationDemoData.forStudent(id).loadFileName,
      'corrected.png',
    );
  });

  testWidgets('verification screen fits a narrow mobile viewport', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      const MaterialApp(home: EnrollmentVerificationPage()),
    );
    await tester.ensureVisible(find.text('Choose Student Load'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('page heading is not duplicated in the app bar', (tester) async {
    var signedOut = false;
    await tester.pumpWidget(
      MaterialApp(
        home: EnrollmentVerificationPage(onSignOut: () => signedOut = true),
      ),
    );
    expect(find.text('Enrollment Verification'), findsOneWidget);
    expect(tester.widget<AppBar>(find.byType(AppBar)).title, isNull);
    await tester.tap(find.text('Sign out'));
    expect(signedOut, isTrue);
  });

  testWidgets('preview can be removed or replaced before submission', (
    tester,
  ) async {
    var fileName = 'first.png';
    EnrollmentVerificationPage.documentPicker = () async =>
        (bytes: samplePng(), name: fileName);
    await tester.pumpWidget(
      const MaterialApp(home: EnrollmentVerificationPage()),
    );
    await tester.ensureVisible(find.text('Choose Student Load'));
    await tester.tap(find.text('Choose Student Load'));
    await tester.pumpAndSettle();
    expect(find.text('first.png'), findsOneWidget);
    fileName = 'second.png';
    await tester.ensureVisible(find.text('Replace file'));
    await tester.tap(find.text('Replace file'));
    await tester.pumpAndSettle();
    expect(find.text('second.png'), findsOneWidget);
    expect(find.text('first.png'), findsNothing);
    await tester.ensureVisible(find.text('Remove'));
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();
    expect(find.text('second.png'), findsNothing);
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Submit for Verification'),
          )
          .onPressed,
      isNull,
    );
  });

  testWidgets('guidance must review the document before approving', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final requests = EnrollmentVerificationDemoData.requests.value;
    EnrollmentVerificationDemoData.requests.value = {
      ...requests,
      'DEMO-2026-002': EnrollmentRequest(
        studentId: 'DEMO-2026-002',
        status: EnrollmentStatus.pending,
        loadDocument: samplePng(),
        loadFileName: 'load.png',
      ),
    };
    await tester.pumpWidget(
      const MaterialApp(
        home: EnrollmentReviewPage(initialStudentId: 'DEMO-2026-002'),
      ),
    );
    final approve = find.widgetWithText(FilledButton, 'Approve Verification');
    await tester.ensureVisible(approve);
    expect(tester.widget<FilledButton>(approve).onPressed, isNull);
    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    await tester.tap(approve);
    await tester.pumpAndSettle();
    await tester.tap(
      find.widgetWithText(FilledButton, 'Approve Verification').last,
    );
    await tester.pumpAndSettle();
    expect(
      EnrollmentVerificationDemoData.forStudent('DEMO-2026-002').status,
      EnrollmentStatus.verified,
    );
  });

  testWidgets('guidance cannot approve a legacy request without a load', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: EnrollmentReviewPage(initialStudentId: 'DEMO-2026-002'),
      ),
    );
    final approve = find.widgetWithText(FilledButton, 'Approve Verification');
    await tester.ensureVisible(approve);
    expect(tester.widget<FilledButton>(approve).onPressed, isNull);
    expect(find.textContaining('must upload one'), findsOneWidget);
  });

  testWidgets('request search works with status filters and clears', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: EnrollmentReviewPage()));
    final search = find.widgetWithText(TextField, 'Search requests');
    expect(find.text('Morgan Lee'), findsOneWidget);
    expect(find.text('Casey Lim'), findsOneWidget);
    await tester.enterText(search, '  mOrGaN  ');
    await tester.pump();
    expect(find.text('Morgan Lee'), findsOneWidget);
    expect(find.text('Casey Lim'), findsNothing);
    await tester.enterText(search, '2026-003');
    await tester.pump();
    expect(
      find.textContaining('No verification requests match'),
      findsOneWidget,
    );
    await tester.tap(find.text('Verified'));
    await tester.pump();
    expect(find.text('Jordan Cruz'), findsOneWidget);
    await tester.enterText(search, 'jordan.cruz@');
    await tester.pump();
    expect(find.text('Jordan Cruz'), findsOneWidget);
    await tester.tap(find.byTooltip('Clear search'));
    await tester.pump();
    expect(tester.widget<TextField>(search).controller!.text, isEmpty);
    await tester.tap(find.text('All'));
    await tester.pump();
    expect(find.text('Morgan Lee'), findsOneWidget);
    expect(find.text('Jordan Cruz'), findsOneWidget);
  });

  testWidgets('search updates when live requests change', (tester) async {
    LiveSession.user = const AppUser(
      uid: 'guidance',
      email: 'guidance@example.com',
      role: 'guidance',
    );
    addTearDown(LiveSession.clear);
    const first = StudentRecord(
      uid: 'one',
      studentId: 'ID-ONE',
      fullName: 'First Student',
      email: 'first@example.com',
      contactNumber: '1234567',
      college: 'College',
      program: 'Program',
      yearLevel: 1,
      status: EnrollmentStatus.pending,
    );
    const second = StudentRecord(
      uid: 'two',
      studentId: 'ID-TWO',
      fullName: 'Second Student',
      email: 'second@example.com',
      contactNumber: '1234567',
      college: 'College',
      program: 'Program',
      yearLevel: 1,
      status: EnrollmentStatus.pending,
    );
    LiveSession.roster.value = [first];
    EnrollmentVerificationDemoData.useLive({
      first.studentId: const EnrollmentRequest(
        studentId: 'ID-ONE',
        status: EnrollmentStatus.pending,
      ),
    }, '');
    await tester.pumpWidget(const MaterialApp(home: EnrollmentReviewPage()));
    await tester.enterText(
      find.widgetWithText(TextField, 'Search requests'),
      'second',
    );
    await tester.pump();
    expect(find.text('Second Student'), findsNothing);
    LiveSession.roster.value = [first, second];
    EnrollmentVerificationDemoData.useLive({
      first.studentId: const EnrollmentRequest(
        studentId: 'ID-ONE',
        status: EnrollmentStatus.pending,
      ),
      second.studentId: const EnrollmentRequest(
        studentId: 'ID-TWO',
        status: EnrollmentStatus.pending,
      ),
    }, '');
    await tester.pump();
    expect(find.text('Second Student'), findsOneWidget);
    expect(find.text('First Student'), findsNothing);
  });

  testWidgets('request search fits a narrow mobile viewport', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const MaterialApp(home: EnrollmentReviewPage()));
    await tester.enterText(
      find.widgetWithText(TextField, 'Search requests'),
      'casey',
    );
    await tester.pumpAndSettle();
    expect(find.text('Casey Lim'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
