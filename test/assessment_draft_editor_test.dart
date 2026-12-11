import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lnu_guide/core/live/assessment_draft_repository.dart';
import 'package:lnu_guide/core/live/auth_service.dart';
import 'package:lnu_guide/core/live/guidance_catalog_repository.dart';
import 'package:lnu_guide/core/live/live_session.dart';
import 'package:lnu_guide/features/guidance/presentation/assessment_draft_editor_page.dart';

class FakeAssessmentDrafts implements AssessmentDraftRepository {
  AssessmentDraft? saved;
  bool failSave = false;
  @override
  Stream<List<AssessmentDraft>> watch() => Stream.value([]);
  @override
  Future<void> save(
    AssessmentDraft draft, {
    required String authorEmail,
  }) async {
    if (failSave) throw StateError('offline');
    saved = draft;
  }

  @override
  Future<void> setArchived(String id, bool archived) async {}
}

class FakeCatalog implements GuidanceCatalogRepository {
  @override
  Stream<List<AssessmentCategory>> watchCategories() => Stream.value([
    const AssessmentCategory(id: 'c1', name: 'Career', archived: false),
  ]);
  @override
  Stream<List<TeacherAssignment>> watchTeachers() => Stream.value([]);
  @override
  Future<void> saveCategory(
    AssessmentCategory category, {
    required String authorEmail,
  }) async {}
  @override
  Future<void> saveTeacher(
    TeacherAssignment teacher, {
    required String authorEmail,
  }) async {}
  @override
  Future<void> archiveCategory(String id, bool archived) async {}
  @override
  Future<void> archiveTeacher(String id, bool archived) async {}
}

void main() {
  final original = AssessmentDraftRepository.instance;
  final catalog = GuidanceCatalogRepository.instance;
  late FakeAssessmentDrafts fake;
  setUp(() {
    fake = FakeAssessmentDrafts();
    AssessmentDraftRepository.instance = fake;
    GuidanceCatalogRepository.instance = FakeCatalog();
    LiveSession.user = const AppUser(
      uid: 'g',
      email: 'g@gmail.com',
      role: 'guidance',
    );
  });
  tearDown(() {
    AssessmentDraftRepository.instance = original;
    GuidanceCatalogRepository.instance = catalog;
    LiveSession.clear();
  });

  testWidgets('creates and saves ordered questions without answers', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      const MaterialApp(home: AssessmentDraftEditorPage()),
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Assessment title'),
      'Career assessment',
    );
    expect(find.text('No category'), findsNothing);
    await tester.ensureVisible(find.text('Add question'));
    await tester.tap(find.text('Add question'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Question'),
      'First',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Choices'),
      'One\nTwo',
    );
    await tester.ensureVisible(find.text('Add question'));
    await tester.tap(find.text('Add question'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Question').last,
      'Second',
    );
    await tester.ensureVisible(find.byTooltip('Move question up').last);
    await tester.tap(find.byTooltip('Move question up').last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Preview as Student'));
    await tester.tap(find.text('Preview as Student'));
    await tester.pumpAndSettle();
    expect(
      find.text('Preview only · no response will be saved'),
      findsOneWidget,
    );
    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();
    expect(find.text('Second'), findsOneWidget);
    expect(fake.saved, isNull);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Save draft'));
    await tester.tap(find.text('Save draft'));
    await tester.pumpAndSettle();
    expect(fake.saved?.title, 'Career assessment');
    expect(fake.saved?.categoryId, '');
    expect(fake.saved?.questions.map((q) => q.prompt), ['Second', 'First']);
    expect(fake.saved?.questions.last.choices, 'One\nTwo');
    expect(fake.saved?.questions.last.required, isFalse);
  });

  testWidgets('editing preserves an existing category without showing it', (
    tester,
  ) async {
    const draft = AssessmentDraft(
      id: 'existing',
      title: 'Existing',
      description: '',
      instructions: '',
      categoryId: 'legacy-category',
      questions: [],
      archived: false,
    );
    await tester.pumpWidget(
      const MaterialApp(home: AssessmentDraftEditorPage(draft: draft)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Career'), findsNothing);
    await tester.ensureVisible(find.text('Save draft'));
    await tester.tap(find.text('Save draft'));
    await tester.pumpAndSettle();
    expect(fake.saved?.categoryId, 'legacy-category');
  });

  testWidgets('save errors remain visible', (tester) async {
    fake.failSave = true;
    await tester.pumpWidget(
      const MaterialApp(home: AssessmentDraftEditorPage()),
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Assessment title'),
      'Draft',
    );
    await tester.ensureVisible(find.text('Save draft'));
    await tester.tap(find.text('Save draft'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Could not save the draft. Check your connection and try again.',
      ),
      findsOneWidget,
    );
    expect(fake.saved, isNull);
  });
}
