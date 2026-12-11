import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lnu_guide/app.dart';
import 'package:lnu_guide/features/student/presentation/enrollment_verification_page.dart';
import 'package:lnu_guide/features/student/presentation/student_dashboard_page.dart';
import 'package:lnu_guide/shared/widgets/lnu_shell_scope.dart';

void main() {
  testWidgets('phone enrollment page has no bell and no second title bar', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const LnuGuideApp(
        home: LnuShellScope(child: EnrollmentVerificationPage()),
      ),
    );
    await tester.pumpAndSettle();

    // The shell bar carries the page title, so the page adds no second bar and
    // no notification bell.
    expect(find.byType(AppBar), findsNothing);
    expect(find.byTooltip('Announcements and notifications'), findsNothing);
    expect(find.byTooltip('Notifications'), findsNothing);
    expect(find.text('Verification status'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('phone inbox has no back arrow and no second title bar', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const LnuGuideApp(home: StudentDashboardPage()));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Direct Messaging'));
    await tester.pumpAndSettle();

    expect(find.text('Inbox'), findsOneWidget);
    expect(find.text('Search'), findsOneWidget);
    expect(find.text('Search conversations'), findsNothing);
    expect(find.byTooltip('Back to dashboard'), findsNothing);
    expect(find.byType(AppBar), findsNothing);

    await tester.tap(find.text('Guidance Office'));
    await tester.pumpAndSettle();
    // Only an open conversation offers a way back to the list.
    expect(find.byTooltip('Back to conversations'), findsOneWidget);
    await tester.tap(find.byTooltip('Back to conversations'));
    await tester.pumpAndSettle();
    expect(find.text('Inbox'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
