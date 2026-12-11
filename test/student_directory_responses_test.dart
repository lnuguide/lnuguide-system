import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lnu_guide/core/live/directory_forms_repository.dart';
import 'package:lnu_guide/core/live/form_response_api.dart';
import 'package:lnu_guide/core/live/form_results_repository.dart';
import 'package:lnu_guide/core/live/published_form_repository.dart';
import 'package:lnu_guide/features/guidance/presentation/student_directory_responses.dart';

class _Forms implements DirectoryFormsRepository {
  final controller = StreamController<List<DirectoryForm>>.broadcast();
  @override
  Stream<List<DirectoryForm>> watchForms() => controller.stream;
}

class _Versions implements FormResultsRepository {
  final controllers = <String, StreamController<List<PublishedForm>>>{};
  @override
  Stream<List<PublishedForm>> watchVersions(
    String formId,
    PublishedFormKind kind,
  ) => (controllers[formId] ??= StreamController.broadcast()).stream;
  @override
  Stream<List<FormSubmission>> watchSubmissions(String formId, int version) =>
      throw UnimplementedError();
}

class _Responses extends PublishedFormRepository {
  final controllers = <String, StreamController<SavedFormResponse?>>{};
  final requestedUids = <String>[];
  @override
  Stream<SavedFormResponse?> watchOwnResponse({
    required String formId,
    required int version,
    required String uid,
  }) {
    requestedUids.add(uid);
    return (controllers[formId] ??= StreamController.broadcast()).stream;
  }
}

PublishedForm _form(String id, PublishedFormKind kind) => PublishedForm(
  id: id,
  version: 1,
  kind: kind,
  title: 'Title $id',
  description: '',
  instructions: '',
  eligibleYears: const [1],
  startAt: DateTime(2025),
  deadlineAt: DateTime(2026),
  questions: const [
    PublishedQuestion(
      id: 'q',
      prompt: 'Actual question',
      type: PublishedQuestionType.shortAnswer,
      required: true,
      choices: [],
    ),
  ],
);

void main() {
  testWidgets(
    'directory links both kinds to selected UID and shows submitted answers only',
    (tester) async {
      final oldForms = DirectoryFormsRepository.instance;
      final oldVersions = FormResultsRepository.instance;
      final oldResponses = PublishedFormRepository.instance;
      final forms = _Forms();
      final versions = _Versions();
      final responses = _Responses();
      DirectoryFormsRepository.instance = forms;
      FormResultsRepository.instance = versions;
      PublishedFormRepository.instance = responses;
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox());
        await forms.controller.close();
        for (final controller in versions.controllers.values) {
          await controller.close();
        }
        for (final controller in responses.controllers.values) {
          await controller.close();
        }
        DirectoryFormsRepository.instance = oldForms;
        FormResultsRepository.instance = oldVersions;
        PublishedFormRepository.instance = oldResponses;
      });
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: StudentDirectoryResponses(studentUid: 'student-uid'),
            ),
          ),
        ),
      );
      forms.controller.add([
        const DirectoryForm('assessment', PublishedFormKind.assessment),
        const DirectoryForm('evaluation', PublishedFormKind.evaluation),
      ]);
      await tester.pump();
      versions.controllers['assessment']!.add([
        _form('assessment', PublishedFormKind.assessment),
      ]);
      versions.controllers['evaluation']!.add([
        _form('evaluation', PublishedFormKind.evaluation),
      ]);
      await tester.pump();
      responses.controllers['assessment']!.add(
        const SavedFormResponse(
          submitted: true,
          answers: {'q': TextResponseAnswer('Actual answer')},
        ),
      );
      responses.controllers['evaluation']!.add(
        const SavedFormResponse(submitted: false, answers: {}),
      );
      await tester.pumpAndSettle();
      expect(responses.requestedUids, ['student-uid', 'student-uid']);
      expect(find.text('Assessment Responses'), findsOneWidget);
      expect(find.text('Teacher Evaluation Responses'), findsOneWidget);
      expect(find.text('Title assessment'), findsOneWidget);
      expect(find.text('Title evaluation'), findsNothing);
      responses.controllers['evaluation']!.add(
        const SavedFormResponse(
          submitted: true,
          answers: {'q': TextResponseAnswer('Evaluation answer')},
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Title evaluation'), findsOneWidget);
      await tester.tap(find.text('Title assessment'));
      await tester.pump();
      responses.controllers['assessment']!.add(
        const SavedFormResponse(
          submitted: true,
          answers: {'q': TextResponseAnswer('Actual answer')},
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Actual question'), findsOneWidget);
      expect(find.text('Actual answer'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      expect(find.textContaining('score'), findsNothing);
    },
  );
}
