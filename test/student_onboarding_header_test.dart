import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lnu_guide/core/live/auth_service.dart';
import 'package:lnu_guide/core/live/student_repository.dart';
import 'package:lnu_guide/demo/enrollment_verification_data.dart';
import 'package:lnu_guide/features/student/presentation/student_onboarding_page.dart';

void main() {
  const user = AppUser(
    uid: 'student',
    email: 'student@example.com',
    role: 'student',
  );
  for (final width in [320.0, 1440.0]) {
    testWidgets('Student setup retains actions at $width px', (tester) async {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      var signedOut = false;
      await tester.pumpWidget(
        MaterialApp(
          home: StudentOnboardingPage(
            user: user,
            onSignOut: () => signedOut = true,
          ),
        ),
      );
      expect(find.text('Student information'), findsNothing);
      expect(find.text('STEP 1 OF 2 · STUDENT SETUP'), findsOneWidget);
      expect(find.text('Full name'), findsOneWidget);
      await tester.tap(find.text('Sign out'));
      expect(signedOut, isTrue);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Editing keeps its title and back action', (tester) async {
    var cancelled = false;
    await tester.pumpWidget(
      MaterialApp(
        home: StudentOnboardingPage(
          user: user,
          existing: const StudentRecord(
            uid: 'student',
            studentId: '123',
            fullName: 'Sample Student',
            email: 'student@example.com',
            contactNumber: '123456789',
            college: 'Sample College',
            program: 'Sample Program',
            yearLevel: 1,
            status: EnrollmentStatus.rejected,
          ),
          onCancel: () => cancelled = true,
        ),
      ),
    );
    expect(find.text('Edit your information'), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    expect(cancelled, isTrue);
    expect(tester.takeException(), isNull);
  });
}
