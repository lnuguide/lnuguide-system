import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lnu_guide/core/live/form_response_api.dart';
import 'package:lnu_guide/core/live/published_form_repository.dart';
import 'package:lnu_guide/features/student/presentation/student_form_wizard.dart';

class _Api extends FormResponseApi {
  final calls = <({bool submit, Map<String, FormResponseAnswer> answers})>[];
  bool fail = false;
  @override
  Future<FormResponseResult> save({
    required String formId,
    required int versionNumber,
    required Map<String, FormResponseAnswer> answers,
    required bool submit,
  }) async {
    calls.add((submit: submit, answers: Map.of(answers)));
    if (fail) throw const FormResponseException('Offline');
    return FormResponseResult(
      submitted: submit,
      answeredCount: answers.length,
      questionCount: 6,
      score: null,
      maxScore: null,
    );
  }
}

class _DelayedApi extends FormResponseApi {
  final first = Completer<void>();
  final calls = <({bool submit, Map<String, FormResponseAnswer> answers})>[];
  @override
  Future<FormResponseResult> save({
    required String formId,
    required int versionNumber,
    required Map<String, FormResponseAnswer> answers,
    required bool submit,
  }) async {
    calls.add((submit: submit, answers: Map.of(answers)));
    if (calls.length == 1) await first.future;
    return FormResponseResult(
      submitted: submit,
      answeredCount: answers.length,
      questionCount: 6,
      score: null,
      maxScore: null,
    );
  }
}

PublishedForm _form() => PublishedForm(
  id: 'form',
  version: 1,
  kind: PublishedFormKind.evaluation,
  title: 'Teacher evaluation',
  description: 'Introduction',
  instructions: 'Please answer',
  eligibleYears: const [1],
  startAt: DateTime(2025),
  deadlineAt: DateTime(2027),
  sections: [
    for (final type in PublishedQuestionType.values)
      PublishedSection(
        id: type.name,
        title: 'Part ${type.name}',
        description: '',
        branches: const [],
      ),
  ],
  questions: [
    for (final type in PublishedQuestionType.values)
      PublishedQuestion(
        id: type.name,
        sectionId: type.name,
        prompt: 'Question ${type.name}',
        type: type,
        required: true,
        choices: const [
          PublishedChoice(id: 'a', label: 'Alpha'),
          PublishedChoice(id: 'b', label: 'Beta'),
        ],
        scaleMin: 1,
        scaleMax: 5,
      ),
  ],
);

void main() {
  testWidgets(
    'closed wizard retains answers and allows continuing after extension',
    (tester) async {
      final old = FormResponseApi.instance;
      final api = _Api();
      FormResponseApi.instance = api;
      addTearDown(() => FormResponseApi.instance = old);
      final base = _form();
      PublishedForm withDeadline(DateTime deadline) => PublishedForm(
        id: base.id,
        version: base.version,
        kind: base.kind,
        title: base.title,
        description: base.description,
        instructions: base.instructions,
        eligibleYears: base.eligibleYears,
        startAt: base.startAt,
        deadlineAt: deadline,
        questions: base.questions,
        sections: base.sections,
      );
      Future<void> show(PublishedForm form) => tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: StudentFormWizard(form: form)),
        ),
      );
      await show(withDeadline(DateTime.now().add(const Duration(days: 1))));
      await tester.tap(find.text('Start'));
      await tester.pump();
      await tester.tap(find.text('Alpha'));
      await tester.pump(const Duration(seconds: 1));
      await show(
        withDeadline(DateTime.now().subtract(const Duration(seconds: 1))),
      );
      expect(
        find.text('Submission Closed – Deadline has passed'),
        findsOneWidget,
      );
      expect(find.text('Alpha'), findsOneWidget);
      expect(find.text('Next'), findsNothing);
      await show(withDeadline(DateTime.now().add(const Duration(days: 1))));
      expect(find.text('Next'), findsOneWidget);
      expect(find.text('Alpha'), findsOneWidget);
      expect(api.calls.where((call) => call.submit), isEmpty);
    },
  );

  testWidgets(
    'validates, saves every answer type, reviews, edits and submits',
    (tester) async {
      final old = FormResponseApi.instance;
      final api = _Api();
      FormResponseApi.instance = api;
      addTearDown(() => FormResponseApi.instance = old);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: StudentFormWizard(form: _form())),
        ),
      );
      expect(find.text('Introduction'), findsOneWidget);
      expect(find.text('Please answer'), findsOneWidget);
      await tester.tap(find.text('Start'));
      await tester.pump();
      expect(find.text('Section 1 of 6'), findsOneWidget);
      await tester.tap(find.text('Next'));
      await tester.pump();
      expect(
        find.text('Please answer the required question.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Alpha'));
      await tester.tap(find.text('Next'));
      await tester.pump();
      await tester.tap(find.text('Alpha'));
      await tester.tap(find.text('Beta'));
      await tester.tap(find.text('Next'));
      await tester.pump();
      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Beta').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Next'));
      await tester.pump();
      await tester.enterText(find.byType(TextField), 'Short reply');
      await tester.tap(find.text('Next'));
      await tester.pump();
      await tester.enterText(find.byType(TextField), 'Long reply');
      await tester.tap(find.text('Next'));
      await tester.pump();
      await tester.tap(find.text('4'));
      await tester.tap(find.text('Review answers'));
      await tester.pump(const Duration(milliseconds: 800));
      await tester.pumpAndSettle();
      expect(find.text('Review answers'), findsOneWidget);
      expect(find.text('Short reply'), findsOneWidget);
      expect(api.calls.last.submit, isFalse);
      expect(api.calls.last.answers.length, 6);
      expect(
        (api.calls.last.answers['checkboxes'] as ChoiceResponseAnswer)
            .choiceIds,
        ['a', 'b'],
      );
      await tester.ensureVisible(find.text('Submit'));
      await tester.tap(find.text('Submit'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Submit').last);
      await tester.pumpAndSettle();
      expect(api.calls.last.submit, isTrue);
      expect(find.text('Response submitted'), findsOneWidget);
      expect(find.text('Submit'), findsNothing);
    },
  );

  testWidgets(
    'restores a draft, reports failures and retries without submitting',
    (tester) async {
      final old = FormResponseApi.instance;
      final api = _Api()..fail = true;
      FormResponseApi.instance = api;
      addTearDown(() => FormResponseApi.instance = old);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StudentFormWizard(
              form: _form(),
              saved: SavedFormResponse(
                submitted: false,
                answers: {
                  'multipleChoice': ChoiceResponseAnswer(['a']),
                },
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Continue'));
      await tester.pump();
      expect(
        tester
            .widget<RadioGroup<String>>(find.byType(RadioGroup<String>))
            .groupValue,
        'a',
      );
      await tester.tap(find.text('Beta'));
      await tester.pump(const Duration(milliseconds: 800));
      await tester.pump();
      expect(find.textContaining('Offline'), findsOneWidget);
      api.fail = false;
      await tester.tap(find.text('Retry saving'));
      await tester.pumpAndSettle();
      expect(find.text('Draft saved'), findsOneWidget);
      expect(api.calls.every((call) => !call.submit), isTrue);
    },
  );

  testWidgets('preview never saves', (tester) async {
    final old = FormResponseApi.instance;
    final api = _Api();
    FormResponseApi.instance = api;
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      FormResponseApi.instance = old;
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    final form = _form();
    final preview = PublishedForm(
      id: form.id,
      version: form.version,
      kind: form.kind,
      title: form.title,
      description: form.description,
      instructions: form.instructions,
      eligibleYears: form.eligibleYears,
      startAt: form.startAt,
      deadlineAt: form.deadlineAt,
      questions: [form.questions.first],
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: StudentFormWizard(form: preview, preview: true)),
      ),
    );
    await tester.tap(find.text('Start'));
    await tester.pump();
    await tester.tap(find.text('Alpha'));
    await tester.pump(const Duration(seconds: 1));
    expect(api.calls, isEmpty);
    expect(find.textContaining('Preview only'), findsOneWidget);
    await tester.tap(find.text('Review answers'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Submit'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Submit').last);
    await tester.pumpAndSettle();
    expect(find.text('Preview complete'), findsOneWidget);
    expect(api.calls, isEmpty);
  });

  testWidgets('serializes newer edits after an in-flight autosave', (
    tester,
  ) async {
    final old = FormResponseApi.instance;
    final api = _DelayedApi();
    FormResponseApi.instance = api;
    addTearDown(() => FormResponseApi.instance = old);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: StudentFormWizard(form: _form())),
      ),
    );
    await tester.tap(find.text('Start'));
    await tester.pump();
    await tester.tap(find.text('Alpha'));
    await tester.pump(const Duration(milliseconds: 800));
    expect(api.calls.length, 1);
    await tester.tap(find.text('Beta'));
    await tester.pump(const Duration(milliseconds: 800));
    expect(api.calls.length, 1);
    api.first.complete();
    await tester.pumpAndSettle();
    expect(api.calls.length, 2);
    expect(
      (api.calls.last.answers['multipleChoice'] as ChoiceResponseAnswer)
          .choiceIds,
      ['b'],
    );
    expect(find.text('Draft saved'), findsOneWidget);
  });

  testWidgets('branching skips a section and its required questions', (
    tester,
  ) async {
    PublishedQuestion q(String id, String section, {bool required = true}) =>
        PublishedQuestion(
          id: id,
          sectionId: section,
          prompt: 'Prompt $id',
          type: PublishedQuestionType.multipleChoice,
          required: required,
          choices: [
            PublishedChoice(id: 'c1', label: 'Yes $id'),
            PublishedChoice(id: 'c2', label: 'No $id'),
          ],
        );
    final form = PublishedForm(
      id: 'branch',
      version: 1,
      kind: PublishedFormKind.assessment,
      title: 'Branching',
      description: '',
      instructions: '',
      eligibleYears: const [],
      startAt: DateTime(2025),
      deadlineAt: DateTime(2027),
      sections: const [
        PublishedSection(
          id: 's1',
          title: 'First',
          description: '',
          branches: [
            PublishedBranch(questionId: 'q1', choiceId: 'c2', goTo: 's3'),
          ],
        ),
        PublishedSection(id: 's2', title: 'Skipped', description: ''),
        PublishedSection(id: 's3', title: 'Last', description: ''),
      ],
      questions: [q('q1', 's1'), q('q2', 's2'), q('q3', 's3')],
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: StudentFormWizard(form: form, preview: true)),
      ),
    );
    await tester.tap(find.text('Start'));
    await tester.pump();
    expect(find.text('Section 1 of 3'), findsOneWidget);
    await tester.tap(find.text('No q1'));
    await tester.pump();
    await tester.tap(find.text('Next'));
    await tester.pump();
    expect(find.textContaining('Prompt q3'), findsOneWidget);
    expect(find.textContaining('Prompt q2'), findsNothing);
    expect(find.text('Section 2 of 2'), findsOneWidget);
  });

  testWidgets(
    'prevents leaving with a failed save unless explicitly confirmed',
    (tester) async {
      final old = FormResponseApi.instance;
      final api = _Api()..fail = true;
      FormResponseApi.instance = api;
      addTearDown(() => FormResponseApi.instance = old);
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => Scaffold(
                      appBar: AppBar(title: const Text('Form')),
                      body: StudentFormWizard(form: _form()),
                    ),
                  ),
                ),
                child: const Text('Open form'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open form'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Start'));
      await tester.pump();
      await tester.tap(find.text('Alpha'));
      await tester.pump(const Duration(milliseconds: 800));
      await tester.pump();
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Draft not saved'), findsOneWidget);
      await tester.tap(find.text('Stay'));
      await tester.pumpAndSettle();
      api.fail = false;
      await tester.tap(find.text('Retry saving'));
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Open form'), findsOneWidget);
    },
  );
}
