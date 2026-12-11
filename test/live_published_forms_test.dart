import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lnu_guide/core/live/auth_service.dart';
import 'package:lnu_guide/core/live/form_response_api.dart';
import 'package:lnu_guide/core/live/live_session.dart';
import 'package:lnu_guide/core/live/published_form_repository.dart';
import 'package:lnu_guide/features/student/presentation/live_published_forms.dart';

class FakeForms extends PublishedFormRepository {
  final List<String> queries = [];
  final form = PublishedForm(
    id: 'a_one',
    version: 1,
    kind: PublishedFormKind.assessment,
    title: 'Real assessment',
    description: '',
    instructions: '',
    eligibleYears: const [3],
    startAt: DateTime.now().subtract(const Duration(days: 1)),
    deadlineAt: DateTime.now().add(const Duration(days: 1)),
    questions: const [
      PublishedQuestion(
        id: 'q1',
        prompt: 'Your answer',
        type: PublishedQuestionType.shortAnswer,
        required: true,
        choices: [],
      ),
    ],
  );

  @override
  Stream<PublishedForm?> watchForm(String formId) => Stream.value(form);

  @override
  Stream<List<PublishedForm>> watchPublished({
    required PublishedFormKind kind,
    required int yearLevel,
    required String department,
  }) {
    queries.add('${kind.name}:$yearLevel');
    return Stream.value(kind == PublishedFormKind.assessment ? [form] : []);
  }

  @override
  Stream<SavedFormResponse?> watchOwnResponse({
    required String formId,
    required int version,
    required String uid,
  }) => Stream.value(null);
}

class FakeResponseApi extends FormResponseApi {
  final submissions = <bool>[];
  final answers = <String>[];
  @override
  Future<FormResponseResult> save({
    required String formId,
    required int versionNumber,
    required Map<String, FormResponseAnswer> answers,
    required bool submit,
  }) async {
    expect(formId, 'a_one');
    expect(versionNumber, 1);
    this.answers.add((answers['q1'] as TextResponseAnswer).text);
    submissions.add(submit);
    return FormResponseResult(
      submitted: submit,
      answeredCount: 1,
      questionCount: 1,
      score: null,
      maxScore: null,
    );
  }
}

void main() {
  testWidgets(
    'student sees assigned forms and saves and submits actual answers',
    (tester) async {
      final oldForms = PublishedFormRepository.instance;
      final oldApi = FormResponseApi.instance;
      final forms = FakeForms();
      final api = FakeResponseApi();
      PublishedFormRepository.instance = forms;
      FormResponseApi.instance = api;
      LiveSession.user = const AppUser(
        uid: 'student',
        email: 'student@example.test',
        role: 'student',
      );
      addTearDown(() {
        PublishedFormRepository.instance = oldForms;
        FormResponseApi.instance = oldApi;
        LiveSession.clear();
      });
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: LivePublishedForms(yearLevel: 3, department: 'College'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(forms.queries, containsAll(['assessment:3', 'evaluation:3']));
      expect(find.text('Real assessment'), findsOneWidget);
      await tester.tap(find.text('Start'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Start'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'My response');
      await tester.pump(const Duration(milliseconds: 800));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Review answers'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Submit'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Submit').last);
      await tester.pumpAndSettle();
      expect(api.submissions, [false, true]);
      expect(api.answers, ['My response', 'My response']);
      expect(find.text('Response submitted'), findsOneWidget);
    },
  );
}
