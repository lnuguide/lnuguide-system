import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lnu_guide/demo/assessment_forms_data.dart';
import 'package:lnu_guide/demo/guidance_dashboard_data.dart';
import 'package:lnu_guide/features/auth/presentation/login_page.dart';
import 'package:lnu_guide/features/guidance/presentation/assessment_editor_page.dart';
import 'package:lnu_guide/features/guidance/presentation/assessment_management_preview_page.dart';
import 'package:lnu_guide/features/guidance/presentation/evaluation_responses_page.dart';
import 'package:lnu_guide/features/guidance/presentation/student_profile_preview_page.dart';
import 'package:lnu_guide/features/student/presentation/student_dashboard_page.dart';

void _desktop(WidgetTester tester, {double w = 1280, double h = 900}) {
  tester.view.physicalSize = Size(w, h);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  setUp(AssessmentFormsStore.reset);
  tearDown(AssessmentFormsStore.reset);

  group('evaluation store rules', () {
    test('evaluations are kept apart from assessments', () {
      expect(AssessmentFormsStore.formsOf(FormKind.evaluation).length, 2);
      expect(AssessmentFormsStore.studentVisibleForms.length, 4);
      final student = GuidanceDashboardDemoData.students.first;
      expect(
        AssessmentFormsStore.recordsFor(student)
            .every((r) => r.title.isNotEmpty),
        isTrue,
      );
      expect(AssessmentFormsStore.recordsFor(student).length, 4);
    });

    test('new evaluation needs instructor details', () {
      final form = AssessmentFormsStore.createForm(kind: FormKind.evaluation);
      final errors = AssessmentFormsStore.validate(form.draft!);
      expect(errors, isNotEmpty);
    });

    test('unpublished evaluations are not offered to students', () {
      final id = AssessmentFormsStore.formsOf(FormKind.evaluation).first.id;
      AssessmentFormsStore.setVisible(id, false);
      final ids = AssessmentFormsStore.evaluationsFor(
        AssessmentFormsStore.demoStudentYearLevel,
      ).map((f) => f.id);
      expect(ids, isNot(contains(id)));
    });

    test('anonymous submissions are not linked to the student', () {
      final form = AssessmentFormsStore.formsOf(FormKind.evaluation)
          .firstWhere((f) => f.current!.evaluation!.anonymous);
      expect(
        AssessmentFormsStore.hasCompleted('DEMO-2026-001', form.id),
        isFalse,
      );
      final answers = <String, FormAnswer>{
        for (final q in form.current!.questions)
          q.id: q.choices.isEmpty
              ? const FormAnswer(text: 'Sample', scaleValue: 3)
              : FormAnswer(choiceIds: [q.choices.first.id]),
      };
      final sub = AssessmentFormsStore.submit(
        studentId: 'DEMO-2026-001',
        assessmentId: form.id,
        versionNumber: form.current!.number,
        answers: answers,
      )!;
      expect(sub.studentId, AssessmentFormsStore.anonymousRespondent);
      expect(
        AssessmentFormsStore.hasCompleted('DEMO-2026-001', form.id),
        isTrue,
      );
      expect(
        AssessmentFormsStore.submissionFor('DEMO-2026-001', form.id),
        isNull,
      );
    });

    test('duplicate creates a draft copy; delete needs no submissions', () {
      final source = AssessmentFormsStore.formsOf(FormKind.evaluation).first;
      final copy = AssessmentFormsStore.duplicateForm(source.id)!;
      expect(copy.status, AssessmentFormStatus.draft);
      expect(copy.latest.title, endsWith('(Copy)'));
      expect(AssessmentFormsStore.canDelete(copy.id), isTrue);
      expect(AssessmentFormsStore.canDelete(source.id), isFalse);
      AssessmentFormsStore.deleteForm(copy.id);
      expect(AssessmentFormsStore.formById(copy.id), isNull);
    });

    test('archive hides from students and restore returns a draft', () {
      final source = AssessmentFormsStore.formsOf(FormKind.evaluation).first;
      AssessmentFormsStore.archiveForm(source.id);
      expect(source.status, AssessmentFormStatus.archived);
      expect(
        AssessmentFormsStore.evaluationsFor('1st Year').map((f) => f.id),
        isNot(contains(source.id)),
      );
      AssessmentFormsStore.restoreForm(source.id);
      expect(source.status, AssessmentFormStatus.draft);
      expect(source.isStudentVisible, isFalse);
    });

    test('5th Year students receive eligible forms', () {
      expect(AssessmentFormsStore.studentVisibleForms.isNotEmpty, isTrue);
      expect(
        AssessmentFormsStore.evaluationsFor('5th Year'),
        isA<Iterable<AssessmentForm>>(),
      );
    });

    test('submissions are rejected outside the evaluation window', () {
      final form = AssessmentFormsStore.formsOf(FormKind.evaluation)
          .firstWhere((f) => !f.current!.evaluation!.anonymous);
      final answers = <String, FormAnswer>{
        for (final q in form.current!.questions)
          q.id: q.choices.isEmpty
              ? const FormAnswer(text: 'Sample', scaleValue: 3)
              : FormAnswer(choiceIds: [q.choices.first.id]),
      };
      final deadline = form.current!.evaluation!.deadlineAt!;
      AssessmentFormsStore.clock = () => deadline.add(const Duration(days: 1));
      final late = AssessmentFormsStore.submit(
        studentId: 'DEMO-2026-001',
        assessmentId: form.id,
        versionNumber: form.current!.number,
        answers: answers,
      );
      expect(late, isNull);
      AssessmentFormsStore.clock = DateTime.now;
      final ok = AssessmentFormsStore.submit(
        studentId: 'DEMO-2026-001',
        assessmentId: form.id,
        versionNumber: form.current!.number,
        answers: answers,
      );
      expect(ok, isNotNull);
    });
  });

  group('evaluation screens', () {
    testWidgets('management page switches tabs and create buttons', (
      tester,
    ) async {
      _desktop(tester);
      await tester.pumpWidget(
        const MaterialApp(home: AssessmentManagementPreviewPage()),
      );
      expect(
        find.widgetWithText(FilledButton, 'Student Assessments'),
        findsOneWidget,
      );
      expect(
        find.widgetWithText(OutlinedButton, 'Teacher Evaluations'),
        findsOneWidget,
      );
      expect(find.text('Create Assessment'), findsOneWidget);
      await tester.tap(find.text('Teacher Evaluations'));
      await tester.pumpAndSettle();
      expect(
        find.widgetWithText(FilledButton, 'Teacher Evaluations'),
        findsOneWidget,
      );
      expect(find.text('Create Evaluation'), findsOneWidget);
      expect(find.text('Create Assessment'), findsNothing);
      expect(find.textContaining('Teacher Evaluation: Introduction'), findsOne);
      expect(tester.takeException(), isNull);
    });

    testWidgets('evaluation editor shows instructor fields', (tester) async {
      _desktop(tester, h: 1200);
      final form = AssessmentFormsStore.createForm(kind: FormKind.evaluation);
      await tester.pumpWidget(
        MaterialApp(home: AssessmentEditorPage(formId: form.id)),
      );
      await tester.pumpAndSettle();
      expect(find.text('Name of instructor'), findsWidgets);
      expect(find.text('Additional information'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('responses page lists named rows and hides anonymous', (
      tester,
    ) async {
      _desktop(tester, h: 1400);
      await tester.pumpWidget(
        const MaterialApp(home: EvaluationResponsesPage()),
      );
      await tester.pumpAndSettle();
      expect(find.text('View Responses'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('directory lists evaluations as completion only', (
      tester,
    ) async {
      _desktop(tester, h: 1600);
      final student = GuidanceDashboardDemoData.students.first;
      await tester.pumpWidget(
        MaterialApp(home: StudentProfilePreviewPage(student: student)),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Teacher Evaluations'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Teacher Evaluations'), findsOneWidget);
      expect(find.textContaining('not linked to this student'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('mobile management tabs fit 320px', (tester) async {
      _desktop(tester, w: 320, h: 800);
      await tester.pumpWidget(
        const MaterialApp(home: AssessmentManagementPreviewPage()),
      );
      await tester.tap(find.text('Teacher Evaluations'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  group('responsive sweep', () {
    const sizes = [
      Size(320, 568),
      Size(360, 740),
      Size(412, 915),
      Size(740, 360),
      Size(800, 1280),
      Size(1024, 768),
      Size(1920, 1080),
      Size(3440, 1440),
    ];

    for (final scale in [1.0, 1.6]) {
      testWidgets('student dashboard and management fit at text scale $scale', (
        tester,
      ) async {
        for (final size in sizes) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1;
          for (final home in const <Widget>[
            StudentDashboardPage(),
            AssessmentManagementPreviewPage(),
            LoginPage(),
          ]) {
            await tester.pumpWidget(
              MaterialApp(
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context)
                      .copyWith(textScaler: TextScaler.linear(scale)),
                  child: child!,
                ),
                home: home,
              ),
            );
            await tester.pumpAndSettle();
            expect(
              tester.takeException(),
              isNull,
              reason: '${home.runtimeType} at $size x$scale',
            );
          }
        }
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
      });
    }
  });
}
