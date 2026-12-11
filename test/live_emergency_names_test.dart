import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lnu_guide/core/live/community_repository.dart';
import 'package:lnu_guide/core/live/live_session.dart';
import 'package:lnu_guide/core/live/student_repository.dart';
import 'package:lnu_guide/demo/enrollment_verification_data.dart';
import 'package:lnu_guide/features/guidance/presentation/emergency_reports_live_page.dart';

void main() {
  testWidgets('support reports show current name and preserve submitted name', (
    tester,
  ) async {
    LiveSession.emergencyReports.value = [
      const EmergencyReport(
        id: 'r',
        studentUid: 's',
        studentName: 'Original Name',
        studentId: 'ID',
        category: 'Other',
        description: 'A report',
        status: 'new',
        followUpNote: '',
        createdAt: null,
      ),
    ];
    StudentRecord student(String name) => StudentRecord(
      uid: 's',
      studentId: 'ID',
      fullName: name,
      email: 's@example.com',
      contactNumber: '',
      college: '',
      program: '',
      yearLevel: 1,
      status: EnrollmentStatus.verified,
    );
    LiveSession.roster.value = [student('Current Name')];
    addTearDown(() {
      LiveSession.roster.value = [];
      LiveSession.emergencyReports.value = [];
    });
    await tester.pumpWidget(
      const MaterialApp(home: EmergencyReportsLivePage()),
    );
    await tester.pumpAndSettle();
    expect(find.text('Current Name'), findsOneWidget);
    await tester.tap(find.text('Current Name'));
    await tester.pumpAndSettle();
    expect(find.text('Name at submission: Original Name'), findsOneWidget);
    LiveSession.roster.value = [student('New Name')];
    await tester.pumpAndSettle();
    expect(find.text('New Name'), findsWidgets);
    expect(find.text('Name at submission: Original Name'), findsOneWidget);
  });
}
