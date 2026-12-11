import 'package:flutter_test/flutter_test.dart';
import 'package:lnu_guide/core/live/form_response_api.dart';
import 'package:lnu_guide/core/live/published_form_repository.dart';

Map<String, dynamic> form() => {
  'number': 1,
  'published': true,
  'kind': 'assessment',
  'title': 'Assessment',
  'description': 'Description',
  'instructions': 'Instructions',
  'eligibleYears': [1, 3],
  'startAt': 100,
  'deadlineAt': 200,
  'questions': [
    {
      'id': 'q1',
      'type': 'multipleChoice',
      'prompt': 'Question',
      'required': true,
      'choices': [
        {'id': 'a', 'label': 'A'},
        {'id': 'b', 'label': 'B'},
      ],
    },
    {
      'id': 'q2',
      'type': 'linearScale',
      'prompt': 'Rating',
      'required': false,
      'scaleMin': 1,
      'scaleMax': 5,
    },
  ],
};

void main() {
  test('reads published assessment data and preserves question types', () {
    final result = PublishedForm.fromMap('form', form());
    expect(result.id, 'form');
    expect(result.kind, PublishedFormKind.assessment);
    expect(result.eligibleYears, [1, 3]);
    expect(result.questions.first.choices.map((choice) => choice.label), [
      'A',
      'B',
    ]);
    expect(result.questions.last.type, PublishedQuestionType.linearScale);
    expect(result.questions.last.scaleMax, 5);
  });

  test(
    'rejects malformed or unpublished records instead of displaying them',
    () {
      for (final change in [
        (Map<String, dynamic> data) => data['published'] = false,
        (Map<String, dynamic> data) => data['number'] = 0,
        (Map<String, dynamic> data) => data['eligibleYears'] = [6],
        (Map<String, dynamic> data) => data['questions'] = [],
        (Map<String, dynamic> data) => data['kind'] = 'other',
        (Map<String, dynamic> data) => data['deadlineAt'] = 1,
        (Map<String, dynamic> data) =>
            (data['questions'] as List)[0]['type'] = 'other',
        (Map<String, dynamic> data) =>
            (data['questions'] as List)[1]['scaleMax'] = 1,
      ]) {
        final data = form();
        change(data);
        expect(
          () => PublishedForm.fromMap('form', data),
          throwsFormatException,
        );
      }
    },
  );

  test('loads saved student answers without pre-filling missing answers', () {
    final response = SavedFormResponse.fromMap({
      'status': 'draft',
      'answers': {
        'choice': ['a', 'b'],
        'text': 'My answer',
        'scale': 3,
      },
    });
    expect(response.submitted, isFalse);
    expect((response.answers['choice'] as ChoiceResponseAnswer).choiceIds, [
      'a',
      'b',
    ]);
    expect((response.answers['text'] as TextResponseAnswer).text, 'My answer');
    expect((response.answers['scale'] as ScaleResponseAnswer).value, 3);
    expect(response.answers['notAnswered'], isNull);
    expect(
      () => SavedFormResponse.fromMap({
        'status': 'draft',
        'answers': {'q': true},
      }),
      throwsFormatException,
    );
  });

  test('evaluation requires the published teacher and subject snapshot', () {
    final data = form()
      ..['kind'] = 'evaluation'
      ..['eligibleYears'] = [3]
      ..['teacher'] = {
        'id': 'teacher1',
        'teacherName': 'Instructor',
        'teacherCode': 'T1',
        'subjectName': 'Mathematics',
        'subjectCode': 'M1',
        'collegeDepartment': 'Sciences',
        'program': 'BS',
        'assignedYearLevel': 3,
      };
    final result = PublishedForm.fromMap('evaluation', data);
    expect(result.teacher?.teacherName, 'Instructor');
    expect(result.teacher?.subjectCode, 'M1');
    (data['teacher'] as Map<String, dynamic>)['assignedYearLevel'] = 4;
    expect(
      () => PublishedForm.fromMap('evaluation', data),
      throwsFormatException,
    );
    data.remove('teacher');
    expect(
      () => PublishedForm.fromMap('evaluation', data),
      throwsFormatException,
    );
  });

  test('reads direct teacher details for multiple assigned year levels', () {
    final data = form()
      ..['kind'] = 'evaluation'
      ..['teacher'] = {
        'teacherName': 'Instructor',
        'teacherCode': 'T1',
        'subjectName': 'Mathematics',
        'subjectCode': 'M1',
        'collegeDepartment': 'Sciences',
      };
    final result = PublishedForm.fromMap('evaluation', data);
    expect(result.eligibleYears, [1, 3]);
    expect(result.teacher?.teacherName, 'Instructor');
    expect(result.teacher?.id, isNull);
    (data['teacher'] as Map<String, dynamic>)['subjectCode'] = ' ';
    expect(
      () => PublishedForm.fromMap('evaluation', data),
      throwsFormatException,
    );
  });
}
