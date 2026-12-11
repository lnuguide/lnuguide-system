import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lnu_guide/core/live/auth_service.dart';
import 'package:lnu_guide/core/live/assessment_draft_repository.dart';
import 'package:lnu_guide/core/live/evaluation_draft_repository.dart';
import 'package:lnu_guide/core/live/form_publication_repository.dart';
import 'package:lnu_guide/core/live/live_session.dart';
import 'package:lnu_guide/core/live/student_repository.dart';
import 'package:lnu_guide/demo/enrollment_verification_data.dart';
import 'package:lnu_guide/features/guidance/presentation/evaluation_drafts_page.dart';

class FakeEvaluationDrafts implements EvaluationDraftRepository {
  final updates = StreamController<List<EvaluationDraft>>.broadcast();
  final List<EvaluationDraft> drafts = [];
  bool failSave = false;

  @override
  Stream<List<EvaluationDraft>> watch() async* {
    yield List.of(drafts);
    yield* updates.stream;
  }

  @override
  Future<void> save(
    EvaluationDraft draft, {
    required String authorEmail,
  }) async {
    if (failSave) throw StateError('offline');
    final saved = EvaluationDraft(
      id: draft.id.isEmpty ? 'one' : draft.id,
      title: draft.title,
      instructor: draft.instructor,
      subject: draft.subject,
      questions: draft.questions,
      archived: draft.archived,
      teacherCode: draft.teacherCode,
      subjectCode: draft.subjectCode,
      department: draft.department,
      assignedDepartment: draft.assignedDepartment,
      structuredQuestions: draft.structuredQuestions,
      eligibleYears: draft.eligibleYears,
    );
    drafts.removeWhere((value) => value.id == saved.id);
    drafts.add(saved);
    updates.add(List.of(drafts));
  }

  @override
  Future<void> setArchived(String id, bool archived) async {
    final item = drafts.singleWhere((draft) => draft.id == id);
    drafts.remove(item);
    drafts.add(
      EvaluationDraft(
        id: item.id,
        title: item.title,
        instructor: item.instructor,
        subject: item.subject,
        questions: item.questions,
        archived: archived,
        teacherCode: item.teacherCode,
        subjectCode: item.subjectCode,
        department: item.department,
        assignedDepartment: item.assignedDepartment,
        structuredQuestions: item.structuredQuestions,
        eligibleYears: item.eligibleYears,
      ),
    );
    updates.add(List.of(drafts));
  }

  @override
  Future<void> delete(String id) async {
    drafts.removeWhere((draft) => draft.id == id);
    updates.add(List.of(drafts));
  }
}

class FakeAssessments implements AssessmentDraftRepository {
  FakeAssessments([this.drafts = const []]);
  final List<AssessmentDraft> drafts;
  final saved = <AssessmentDraft>[];
  @override
  Stream<List<AssessmentDraft>> watch() => Stream.value(drafts);
  @override
  Future<void> save(
    AssessmentDraft draft, {
    required String authorEmail,
  }) async {
    saved.add(draft);
  }

  @override
  Future<void> setArchived(String id, bool archived) async {}
}

class FakePublications implements FormPublicationRepository {
  FakePublications([this.evaluations, this.data = const {}]);
  final FakeEvaluationDrafts? evaluations;
  final Map<String, FormPublication> data;
  final actions = <String>[];
  final countUpdates = StreamController<int>.broadcast();
  final requests = <({String kind, String id, List<int> years, int version})>[];
  @override
  Future<void> updateDeadline({
    required String kind,
    required String draftId,
    required int expectedVersion,
    required DateTime deadline,
  }) async {
    actions.add('$kind:$draftId:deadline:$expectedVersion');
  }

  @override
  Stream<Map<String, FormPublication>> watch() => Stream.value(data);
  @override
  Stream<int> watchSubmissionCount(String formId) async* {
    yield 2;
    yield* countUpdates.stream;
  }

  @override
  Future<void> changeState({
    required String kind,
    required String draftId,
    required int expectedVersion,
    required String action,
  }) async {
    actions.add('$kind:$draftId:$action:$expectedVersion');
    if (kind == 'evaluation' && evaluations != null) {
      await evaluations!.setArchived(draftId, action == 'archive');
    }
  }

  @override
  Future<void> publish({
    required String kind,
    required String draftId,
    required int expectedVersion,
    required List<int> eligibleYears,
    required DateTime deadline,
  }) async {
    requests.add((
      kind: kind,
      id: draftId,
      years: eligibleYears,
      version: expectedVersion,
    ));
  }
}

void main() {
  late FakeEvaluationDrafts fake;
  final original = EvaluationDraftRepository.instance;
  final originalAssessments = AssessmentDraftRepository.instance;
  final originalPublications = FormPublicationRepository.instance;

  setUp(() {
    fake = FakeEvaluationDrafts();
    EvaluationDraftRepository.instance = fake;
    AssessmentDraftRepository.instance = FakeAssessments();
    FormPublicationRepository.instance = FakePublications(fake);
    LiveSession.user = const AppUser(
      uid: 'g',
      email: 'guidance@gmail.com',
      role: 'guidance',
    );
    LiveSession.roster.value = const [
      StudentRecord(
        uid: 's',
        studentId: '123',
        fullName: 'Student',
        email: 's@example.com',
        contactNumber: '1234567',
        college: 'Student College',
        program: 'Program',
        yearLevel: 2,
        status: EnrollmentStatus.verified,
      ),
    ];
  });

  tearDown(() {
    EvaluationDraftRepository.instance = original;
    AssessmentDraftRepository.instance = originalAssessments;
    FormPublicationRepository.instance = originalPublications;
    LiveSession.clear();
    fake.updates.close();
  });

  testWidgets('creates, edits, previews and archives a real draft', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const MaterialApp(home: EvaluationDraftsPage()));
    await tester.pumpAndSettle();
    expect(find.text('No evaluation drafts yet.'), findsOneWidget);
    await tester.tap(find.text('Create Evaluation'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Evaluation title'),
      'Teaching review',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Teacher name'),
      'Instructor',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Teacher code/ID'),
      'T-1',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Subject'),
      'Subject',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Subject code'),
      'S-1',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, "Teacher's department"),
      'Education',
    );
    await tester.ensureVisible(find.text('Assign to Department'));
    await tester.tap(find.text('Assign to Department'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Student College').last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Year 2'));
    await tester.tap(find.text('Year 2'));
    await tester.ensureVisible(find.text('Add question'));
    await tester.tap(find.text('Add question'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Question'),
      'First question',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Choices'),
      'One\nTwo',
    );
    await tester.ensureVisible(find.text('Required'));
    await tester.tap(find.byType(SwitchListTile));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Save draft'));
    await tester.tap(find.text('Save draft'));
    await tester.pumpAndSettle();
    expect(fake.drafts.single.title, 'Teaching review');
    expect(fake.drafts.single.teacherCode, 'T-1');
    expect(fake.drafts.single.subjectCode, 'S-1');
    expect(fake.drafts.single.department, 'Education');
    expect(fake.drafts.single.assignedDepartment, 'Student College');
    expect(fake.drafts.single.eligibleYears, [2]);
    expect(fake.drafts.single.questionDrafts.single.choices, 'One\nTwo');
    expect(fake.drafts.single.questionDrafts.single.required, isTrue);
    expect(find.byTooltip('Actions'), findsOneWidget);
    expect(find.text('Submissions'), findsOneWidget);
    expect(find.text('Date Created'), findsOneWidget);
    expect(find.text('Last Updated'), findsOneWidget);
    await tester.tap(find.byTooltip('Actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Preview as Student'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();
    expect(find.text('First question *'), findsOneWidget);
    expect(find.text('One'), findsOneWidget);
    expect(
      find.text('Preview only · no response will be saved'),
      findsOneWidget,
    );
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'Revised');
    await tester.ensureVisible(find.text('Save draft'));
    await tester.tap(find.text('Save draft'));
    await tester.pumpAndSettle();
    expect(fake.drafts.single.title, 'Revised');
    expect(fake.drafts.single.assignedDepartment, 'Student College');
    await tester.tap(find.byTooltip('Actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Archive'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Archive').last);
    await tester.pumpAndSettle();
    expect(fake.drafts.single.archived, isTrue);
    await tester.tap(find.text('Archived').first);
    await tester.pumpAndSettle();
    expect(find.text('Revised'), findsOneWidget);
    await tester.tap(find.byTooltip('Actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Move to Draft'));
    await tester.pumpAndSettle();
    expect(fake.drafts.single.archived, isFalse);
    expect(find.text('No evaluation forms in this filter.'), findsOneWidget);
  });

  testWidgets('save failures do not report success', (tester) async {
    fake.failSave = true;
    await tester.pumpWidget(
      const MaterialApp(home: EvaluationDraftEditorPage()),
    );
    await tester.enterText(find.byType(TextFormField).first, 'Draft');
    await tester.ensureVisible(find.text('Save draft'));
    await tester.tap(find.text('Save draft'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Could not save the draft. Check your connection and try again.',
      ),
      findsOneWidget,
    );
    expect(fake.drafts, isEmpty);
  });

  testWidgets('legacy questions remain editable as rating questions', (
    tester,
  ) async {
    const legacy = EvaluationDraft(
      id: 'legacy',
      title: 'Legacy',
      instructor: 'Teacher',
      subject: 'Subject',
      questions: 'First question\nSecond question',
      archived: false,
    );
    await tester.pumpWidget(
      const MaterialApp(home: EvaluationDraftEditorPage(draft: legacy)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Rating scale (1–5)'), findsNWidgets(2));
    await tester.ensureVisible(find.text('Save draft'));
    await tester.tap(find.text('Save draft'));
    await tester.pumpAndSettle();
    expect(fake.drafts.single.questions, legacy.questions);
    expect(fake.drafts.single.questionDrafts.map((q) => q.prompt), [
      'First question',
      'Second question',
    ]);
    expect(
      fake.drafts.single.questionDrafts.first.type,
      AssessmentQuestionType.linearScale,
    );
  });

  testWidgets('management provides assessment and evaluation navigation', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      const MaterialApp(home: EvaluationDraftsPage(initialEvaluation: false)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Student Assessments'), findsOneWidget);
    expect(
      find.widgetWithText(FilledButton, 'Student Assessments'),
      findsOneWidget,
    );
    expect(
      find.widgetWithText(OutlinedButton, 'Teacher Evaluations'),
      findsOneWidget,
    );
    expect(find.text('Form Title'), findsOneWidget);
    expect(find.text('Status'), findsOneWidget);
    expect(find.text('Submissions'), findsOneWidget);
    expect(find.text('Actions'), findsOneWidget);
    expect(find.text('Published'), findsOneWidget);
    expect(find.text('Drafts'), findsOneWidget);
    expect(find.text('Archived'), findsOneWidget);
    final create = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Create Assessment'),
    );
    expect(create.onPressed, isNotNull);
    expect(
      tester
          .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Drafts'))
          .onSelected,
      isNotNull,
    );
    expect(find.text('No assessment drafts yet.'), findsOneWidget);
    await tester.tap(find.text('Teacher Evaluations'));
    await tester.pumpAndSettle();
    expect(
      find.widgetWithText(FilledButton, 'Teacher Evaluations'),
      findsOneWidget,
    );
    expect(
      find.widgetWithText(OutlinedButton, 'Student Assessments'),
      findsOneWidget,
    );
    expect(find.text('Create Evaluation'), findsOneWidget);
    expect(find.text('Manage teacher assignments'), findsNothing);
    expect(find.text('Manage categories'), findsNothing);
    await tester.tap(find.text('Student Assessments'));
    await tester.pumpAndSettle();
    expect(find.text('No assessment drafts yet.'), findsOneWidget);
    await tester.tap(find.text('Teacher Evaluations'));
    await tester.pumpAndSettle();
    expect(find.text('No evaluation drafts yet.'), findsOneWidget);
  });

  testWidgets('assessment layout remains usable on a narrow screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      const MaterialApp(home: EvaluationDraftsPage(initialEvaluation: false)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Create Assessment'), findsOneWidget);
    expect(find.text('No assessment drafts yet.'), findsOneWidget);
    await tester.tap(find.text('Teacher Evaluations'));
    await tester.pumpAndSettle();
    expect(find.text('Create Evaluation'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('filters real drafts and keeps mobile actions accessible', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    fake.drafts.addAll(const [
      EvaluationDraft(
        id: 'active',
        title: 'Active evaluation',
        instructor: 'Instructor',
        subject: 'Subject',
        questions: 'Question',
        archived: false,
      ),
      EvaluationDraft(
        id: 'archived',
        title: 'Archived evaluation',
        instructor: '',
        subject: '',
        questions: '',
        archived: true,
      ),
    ]);
    await tester.pumpWidget(const MaterialApp(home: EvaluationDraftsPage()));
    await tester.pumpAndSettle();
    expect(find.text('Active evaluation'), findsOneWidget);
    expect(find.text('Archived evaluation'), findsOneWidget);
    await tester.tap(find.text('Drafts'));
    await tester.pumpAndSettle();
    expect(find.text('Active evaluation'), findsOneWidget);
    expect(find.text('Archived evaluation'), findsNothing);
    expect(find.byTooltip('Actions'), findsOneWidget);
    await tester.tap(find.text('Published'));
    await tester.pumpAndSettle();
    expect(find.text('No evaluation forms in this filter.'), findsOneWidget);
    expect(find.text('Active evaluation'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'publishes assessments and evaluations with their assigned years',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      fake.drafts.add(
        const EvaluationDraft(
          id: 'eval',
          title: 'Evaluation',
          instructor: 'Teacher',
          subject: 'Subject',
          questions: 'Question',
          eligibleYears: [2, 3],
          assignedDepartment: 'Education',
          archived: false,
        ),
      );
      AssessmentDraftRepository.instance = FakeAssessments(const [
        AssessmentDraft(
          id: 'assessment',
          title: 'Assessment',
          description: '',
          instructions: '',
          categoryId: '',
          questions: [],
          archived: false,
        ),
      ]);
      final publications = FakePublications();
      FormPublicationRepository.instance = publications;
      await tester.pumpWidget(
        const MaterialApp(home: EvaluationDraftsPage(initialEvaluation: false)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Assessment actions'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Publish').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Year 1'));
      await tester.tap(find.text('Publish').last);
      await tester.pumpAndSettle();
      expect(publications.requests.first.kind, 'assessment');
      expect(publications.requests.first.years, [2, 3, 4, 5]);
      await tester.tap(find.text('Teacher Evaluations'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Actions'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Publish').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Publish').last);
      await tester.pumpAndSettle();
      expect(publications.requests.last.kind, 'evaluation');
      expect(publications.requests.last.years, [2, 3]);
    },
  );

  testWidgets(
    'extends current assessment and evaluation without republishing',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      fake.drafts.add(
        const EvaluationDraft(
          id: 'eval',
          title: 'Evaluation',
          instructor: 'Teacher',
          subject: 'Subject',
          questions: 'Question',
          archived: false,
        ),
      );
      AssessmentDraftRepository.instance = FakeAssessments(const [
        AssessmentDraft(
          id: 'assessment',
          title: 'Assessment',
          description: '',
          instructions: '',
          categoryId: '',
          questions: [],
          archived: false,
        ),
      ]);
      final publications = FakePublications(null, {
        'a_assessment': const FormPublication(version: 2, published: true),
        'e_eval': const FormPublication(version: 3, published: true),
      });
      FormPublicationRepository.instance = publications;
      addTearDown(publications.countUpdates.close);
      await tester.pumpWidget(
        const MaterialApp(home: EvaluationDraftsPage(initialEvaluation: false)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Assessment actions'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Extend or reopen deadline'));
      await tester.pumpAndSettle();
      expect(find.textContaining(' PHT'), findsOneWidget);
      await tester.tap(find.text('Save deadline'));
      await tester.pumpAndSettle();
      expect(
        publications.actions,
        contains('assessment:assessment:deadline:2'),
      );
      await tester.tap(find.text('Teacher Evaluations'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Actions'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Extend or reopen deadline'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save deadline'));
      await tester.pumpAndSettle();
      expect(publications.actions, contains('evaluation:eval:deadline:3'));
      expect(publications.requests, isEmpty);
    },
  );

  testWidgets(
    'assessment actions show live counts, confirm changes, and duplicate safely',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final assessments = FakeAssessments(const [
        AssessmentDraft(
          id: 'a',
          title: 'Interest',
          description: 'Details',
          instructions: '',
          categoryId: '',
          questions: [],
          archived: false,
        ),
      ]);
      final publications = FakePublications(null, {
        'a_a': const FormPublication(version: 2, published: true),
      });
      AssessmentDraftRepository.instance = assessments;
      FormPublicationRepository.instance = publications;
      addTearDown(publications.countUpdates.close);
      await tester.pumpWidget(
        const MaterialApp(home: EvaluationDraftsPage(initialEvaluation: false)),
      );
      await tester.pumpAndSettle();
      expect(find.text('2'), findsOneWidget);
      publications.countUpdates.add(7);
      await tester.pumpAndSettle();
      expect(find.text('7'), findsOneWidget);
      await tester.tap(find.byTooltip('Assessment actions'));
      await tester.pumpAndSettle();
      for (final label in [
        'View Responses',
        'Edit',
        'Preview as Student',
        'Duplicate',
        'Unpublish',
        'Archive',
        'Move to Draft',
        'Move to Trash',
      ]) {
        expect(find.text(label), findsOneWidget);
      }
      await tester.tap(find.text('Duplicate'));
      await tester.pumpAndSettle();
      expect(assessments.saved.single.id, '');
      expect(assessments.saved.single.title, 'Interest (Copy)');
      expect(assessments.saved.single.description, 'Details');
      await tester.tap(find.byTooltip('Assessment actions'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Unpublish'));
      await tester.pumpAndSettle();
      expect(find.text('Unpublish form?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(publications.actions, isEmpty);
      await tester.tap(find.byTooltip('Assessment actions'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Move to Trash'));
      await tester.pumpAndSettle();
      expect(find.text('Move to Trash?'), findsOneWidget);
      await tester.tap(find.text('Move to Trash').last);
      await tester.pumpAndSettle();
      expect(publications.actions, ['assessment:a:delete:2']);
    },
  );

  testWidgets('Trash offers restore and warns before deleting forever', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    AssessmentDraftRepository.instance = FakeAssessments(const [
      AssessmentDraft(
        id: 'trash',
        title: 'Trash form',
        description: '',
        instructions: '',
        categoryId: '',
        questions: [],
        archived: false,
        deleted: true,
      ),
    ]);
    final publications = FakePublications(null, {
      'a_trash': const FormPublication(version: 1, published: false),
    });
    FormPublicationRepository.instance = publications;
    addTearDown(publications.countUpdates.close);
    await tester.pumpWidget(
      const MaterialApp(home: EvaluationDraftsPage(initialEvaluation: false)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Trash form'), findsNothing);
    await tester.tap(find.text('Trash'));
    await tester.pumpAndSettle();
    expect(find.text('Trash form'), findsOneWidget);
    await tester.tap(find.byTooltip('Assessment actions'));
    await tester.pumpAndSettle();
    expect(find.text('Restore'), findsOneWidget);
    await tester.tap(find.text('Delete Forever'));
    await tester.pumpAndSettle();
    expect(find.text('Permanently delete form?'), findsOneWidget);
    expect(find.textContaining('all student answers'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(publications.actions, isEmpty);
    await tester.tap(find.byTooltip('Assessment actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Restore'));
    await tester.pumpAndSettle();
    expect(publications.actions, ['assessment:trash:restore:1']);
  });
}
