import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lnu_guide/core/live/auth_service.dart';
import 'package:lnu_guide/core/live/community_repository.dart';
import 'package:lnu_guide/core/live/live_session.dart';
import 'package:lnu_guide/demo/communication_demo_data.dart';
import 'package:lnu_guide/features/communications/presentation/guidance_announcements_page.dart';
import 'package:lnu_guide/features/guidance/presentation/emergency_reports_live_page.dart';

class _Reports implements EmergencyReportRepository {
  String? savedPriority;
  @override
  Future<void> update({
    required String id,
    required String status,
    required String followUpNote,
    required String reviewerEmail,
    String? priority,
  }) async {
    savedPriority = priority;
  }

  @override
  Future<void> delete(String id) async {}
  @override
  Future<void> submit({
    required String uid,
    required String studentName,
    required String studentId,
    required String category,
    required String description,
  }) async {}
  @override
  Stream<List<EmergencyReport>> watchAll() => Stream.value([]);
  @override
  Stream<List<EmergencyReport>> watchOwn(String uid) => Stream.value([]);
}

void main() {
  testWidgets('announcements can be searched and archived locally in demo', (
    tester,
  ) async {
    addTearDown(AnnouncementStore.reset);
    await tester.pumpWidget(
      const MaterialApp(home: GuidanceAnnouncementsPage()),
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Search announcements'),
      'wellbeing',
    );
    await tester.pumpAndSettle();
    expect(find.text('Wellbeing check-in reminder'), findsOneWidget);
    expect(find.text('Welcome to the guidance hub'), findsNothing);
    await tester.tap(find.byTooltip('Archive announcement'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Archive').last);
    await tester.pumpAndSettle();
    expect(
      AnnouncementStore.all.singleWhere((a) => a.id == 'wellbeing').archived,
      isTrue,
    );
    expect(
      AnnouncementStore.publishedFor('1st Year')
          .any((a) => a.id == 'wellbeing'),
      isFalse,
    );
    expect(find.text('Archived'), findsWidgets);
  });

  testWidgets('guidance can set priority and search real report entries', (
    tester,
  ) async {
    final old = EmergencyReportRepository.instance;
    final fake = _Reports();
    EmergencyReportRepository.instance = fake;
    LiveSession.user = const AppUser(
      uid: 'g',
      email: 'g@example.com',
      role: 'guidance',
    );
    LiveSession.emergencyReports.value = const [
      EmergencyReport(
        id: 'r',
        studentUid: 's',
        studentName: 'Student One',
        studentId: 'ID1',
        category: 'Other',
        description: 'A report',
        status: 'new',
        followUpNote: '',
        createdAt: null,
      ),
    ];
    addTearDown(() {
      EmergencyReportRepository.instance = old;
      LiveSession.clear();
    });
    await tester.pumpWidget(
      const MaterialApp(home: EmergencyReportsLivePage()),
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Search reports'),
      'ID1',
    );
    await tester.pumpAndSettle();
    expect(find.text('Priority not recorded'), findsOneWidget);
    await tester.tap(find.text('View details'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.widgetWithText(DropdownButtonFormField<String>, 'Priority').last,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Urgent').last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Save follow-up'));
    await tester.tap(find.text('Save follow-up'));
    await tester.pumpAndSettle();
    expect(fake.savedPriority, 'urgent');
  });
}
