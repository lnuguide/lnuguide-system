import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lnu_guide/core/live/auth_service.dart';
import 'package:lnu_guide/core/live/form_response_api.dart';
import 'package:lnu_guide/core/live/live_session.dart';
import 'package:lnu_guide/core/live/published_form_repository.dart';
import 'package:lnu_guide/core/live/student_repository.dart';
import 'package:lnu_guide/demo/enrollment_verification_data.dart';
import 'package:lnu_guide/features/student/presentation/web/live_student_web_dashboard.dart';

class _Forms extends PublishedFormRepository {
  final forms = <PublishedFormKind, StreamController<List<PublishedForm>>>{
    for (final kind in PublishedFormKind.values)
      kind: StreamController.broadcast(),
  };
  final responses = <String, StreamController<SavedFormResponse?>>{};
  final queries = <int>[];
  @override
  Stream<List<PublishedForm>> watchPublished({
    required PublishedFormKind kind,
    required int yearLevel,
    required String department,
  }) {
    queries.add(yearLevel);
    return forms[kind]!.stream;
  }

  @override
  Stream<SavedFormResponse?> watchOwnResponse({
    required String formId,
    required int version,
    required String uid,
  }) {
    expect(uid, 'student');
    return (responses['$formId-$version'] ??= StreamController.broadcast())
        .stream;
  }
}

PublishedForm _form(
  String id,
  PublishedFormKind kind, {
  int version = 1,
  bool closed = false,
}) => PublishedForm(
  id: id,
  version: version,
  kind: kind,
  title: id,
  description: '',
  instructions: '',
  eligibleYears: const [3],
  startAt: DateTime.now().subtract(const Duration(days: 3)),
  deadlineAt: DateTime.now().add(Duration(days: closed ? -1 : 3)),
  questions: const [
    PublishedQuestion(
      id: 'q',
      prompt: 'Question',
      type: PublishedQuestionType.shortAnswer,
      required: true,
      choices: [],
    ),
  ],
);

void main() {
  testWidgets(
    'phone dashboard shows live progress and expandable assignments',
    (tester) async {
      final old = PublishedFormRepository.instance;
      final repo = _Forms();
      PublishedFormRepository.instance = repo;
      LiveSession.user = const AppUser(
        uid: 'student',
        email: 's@example.com',
        role: 'student',
      );
      const student = StudentRecord(
        uid: 'student',
        studentId: 'ID',
        fullName: 'Taylor Student',
        email: 's@example.com',
        contactNumber: '',
        college: 'College of Information and Computing Studies',
        program: 'Bachelor of Science in Information Technology',
        yearLevel: 3,
        status: EnrollmentStatus.verified,
      );
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox());
        for (final controller in repo.forms.values) {
          await controller.close();
        }
        for (final controller in repo.responses.values) {
          await controller.close();
        }
        PublishedFormRepository.instance = old;
        LiveSession.user = null;
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: LiveStudentWebDashboard(student: student, mobile: true),
          ),
        ),
      );
      repo.forms[PublishedFormKind.assessment]!.add([
        _form('Assigned form', PublishedFormKind.assessment),
      ]);
      repo.forms[PublishedFormKind.evaluation]!.add([]);
      await tester.pump();
      repo.responses['Assigned form-1']!.add(null);
      await tester.pumpAndSettle();
      expect(find.text('Welcome back, Taylor'), findsOneWidget);
      expect(find.text("Today's Next Step"), findsOneWidget);
      expect(find.text('Student Assessments Progress'), findsOneWidget);
      expect(find.text('Teacher Evaluations Progress'), findsOneWidget);
      expect(find.text('0 of 1 completed'), findsOneWidget);
      expect(
        find.text('No evaluations are assigned to you yet.'),
        findsOneWidget,
      );
      await tester.ensureVisible(find.text('Assessments'));
      await tester.tap(find.text('Assessments'));
      await tester.pumpAndSettle();
      expect(find.text('Assigned form'), findsNWidgets(2));
      repo.responses['Assigned form-1']!.add(
        const SavedFormResponse(submitted: true, answers: {}),
      );
      await tester.pumpAndSettle();
      expect(find.text('1 of 1 completed'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'dashboard uses assigned form response states and updates in real time',
    (tester) async {
      final old = PublishedFormRepository.instance;
      final repo = _Forms();
      PublishedFormRepository.instance = repo;
      LiveSession.user = const AppUser(
        uid: 'student',
        email: 's@example.com',
        role: 'student',
      );
      const student = StudentRecord(
        uid: 'student',
        studentId: 'ID',
        fullName: 'Taylor Student',
        email: 's@example.com',
        contactNumber: '',
        college: '',
        program: 'Computer Science',
        yearLevel: 3,
        status: EnrollmentStatus.verified,
      );
      tester.view.physicalSize = const Size(1400, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox());
        for (final controller in repo.forms.values) {
          await controller.close();
        }
        for (final controller in repo.responses.values) {
          await controller.close();
        }
        PublishedFormRepository.instance = old;
        LiveSession.user = null;
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: LiveStudentWebDashboard(student: student)),
        ),
      );
      repo.forms[PublishedFormKind.assessment]!.add([
        _form('Completed form', PublishedFormKind.assessment),
        _form('Draft form', PublishedFormKind.assessment),
        _form('New form', PublishedFormKind.assessment),
      ]);
      repo.forms[PublishedFormKind.evaluation]!.add([
        _form('Teacher form', PublishedFormKind.evaluation),
      ]);
      await tester.pump();
      expect(find.text('Loading assessment progress…'), findsOneWidget);
      expect(find.text('Loading evaluation progress…'), findsOneWidget);
      repo.responses['Completed form-1']!.add(
        const SavedFormResponse(submitted: true, answers: {}),
      );
      repo.responses['Draft form-1']!.add(
        SavedFormResponse(
          submitted: false,
          answers: {'q': const TextResponseAnswer('Draft')},
        ),
      );
      repo.responses['New form-1']!.add(null);
      repo.responses['Teacher form-1']!.add(null);
      await tester.pumpAndSettle();
      expect(repo.queries, [3, 3]);
      expect(find.text('Welcome back, Taylor Student'), findsOneWidget);
      expect(find.text('1 of 3 completed'), findsOneWidget);
      expect(find.text('Draft form'), findsNWidgets(2));
      expect(find.text('Teacher Evaluations'), findsOneWidget);
      expect(find.text('Student Assessments Progress'), findsOneWidget);
      expect(find.text('Teacher Evaluations Progress'), findsOneWidget);
      expect(find.text('0 of 1 completed'), findsOneWidget);
      final bars = tester
          .widgetList<LinearProgressIndicator>(
            find.byType(LinearProgressIndicator),
          )
          .toList();
      expect(bars, hasLength(2));
      expect(bars.first.value, closeTo(1 / 3, .001));
      expect(bars.last.value, 0);
      repo.responses['Draft form-1']!.add(
        const SavedFormResponse(submitted: true, answers: {}),
      );
      await tester.pumpAndSettle();
      expect(find.text('2 of 3 completed'), findsOneWidget);
      expect(find.text('New form'), findsNWidgets(2));
    },
  );

  testWidgets('dashboard handles closed forms and unavailable status', (
    tester,
  ) async {
    final old = PublishedFormRepository.instance;
    final repo = _Forms();
    PublishedFormRepository.instance = repo;
    LiveSession.user = const AppUser(
      uid: 'student',
      email: 's@example.com',
      role: 'student',
    );
    const student = StudentRecord(
      uid: 'student',
      studentId: 'ID',
      fullName: 'Taylor Student',
      email: 's@example.com',
      contactNumber: '',
      college: '',
      program: 'Computer Science',
      yearLevel: 3,
      status: EnrollmentStatus.verified,
    );
    tester.view.physicalSize = const Size(600, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
      for (final controller in repo.forms.values) {
        await controller.close();
      }
      for (final controller in repo.responses.values) {
        await controller.close();
      }
      PublishedFormRepository.instance = old;
      LiveSession.user = null;
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: LiveStudentWebDashboard(student: student)),
      ),
    );
    repo.forms[PublishedFormKind.assessment]!.add([
      _form('Closed form', PublishedFormKind.assessment, closed: true),
    ]);
    repo.forms[PublishedFormKind.evaluation]!.add([]);
    await tester.pump();
    repo.responses['Closed form-1']!.add(null);
    await tester.pumpAndSettle();
    expect(
      find.text(
        'No open assessments or evaluations need your attention right now.',
      ),
      findsOneWidget,
    );
    expect(
      find.text('Submission Closed – Deadline has passed'),
      findsOneWidget,
    );
    expect(
      find.text('No evaluations are assigned to you yet.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    repo.responses['Closed form-1']!.addError(StateError('offline'));
    await tester.pumpAndSettle();
    expect(find.text('Status unavailable'), findsOneWidget);
    expect(
      find.text(
        'Could not load assessment progress. Reopen the dashboard to retry.',
      ),
      findsOneWidget,
    );
    expect(find.text('0 of 1 completed'), findsNothing);
  });
}
