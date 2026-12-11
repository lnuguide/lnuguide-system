import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lnu_guide/core/live/assessment_draft_repository.dart';
import 'package:lnu_guide/core/live/evaluation_draft_repository.dart';
import 'package:lnu_guide/core/live/form_publication_repository.dart';
import 'package:lnu_guide/core/live/live_session.dart';
import 'package:lnu_guide/core/theme/app_theme.dart';
import 'package:lnu_guide/features/communications/presentation/guidance_announcements_page.dart';
import 'package:lnu_guide/features/guidance/presentation/assessment_management_preview_page.dart';
import 'package:lnu_guide/features/guidance/presentation/emergency_reports_preview_page.dart';
import 'package:lnu_guide/features/guidance/presentation/evaluation_management_layout.dart';
import 'package:lnu_guide/features/guidance/presentation/guidance_page_banner.dart';
import 'package:lnu_guide/features/guidance/presentation/guidance_dashboard_page.dart';
import 'package:lnu_guide/features/guidance/presentation/student_directory_page.dart';
import 'package:lnu_guide/shared/widgets/lnu_shell_scope.dart';

void main() {
  testWidgets('Guidance dashboard fits tablet width', (tester) async {
    LiveSession.clear();
    addTearDown(LiveSession.clear);
    tester.view.physicalSize = const Size(600, 960);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.light, home: const GuidanceDashboardPage()),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('Live assessment table retains status and actions', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final oldRepository = FormPublicationRepository.instance;
    FormPublicationRepository.instance = _Counts();
    addTearDown(() => FormPublicationRepository.instance = oldRepository);
    final actions = <String>[];
    const draft = AssessmentDraft(
      id: 'one',
      title: 'Sample assessment',
      description: '',
      instructions: '',
      categoryId: '',
      questions: [],
      archived: false,
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: LnuShellScope(
          child: Scaffold(
            body: SingleChildScrollView(
              child: EvaluationManagementLayout(
                initialEvaluation: false,
                drafts: Stream<List<EvaluationDraft>>.value([]),
                assessments: Stream.value([draft]),
                publications: Stream.value({
                  'a_one': const FormPublication(version: 1, published: true),
                }),
                onCreate: () {},
                onEdit: (_) {},
                onPreview: (_) {},
                onAction: (_, _, _) {},
                onCreateAssessment: () {},
                onEditAssessment: (_) => actions.add('edit'),
                onAssessmentAction: (_, action, _) => actions.add(action),
                onPreviewAssessment: (_) {},
                onDuplicateAssessment: (_) {},
                onDuplicateEvaluation: (_) {},
                onPublishEvaluation: (_, _) {},
                onPublishAssessment: (_, _) {},
                onViewResults: (id, _) => actions.add(id),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Sample assessment'), findsOneWidget);
    expect(find.text('Published'), findsWidgets);
    expect(find.text('7'), findsOneWidget);
    await tester.tap(find.byTooltip('Assessment actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('View Responses'));
    await tester.pumpAndSettle();
    expect(actions, ['a_one']);
    expect(tester.takeException(), isNull);
  });

  for (final width in [320.0, 375.0, 390.0, 430.0, 1440.0]) {
    testWidgets('Guidance pages render and retain actions at $width px', (
      tester,
    ) async {
      LiveSession.clear();
      addTearDown(LiveSession.clear);
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final desktop = width >= 1000;

      Future<void> open(Widget page, String title) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: desktop ? LnuShellScope(child: page) : page,
          ),
        );
        await tester.pumpAndSettle();
        final titleFinder = find.text(title);
        expect(titleFinder, findsOneWidget);
        expect(
          tester.renderObject<RenderParagraph>(titleFinder).didExceedMaxLines,
          isFalse,
        );
        expect(
          find.byType(GuidancePageBanner),
          desktop ? findsOneWidget : findsNothing,
        );
        expect(tester.takeException(), isNull);
      }

      await open(const StudentDirectoryPage(), 'Student and Teacher Directory');
      expect(find.text('Verify Enrollment'), findsOneWidget);
      await tester.tap(find.text('Teacher Directory'));
      await tester.pumpAndSettle();
      expect(find.text('Student Directory'), findsOneWidget);
      await tester.tap(find.text('Student Directory'));
      await tester.pumpAndSettle();
      expect(find.text('Search students'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await open(
        const AssessmentManagementPreviewPage(),
        'Manage Assessments and Evaluations',
      );
      await tester.tap(find.text('Teacher Evaluations'));
      await tester.pumpAndSettle();
      expect(find.text('Create Evaluation'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await open(const GuidanceAnnouncementsPage(), 'Announcements');
      expect(find.text('Create announcement'), findsOneWidget);
      await tester.tap(find.byTooltip('Edit announcement').first);
      await tester.pumpAndSettle();
      expect(find.text('Edit announcement'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await open(const EmergencyReportsPreviewPage(), 'Emergency Support');
      expect(find.text('Reports'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}

class _Counts implements FormPublicationRepository {
  @override
  Stream<int> watchSubmissionCount(String formId) => Stream.value(7);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
