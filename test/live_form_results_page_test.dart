import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lnu_guide/core/live/form_response_api.dart';
import 'package:lnu_guide/core/live/form_results_repository.dart';
import 'package:lnu_guide/core/live/live_session.dart';
import 'package:lnu_guide/core/live/published_form_repository.dart';
import 'package:lnu_guide/core/live/student_repository.dart';
import 'package:lnu_guide/demo/enrollment_verification_data.dart';
import 'package:lnu_guide/features/guidance/presentation/live_form_results_page.dart';

class _Results implements FormResultsRepository {
  final versions = StreamController<List<PublishedForm>>.broadcast();
  final responses = <int, StreamController<List<FormSubmission>>>{};
  final requestedKinds = <PublishedFormKind>[];

  @override
  Stream<List<PublishedForm>> watchVersions(
    String formId,
    PublishedFormKind kind,
  ) {
    expect(formId, 'form');
    requestedKinds.add(kind);
    return versions.stream;
  }

  @override
  Stream<List<FormSubmission>> watchSubmissions(String formId, int version) =>
      (responses[version] ??= StreamController.broadcast()).stream;
}

PublishedForm _form(int version, PublishedFormKind kind) => PublishedForm(
  id: 'form',
  version: version,
  kind: kind,
  title: 'Guidance form v$version',
  description: '',
  instructions: '',
  eligibleYears: const [1],
  startAt: DateTime(2025),
  deadlineAt: DateTime(2026),
  questions: [
    for (final type in PublishedQuestionType.values)
      PublishedQuestion(
        id: type.name,
        prompt: 'Prompt ${type.name}',
        type: type,
        required: false,
        choices: const [
          PublishedChoice(id: 'a', label: 'Alpha choice'),
          PublishedChoice(id: 'b', label: 'Beta choice'),
        ],
      ),
    const PublishedQuestion(
      id: 'empty',
      prompt: 'Optional question',
      type: PublishedQuestionType.shortAnswer,
      required: false,
      choices: [],
    ),
  ],
);

FormSubmission _submission(String uid, {DateTime? date}) => FormSubmission(
  studentUid: uid,
  submittedAt: date,
  response: SavedFormResponse(
    submitted: true,
    answers: {
      'multipleChoice': ChoiceResponseAnswer(['a']),
      'checkboxes': ChoiceResponseAnswer(['a', 'b']),
      'dropdown': ChoiceResponseAnswer(['b']),
      'shortAnswer': const TextResponseAnswer('Short actual answer'),
      'paragraph': const TextResponseAnswer('Paragraph actual answer'),
      'linearScale': const ScaleResponseAnswer(4),
    },
  ),
);

const _student = StudentRecord(
  uid: 'one',
  studentId: '2025-001',
  fullName: 'Alex Student',
  email: 'alex@example.com',
  contactNumber: '',
  college: '',
  program: '',
  yearLevel: 1,
  status: EnrollmentStatus.verified,
);

void main() {
  for (final width in [390.0, 1200.0]) {
    testWidgets('individual responses and live selection at width $width', (
      tester,
    ) async {
      final old = FormResultsRepository.instance;
      final repo = _Results();
      FormResultsRepository.instance = repo;
      LiveSession.roster.value = [_student];
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox());
        await repo.versions.close();
        for (final controller in repo.responses.values) {
          await controller.close();
        }
        FormResultsRepository.instance = old;
        LiveSession.roster.value = [];
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        const MaterialApp(
          home: LiveFormResultsPage(
            formId: 'form',
            kind: PublishedFormKind.assessment,
          ),
        ),
      );
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      repo.versions.add([
        _form(2, PublishedFormKind.assessment),
        _form(1, PublishedFormKind.assessment),
      ]);
      await tester.pump();
      repo.responses[2]!.add([
        _submission('one', date: DateTime(2025, 6, 1)),
        _submission('missing'),
      ]);
      await tester.pumpAndSettle();
      expect(repo.requestedKinds, [PublishedFormKind.assessment]);
      expect(find.text('Guidance form v2'), findsOneWidget);
      expect(find.text('2 submissions'), findsOneWidget);
      expect(find.text('Alex Student'), findsOneWidget);
      expect(find.textContaining('2025-001'), findsOneWidget);
      expect(
        find.textContaining('Submission date unavailable'),
        findsOneWidget,
      );
      await tester.tap(find.text('Alex Student'));
      await tester.pumpAndSettle();
      expect(find.text('Individual response'), findsOneWidget);
      expect(find.text('Student ID: 2025-001'), findsOneWidget);
      expect(
        tester
            .widget<IconButton>(
              find.byWidgetPredicate(
                (widget) =>
                    widget is IconButton &&
                    widget.tooltip == 'Previous submission',
              ),
            )
            .onPressed,
        isNull,
      );
      expect(find.text('1 of 2'), findsOneWidget);
      for (final text in [
        'Alpha choice',
        'Beta choice',
        'Short actual answer',
        'Paragraph actual answer',
        '4',
        'No answer',
      ]) {
        expect(find.text(text), findsWidgets);
      }
      expect(find.textContaining('score', findRichText: true), findsNothing);
      expect(find.byType(TextField), findsNothing);
      repo.responses[2]!.add([_submission('missing'), _submission('one')]);
      await tester.pumpAndSettle();
      expect(find.text('Alex Student'), findsOneWidget);
      expect(find.text('2 of 2'), findsOneWidget);
      expect(
        tester
            .widget<IconButton>(
              find.byWidgetPredicate(
                (widget) =>
                    widget is IconButton && widget.tooltip == 'Next submission',
              ),
            )
            .onPressed,
        isNull,
      );
      await tester.tap(find.byTooltip('Previous submission'));
      await tester.pumpAndSettle();
      expect(find.text('Student account missing'), findsOneWidget);
      expect(find.text('Student ID: Unavailable'), findsOneWidget);
      expect(find.text('Submission date unavailable'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'evaluation versions switch independently and show errors and empty state',
    (tester) async {
      final old = FormResultsRepository.instance;
      final repo = _Results();
      FormResultsRepository.instance = repo;
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox());
        await repo.versions.close();
        for (final controller in repo.responses.values) {
          await controller.close();
        }
        FormResultsRepository.instance = old;
      });
      await tester.pumpWidget(
        const MaterialApp(
          home: LiveFormResultsPage(
            formId: 'form',
            kind: PublishedFormKind.evaluation,
          ),
        ),
      );
      repo.versions.add([
        _form(2, PublishedFormKind.evaluation),
        _form(1, PublishedFormKind.evaluation),
      ]);
      await tester.pump();
      repo.responses[2]!.add([]);
      await tester.pumpAndSettle();
      expect(repo.requestedKinds, [PublishedFormKind.evaluation]);
      expect(
        find.text('No submitted responses for this version.'),
        findsOneWidget,
      );
      await tester.tap(find.byType(DropdownButtonFormField<int>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Version 1').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Guidance form v1'), findsOneWidget);
      repo.responses[1]!.addError(Exception('offline'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Could not load submissions'), findsOneWidget);
      repo.responses[1]!.add([_submission('one')]);
      await tester.pumpAndSettle();
      expect(find.text('1 submission'), findsOneWidget);
      repo.versions.addError(Exception('offline'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Could not load form versions'),
        findsOneWidget,
      );
    },
  );
}
