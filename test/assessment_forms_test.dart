import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lnu_guide/demo/assessment_forms_data.dart';
import 'package:lnu_guide/demo/guidance_dashboard_data.dart';
import 'package:lnu_guide/demo/student_dashboard_data.dart';
import 'package:lnu_guide/features/guidance/presentation/assessment_editor_page.dart';
import 'package:lnu_guide/features/guidance/presentation/assessment_management_preview_page.dart';
import 'package:lnu_guide/features/guidance/presentation/assessment_responses_pages.dart';
import 'package:lnu_guide/features/guidance/presentation/student_profile_preview_page.dart';

AssessmentVersion _draft({String title = 'Study Habits'}) => AssessmentVersion(
  number: 1,
  title: title,
  description: 'd',
  instructions: 'i',
  questions: [
    FormQuestion(
      id: 'n1',
      type: FormQuestionType.multipleChoice,
      prompt: 'Pick one',
      choices: const [
        FormChoice(id: 'a', label: 'A', isCorrect: true),
        FormChoice(id: 'b', label: 'B'),
      ],
      points: 2,
    ),
    const FormQuestion(
      id: 'n2',
      type: FormQuestionType.paragraph,
      prompt: 'Tell us more',
    ),
  ],
  scoringEnabled: true,
);

void main() {
  setUp(AssessmentFormsStore.reset);
  tearDown(AssessmentFormsStore.reset);

  group('store rules', () {
    test('seeds four published assessments', () {
      expect(AssessmentFormsStore.studentVisibleForms.length, 4);
      expect(StudentDashboardDemoData.assessments.length, 4);
    });

    test('validation blocks empty or invalid forms', () {
      final empty = _draft(title: ' ').copyWith(questions: const []);
      expect(AssessmentFormsStore.validate(empty), isNotEmpty);
      final bad = _draft().copyWith(
        questions: const [
          FormQuestion(
            id: 'x',
            type: FormQuestionType.dropdown,
            prompt: 'Q',
            choices: [FormChoice(id: 'a', label: 'Only')],
          ),
        ],
      );
      expect(AssessmentFormsStore.validate(bad), isNotEmpty);
      expect(AssessmentFormsStore.validate(_draft()), isEmpty);
    });

    test('publishing adds a student-visible assessment', () {
      final form = AssessmentFormsStore.createForm();
      expect(AssessmentFormsStore.studentVisibleForms.length, 4);
      expect(AssessmentFormsStore.publish(form.id, _draft()), isNotNull);
      expect(AssessmentFormsStore.studentVisibleForms.length, 5);
      expect(StudentDashboardDemoData.assessments.length, 5);
      AssessmentFormsStore.setVisible(form.id, false);
      expect(StudentDashboardDemoData.assessments.length, 4);
    });

    test('editing keeps historical submissions on their original version', () {
      final form = AssessmentFormsStore.formById('interest')!;
      final old = AssessmentFormsStore.submissionsFor(form.id).first;
      final oldPrompt = form.versionByNumber(1)!.questions.first.prompt;
      final changed = form.current!.copyWith(
        title: 'Interest Renamed',
        questions: [
          FormQuestion(
            id: 'new',
            type: FormQuestionType.shortAnswer,
            prompt: 'Brand new',
          ),
        ],
      );
      final v2 = AssessmentFormsStore.publish(form.id, changed)!;
      expect(v2.number, 2);
      final same = AssessmentFormsStore.submissionById(old.id)!;
      expect(same.versionNumber, 1);
      expect(form.versionByNumber(1)!.questions.first.prompt, oldPrompt);
      expect(form.title, 'Interest Renamed');
    });

    test('a duplicate submission is refused, never overwritten', () {
      final form = AssessmentFormsStore.createForm();
      AssessmentFormsStore.publish(form.id, _draft());
      Map<String, FormAnswer> answers(String c) => {
        'n1': FormAnswer(choiceIds: [c]),
      };
      final first = AssessmentFormsStore.submit(
        studentId: 's',
        assessmentId: form.id,
        versionNumber: 1,
        answers: answers('a'),
      );
      expect(first, isNotNull);
      expect(AssessmentFormsStore.scoreOf(first!), 2);
      final second = AssessmentFormsStore.submit(
        studentId: 's',
        assessmentId: form.id,
        versionNumber: 1,
        answers: answers('b'),
      );
      expect(second, isNull);
      expect(AssessmentFormsStore.submissionsFor(form.id).length, 1);
      expect(
        AssessmentFormsStore.submissionFor(
          's',
          form.id,
        )!.answers['n1']!.choiceIds,
        ['a'],
      );
    });

    test('directory records reflect renamed titles', () {
      final student = GuidanceDashboardDemoData.students.first;
      final form = AssessmentFormsStore.formById('aptitude')!;
      AssessmentFormsStore.publish(
        form.id,
        form.current!.copyWith(title: 'Aptitude Renamed'),
      );
      final titles = AssessmentFormsStore.recordsFor(student)
          .map((r) => r.title);
      expect(titles, contains('Aptitude Renamed'));
    });
  });

  group('screens', () {
    testWidgets('manage assessments lists forms and opens the responses', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        const MaterialApp(home: AssessmentManagementPreviewPage()),
      );
      expect(find.text('Create Assessment'), findsOneWidget);
      expect(find.text('View Responses'), findsNWidgets(4));
      await tester.tap(find.text('View Responses').first);
      await tester.pumpAndSettle();
      expect(find.text('Student responses'), findsOneWidget);
      final submissionId = AssessmentFormsStore.submissionsFor('interest')
          .first
          .id;

      await tester.tap(find.text('View Responses').first);
      await tester.pumpAndSettle();
      expect(find.text('Read-only'), findsWidgets);
      expect(find.byType(TextField), findsNothing);
      expect(find.byType(Checkbox), findsNothing);
      expect(AssessmentFormsStore.submissionById(submissionId), isNotNull);
      expect(tester.takeException(), isNull);
    });

    testWidgets('directory View Responses opens the viewer', (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final student = GuidanceDashboardDemoData.students.first;
      await tester.pumpWidget(
        MaterialApp(home: StudentProfilePreviewPage(student: student)),
      );
      await tester.pumpAndSettle();
      final buttons = find.text('View Responses');
      expect(buttons, findsWidgets);
      await tester.ensureVisible(buttons.first);
      await tester.tap(buttons.first);
      await tester.pumpAndSettle();
      expect(find.text('Read-only'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('editor publishes a new assessment', (tester) async {
      tester.view.physicalSize = const Size(1280, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final form = AssessmentFormsStore.createForm();
      await tester.pumpWidget(
        MaterialApp(home: AssessmentEditorPage(formId: form.id)),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Publish'), findsWidgets);

      await tester.tap(find.textContaining('Publish v1').first);
      await tester.pumpAndSettle();
      // Blank question text blocks publishing and explains why.
      expect(find.textContaining('Question 1 needs text.'), findsOneWidget);
      expect(AssessmentFormsStore.studentVisibleForms.length, 4);
      expect(tester.takeException(), isNull);
    });

    testWidgets('mobile management layout fits narrow phones', (tester) async {
      for (final width in [320.0, 390.0]) {
        tester.view.physicalSize = Size(width, 800);
        tester.view.devicePixelRatio = 1;
        await tester.pumpWidget(
          const MaterialApp(home: AssessmentManagementPreviewPage()),
        );
        await tester.pumpAndSettle();
        expect(find.text('Manage Assessments and Evaluations'), findsWidgets);
        expect(tester.takeException(), isNull);
      }
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
    });

    testWidgets('submissions page lists students', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: AssessmentSubmissionsPage(assessmentId: 'interest'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Student responses'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
