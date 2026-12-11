import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lnu_guide/core/live/auth_service.dart';
import 'package:lnu_guide/core/live/direct_message_repository.dart';
import 'package:lnu_guide/core/live/form_publication_repository.dart';
import 'package:lnu_guide/core/live/guidance_profile_repository.dart';
import 'package:lnu_guide/core/live/live_session.dart';
import 'package:lnu_guide/core/live/student_repository.dart';
import 'package:lnu_guide/demo/enrollment_verification_data.dart';
import 'package:lnu_guide/features/guidance/presentation/guidance_dashboard_page.dart';

import 'live_auth_test.dart'
    show FakeReads, FakePreferences, FakeDirectoryForms;

import 'package:lnu_guide/core/live/notification_read_repository.dart';
import 'package:lnu_guide/core/live/notification_preferences.dart';
import 'package:lnu_guide/core/live/directory_forms_repository.dart';

class _Inbox implements DirectMessageRepository {
  @override
  Stream<List<DirectConversationStatus>> inbox({
    required String uid,
    required bool isGuidance,
  }) => Stream.value(const []);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Profile implements GuidanceProfileRepository {
  @override
  Stream<GuidanceProfile?> watch(String uid) => Stream.value(null);
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Publications implements FormPublicationRepository {
  final updates = <String, StreamController<int>>{
    'a_one': StreamController<int>.broadcast(),
    'e_one': StreamController<int>.broadcast(),
  };
  @override
  Stream<Map<String, FormPublication>> watch() => Stream.value({
    'a_one': const FormPublication(version: 1, published: true),
    'e_one': const FormPublication(version: 2, published: false),
  });
  @override
  Stream<int> watchSubmissionCount(String formId) => updates[formId]!.stream;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('guidance dashboard updates separate live submission totals', (
    tester,
  ) async {
    final oldMessages = DirectMessageRepository.instance;
    final oldPublications = FormPublicationRepository.instance;
    final oldProfile = GuidanceProfileRepository.instance;
    final oldReads = NotificationReadRepository.instance;
    final oldPreferences = NotificationPreferencesRepository.instance;
    final oldDirectory = DirectoryFormsRepository.instance;
    NotificationReadRepository.instance = FakeReads();
    NotificationPreferencesRepository.instance = FakePreferences();
    DirectoryFormsRepository.instance = FakeDirectoryForms();
    final publications = _Publications();
    DirectMessageRepository.instance = _Inbox();
    FormPublicationRepository.instance = publications;
    GuidanceProfileRepository.instance = _Profile();
    LiveSession.user = const AppUser(
      uid: 'g',
      email: 'g@example.com',
      role: 'guidance',
    );
    LiveSession.roster.value = [
      const StudentRecord(
        uid: 's',
        studentId: 'ID',
        fullName: 'Student',
        email: 's@example.com',
        contactNumber: '1234567',
        college: 'College',
        program: 'Program',
        yearLevel: 1,
        status: EnrollmentStatus.pending,
      ),
    ];
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
      for (final controller in publications.updates.values) {
        await controller.close();
      }
      DirectMessageRepository.instance = oldMessages;
      FormPublicationRepository.instance = oldPublications;
      GuidanceProfileRepository.instance = oldProfile;
      NotificationReadRepository.instance = oldReads;
      NotificationPreferencesRepository.instance = oldPreferences;
      DirectoryFormsRepository.instance = oldDirectory;
      LiveSession.user = null;
      LiveSession.roster.value = [];
    });
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const MaterialApp(home: GuidanceDashboardPage()));
    await tester.pumpAndSettle();
    publications.updates['a_one']!.add(3);
    publications.updates['e_one']!.add(4);
    await tester.pumpAndSettle();
    expect(find.text('Unverified students'), findsOneWidget);
    expect(find.text('Assessment submissions'), findsOneWidget);
    expect(find.text('Teacher evaluation submissions'), findsOneWidget);
    expect(find.text('3'), findsWidgets);
    expect(find.text('4'), findsWidgets);
    publications.updates['e_one']!.add(6);
    await tester.pumpAndSettle();
    expect(find.text('6'), findsWidgets);

    for (final width in [320.0, 375.0, 390.0, 430.0]) {
      tester.view.physicalSize = Size(width, 700);
      await tester.pumpAndSettle();
      final titles = [
        'Registered students',
        'Unverified students',
        'Assessment submissions',
        'Teacher evaluation submissions',
        'Unread messages',
        'Published announcements',
        'Emergency Support',
      ];
      expect(
        tester.getTopLeft(find.text(titles[0])).dy,
        tester.getTopLeft(find.text(titles[1])).dy,
      );
      for (final title in titles) {
        final label = find.text(title);
        expect(label, findsOneWidget);
        await tester.ensureVisible(label);
        await tester.pumpAndSettle();
        expect(tester.widget<Text>(label).maxLines, isNull);
      }
      expect(tester.takeException(), isNull, reason: '$width px');
    }
  });
}
