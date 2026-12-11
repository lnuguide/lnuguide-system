import 'package:cloud_firestore/cloud_firestore.dart';

import 'form_response_api.dart';
import 'guidance_catalog_repository.dart';

enum PublishedFormKind { assessment, evaluation }

enum PublishedQuestionType {
  multipleChoice,
  checkboxes,
  dropdown,
  shortAnswer,
  paragraph,
  linearScale,
}

class PublishedChoice {
  const PublishedChoice({required this.id, required this.label});

  final String id;
  final String label;
}

class PublishedTeacher {
  const PublishedTeacher({
    required this.teacherName,
    required this.teacherCode,
    required this.subjectName,
    required this.subjectCode,
    required this.collegeDepartment,
    this.id,
    this.program,
    this.assignedYearLevel,
  });

  final String teacherName;
  final String teacherCode;
  final String subjectName;
  final String subjectCode;
  final String collegeDepartment;
  final String? id;
  final String? program;
  final int? assignedYearLevel;
}

class PublishedQuestion {
  const PublishedQuestion({
    required this.id,
    required this.prompt,
    required this.type,
    required this.required,
    required this.choices,
    this.scaleMin,
    this.scaleMax,
    this.sectionId = '',
  });

  final String id;
  final String prompt;
  final PublishedQuestionType type;
  final bool required;
  final List<PublishedChoice> choices;
  final int? scaleMin;
  final int? scaleMax;
  final String sectionId;
}

class PublishedBranch {
  const PublishedBranch({
    required this.questionId,
    required this.choiceId,
    required this.goTo,
  });
  final String questionId;
  final String choiceId;
  // A later section id, or 'submit' to go straight to the review screen.
  final String goTo;
}

class PublishedSection {
  const PublishedSection({
    required this.id,
    required this.title,
    required this.description,
    this.branches = const [],
  });
  final String id;
  final String title;
  final String description;
  final List<PublishedBranch> branches;
}

class PublishedForm {
  const PublishedForm({
    required this.id,
    required this.version,
    required this.kind,
    required this.title,
    required this.description,
    required this.instructions,
    required this.eligibleYears,
    required this.startAt,
    required this.deadlineAt,
    required this.questions,
    this.sections = const [],
    this.teacher,
    this.category,
  });

  final String id;
  final int version;
  final PublishedFormKind kind;
  final String title;
  final String description;
  final String instructions;
  final List<int> eligibleYears;
  final DateTime startAt;
  final DateTime deadlineAt;
  final List<PublishedQuestion> questions;
  // Empty for forms published before sections existed (one implicit page).
  final List<PublishedSection> sections;
  final PublishedTeacher? teacher;
  final AssessmentCategory? category;

  /// Sections to show; older forms get one section holding every question.
  List<PublishedSection> get effectiveSections => sections.isNotEmpty
      ? sections
      : [const PublishedSection(id: '', title: '', description: '')];

  List<PublishedQuestion> questionsIn(PublishedSection section) => [
    for (final question in questions)
      if (sections.isEmpty || question.sectionId == section.id) question,
  ];

  /// The sections this answer set leads through, following branching rules.
  List<PublishedSection> pathFor(Map<String, FormResponseAnswer> answers) {
    final all = effectiveSections;
    final result = <PublishedSection>[];
    var index = 0;
    while (index < all.length) {
      final section = all[index];
      result.add(section);
      var next = index + 1;
      for (final branch in section.branches) {
        final answer = answers[branch.questionId];
        if (answer is ChoiceResponseAnswer &&
            answer.choiceIds.contains(branch.choiceId)) {
          final target = branch.goTo == 'submit'
              ? all.length
              : all.indexWhere((s) => s.id == branch.goTo);
          if (target > index) next = target;
          break;
        }
      }
      index = next;
    }
    return result;
  }

  factory PublishedForm.fromMap(String id, Map<String, dynamic> data) {
    final title = data['title'];
    final description = data['description'];
    final instructions = data['instructions'];
    final number = data['number'];
    final kind = data['kind'];
    final years = data['eligibleYears'];
    final start = data['startAt'];
    final deadline = data['deadlineAt'];
    final questions = data['questions'];
    if (id.isEmpty ||
        title is! String ||
        title.trim().isEmpty ||
        description is! String ||
        instructions is! String ||
        number is! int ||
        number < 1 ||
        kind is! String ||
        data['published'] != true ||
        years is! List ||
        years.isEmpty ||
        years.any((year) => year is! int || year < 1 || year > 5) ||
        start is! int ||
        deadline is! int ||
        start >= deadline ||
        questions is! List ||
        questions.isEmpty) {
      throw const FormatException('Invalid published form.');
    }
    final formKind = PublishedFormKind.values.where(
      (item) => item.name == kind,
    );
    if (formKind.length != 1) {
      throw const FormatException('Invalid published form type.');
    }
    PublishedTeacher? teacher;
    AssessmentCategory? category;
    if (formKind.single == PublishedFormKind.evaluation) {
      final record = data['teacher'];
      if (record is! Map ||
          record['teacherName'] is! String ||
          record['teacherCode'] is! String ||
          record['subjectName'] is! String ||
          record['subjectCode'] is! String ||
          record['collegeDepartment'] is! String) {
        throw const FormatException('Invalid evaluation teacher assignment.');
      }
      final values = [
        record['teacherName'],
        record['teacherCode'],
        record['subjectName'],
        record['subjectCode'],
        record['collegeDepartment'],
      ];
      if (values.any((value) => (value as String).trim().isEmpty)) {
        throw const FormatException('Invalid evaluation teacher assignment.');
      }
      final legacy =
          record.containsKey('id') ||
          record.containsKey('program') ||
          record.containsKey('assignedYearLevel');
      if (legacy &&
          (record['id'] is! String ||
              (record['id'] as String).trim().isEmpty ||
              record['program'] is! String ||
              (record['program'] as String).trim().isEmpty ||
              record['assignedYearLevel'] is! int ||
              years.length != 1 ||
              years.single != record['assignedYearLevel'])) {
        throw const FormatException('Invalid evaluation teacher assignment.');
      }
      teacher = PublishedTeacher(
        id: legacy ? record['id'] as String : null,
        teacherName: record['teacherName'] as String,
        teacherCode: record['teacherCode'] as String,
        subjectName: record['subjectName'] as String,
        subjectCode: record['subjectCode'] as String,
        collegeDepartment: record['collegeDepartment'] as String,
        program: legacy ? record['program'] as String : null,
        assignedYearLevel: legacy ? record['assignedYearLevel'] as int : null,
      );
    } else if (data.containsKey('category')) {
      final record = data['category'];
      if (record is! Map ||
          record['id'] is! String ||
          (record['id'] as String).trim().isEmpty ||
          record['name'] is! String ||
          (record['name'] as String).trim().isEmpty) {
        throw const FormatException('Invalid assessment category.');
      }
      category = AssessmentCategory(
        id: record['id'] as String,
        name: record['name'] as String,
        archived: false,
      );
    }
    final parsedQuestions = <PublishedQuestion>[];
    final ids = <String>{};
    for (final item in questions) {
      if (item is! Map ||
          item['id'] is! String ||
          (item['id'] as String).isEmpty ||
          !ids.add(item['id'] as String) ||
          item['prompt'] is! String ||
          (item['prompt'] as String).trim().isEmpty ||
          item['type'] is! String ||
          item['required'] is! bool) {
        throw const FormatException('Invalid published question.');
      }
      final types = PublishedQuestionType.values.where(
        (type) => type.name == item['type'],
      );
      if (types.length != 1) {
        throw const FormatException('Invalid question type.');
      }
      final type = types.single;
      final choices = <PublishedChoice>[];
      if (type == PublishedQuestionType.multipleChoice ||
          type == PublishedQuestionType.checkboxes ||
          type == PublishedQuestionType.dropdown) {
        final options = item['choices'];
        if (options is! List || options.length < 2) {
          throw const FormatException('Invalid question choices.');
        }
        final choiceIds = <String>{};
        for (final choice in options) {
          if (choice is! Map ||
              choice['id'] is! String ||
              (choice['id'] as String).isEmpty ||
              !choiceIds.add(choice['id'] as String) ||
              choice['label'] is! String ||
              (choice['label'] as String).trim().isEmpty) {
            throw const FormatException('Invalid question choice.');
          }
          choices.add(
            PublishedChoice(
              id: choice['id'] as String,
              label: choice['label'] as String,
            ),
          );
        }
      }
      final min = item['scaleMin'];
      final max = item['scaleMax'];
      if (type == PublishedQuestionType.linearScale &&
          (min is! int || max is! int || min >= max || max - min > 100)) {
        throw const FormatException('Invalid question scale.');
      }
      parsedQuestions.add(
        PublishedQuestion(
          id: item['id'] as String,
          prompt: item['prompt'] as String,
          type: type,
          required: item['required'] as bool,
          choices: List.unmodifiable(choices),
          scaleMin: type == PublishedQuestionType.linearScale
              ? min as int
              : null,
          scaleMax: type == PublishedQuestionType.linearScale
              ? max as int
              : null,
          sectionId: item['sectionId'] is String
              ? item['sectionId'] as String
              : '',
        ),
      );
    }
    final parsedSections = <PublishedSection>[];
    final rawSections = data['sections'];
    if (rawSections is List) {
      for (final item in rawSections) {
        if (item is! Map || item['id'] is! String) {
          throw const FormatException('Invalid published section.');
        }
        parsedSections.add(
          PublishedSection(
            id: item['id'] as String,
            title: item['title'] is String ? item['title'] as String : '',
            description: item['description'] is String
                ? item['description'] as String
                : '',
            branches: [
              for (final branch in (item['branches'] as List? ?? const []))
                if (branch is Map &&
                    branch['questionId'] is String &&
                    branch['choiceId'] is String &&
                    branch['goTo'] is String)
                  PublishedBranch(
                    questionId: branch['questionId'] as String,
                    choiceId: branch['choiceId'] as String,
                    goTo: branch['goTo'] as String,
                  ),
            ],
          ),
        );
      }
    }
    return PublishedForm(
      id: id,
      version: number,
      kind: formKind.single,
      title: title,
      description: description,
      instructions: instructions,
      eligibleYears: List<int>.unmodifiable(years.cast<int>()),
      startAt: DateTime.fromMillisecondsSinceEpoch(start, isUtc: true),
      deadlineAt: DateTime.fromMillisecondsSinceEpoch(deadline, isUtc: true),
      questions: List.unmodifiable(parsedQuestions),
      sections: List.unmodifiable(parsedSections),
      teacher: teacher,
      category: category,
    );
  }
}

class SavedFormResponse {
  const SavedFormResponse({required this.submitted, required this.answers});

  final bool submitted;
  final Map<String, FormResponseAnswer> answers;

  factory SavedFormResponse.fromMap(Map<String, dynamic> data) {
    final status = data['status'];
    final answers = data['answers'];
    if ((status != 'draft' && status != 'submitted') || answers is! Map) {
      throw const FormatException('Invalid saved form response.');
    }
    final parsed = <String, FormResponseAnswer>{};
    for (final entry in answers.entries) {
      if (entry.key is! String) {
        throw const FormatException('Invalid saved answer key.');
      }
      final value = entry.value;
      if (value is String) {
        parsed[entry.key as String] = TextResponseAnswer(value);
      } else if (value is int) {
        parsed[entry.key as String] = ScaleResponseAnswer(value);
      } else if (value is List && value.every((item) => item is String)) {
        parsed[entry.key as String] = ChoiceResponseAnswer(
          value.cast<String>(),
        );
      } else {
        throw const FormatException('Invalid saved answer.');
      }
    }
    return SavedFormResponse(
      submitted: status == 'submitted',
      answers: Map.unmodifiable(parsed),
    );
  }
}

class PublishedFormRepository {
  PublishedFormRepository({FirebaseFirestore? firestore})
    : _providedFirestore = firestore;

  static PublishedFormRepository instance = PublishedFormRepository();
  final FirebaseFirestore? _providedFirestore;
  FirebaseFirestore get _firestore =>
      _providedFirestore ?? FirebaseFirestore.instance;

  Stream<PublishedForm?> watchForm(String formId) => _firestore
      .collection('publishedForms')
      .doc(formId)
      .snapshots()
      .map((snapshot) {
        final data = snapshot.data();
        return data == null || data['published'] != true
            ? null
            : PublishedForm.fromMap(snapshot.id, data);
      });

  Stream<List<PublishedForm>> watchPublished({
    required PublishedFormKind kind,
    required int yearLevel,
    required String department,
  }) {
    if (yearLevel < 1 || yearLevel > 5) {
      throw ArgumentError.value(yearLevel, 'yearLevel');
    }
    if (kind == PublishedFormKind.evaluation && department.isEmpty) {
      return Stream.value(const []);
    }
    Query<Map<String, dynamic>> query = _firestore
        .collection('publishedForms')
        .where('published', isEqualTo: true)
        .where('kind', isEqualTo: kind.name)
        .where('eligibleYears', arrayContains: yearLevel);
    if (kind == PublishedFormKind.evaluation) {
      query = query.where('assignedDepartment', isEqualTo: department);
    }
    return query.snapshots().map((snapshot) {
      final forms = snapshot.docs
          .map(
            (document) => PublishedForm.fromMap(document.id, document.data()),
          )
          .where((form) => form.kind == kind)
          .toList();
      forms.sort((a, b) => a.title.compareTo(b.title));
      return forms;
    });
  }

  Stream<SavedFormResponse?> watchOwnResponse({
    required String formId,
    required int version,
    required String uid,
  }) => _firestore
      .collection('forms')
      .doc(formId)
      .collection('versions')
      .doc('$version')
      .collection('responses')
      .doc(uid)
      .snapshots()
      .map((snapshot) {
        final data = snapshot.data();
        return data == null ? null : SavedFormResponse.fromMap(data);
      });
}
