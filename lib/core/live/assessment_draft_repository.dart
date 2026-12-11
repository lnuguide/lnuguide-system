import 'package:cloud_firestore/cloud_firestore.dart';

enum AssessmentQuestionType {
  multipleChoice,
  checkboxes,
  dropdown,
  shortAnswer,
  paragraph,
  linearScale,
}

class AssessmentQuestionDraft {
  const AssessmentQuestionDraft({
    required this.prompt,
    required this.type,
    required this.required,
    required this.choices,
    this.key = '',
    this.sectionId = '',
  });

  final String prompt;
  final AssessmentQuestionType type;
  final bool required;
  final String choices;
  // Stable id so branching rules keep pointing at the right question when
  // questions are reordered. Empty for questions saved before sections existed.
  final String key;
  final String sectionId;

  Map<String, Object> toMap() => {
    'prompt': prompt,
    'type': type.name,
    'required': required,
    'choices': choices,
    if (key.isNotEmpty) 'key': key,
    if (sectionId.isNotEmpty) 'sectionId': sectionId,
  };

  factory AssessmentQuestionDraft.fromMap(Map<String, dynamic> data) =>
      AssessmentQuestionDraft(
        prompt: data['prompt'] as String,
        type: AssessmentQuestionType.values.byName(data['type'] as String),
        required: data['required'] as bool,
        choices: data['choices'] as String,
        key: data['key'] as String? ?? '',
        sectionId: data['sectionId'] as String? ?? '',
      );
}

// "If the answer to [question] is [choice], continue at [target]". The target
// is a later section id, or 'submit' to go straight to the review screen.
class FormBranchDraft {
  const FormBranchDraft({
    required this.questionKey,
    required this.choice,
    required this.target,
  });
  final String questionKey;
  final String choice;
  final String target;

  Map<String, Object> toMap() => {
    'questionKey': questionKey,
    'choice': choice,
    'target': target,
  };

  factory FormBranchDraft.fromMap(Map<String, dynamic> data) =>
      FormBranchDraft(
        questionKey: data['questionKey'] as String,
        choice: data['choice'] as String,
        target: data['target'] as String,
      );
}

class FormSectionDraft {
  const FormSectionDraft({
    required this.id,
    this.title = '',
    this.description = '',
    this.branches = const [],
  });
  final String id;
  final String title;
  final String description;
  final List<FormBranchDraft> branches;

  Map<String, Object> toMap() => {
    'id': id,
    'title': title,
    'description': description,
    'branches': branches.map((b) => b.toMap()).toList(),
  };

  factory FormSectionDraft.fromMap(Map<String, dynamic> data) =>
      FormSectionDraft(
        id: data['id'] as String,
        title: data['title'] as String? ?? '',
        description: data['description'] as String? ?? '',
        branches: [
          for (final item in (data['branches'] as List? ?? const []))
            FormBranchDraft.fromMap(Map<String, dynamic>.from(item as Map)),
        ],
      );
}

List<FormSectionDraft> parseFormSections(Object? raw) => [
  for (final item in (raw as List? ?? const []))
    FormSectionDraft.fromMap(Map<String, dynamic>.from(item as Map)),
];

class AssessmentDraft {
  const AssessmentDraft({
    required this.id,
    required this.title,
    required this.description,
    required this.instructions,
    required this.categoryId,
    required this.questions,
    required this.archived,
    this.sections = const [],
    this.deleted = false,
    this.deleting = false,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String title;
  final String description;
  final String instructions;
  final String categoryId;
  final List<AssessmentQuestionDraft> questions;
  final List<FormSectionDraft> sections;
  final bool archived;
  final bool deleted;
  final bool deleting;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory AssessmentDraft.fromMap(String id, Map<String, dynamic> data) =>
      AssessmentDraft(
        id: id,
        title: data['title'] as String,
        description: data['description'] as String,
        instructions: data['instructions'] as String,
        categoryId: data['categoryId'] as String,
        questions: (data['questions'] as List)
            .map(
              (item) => AssessmentQuestionDraft.fromMap(
                Map<String, dynamic>.from(item as Map),
              ),
            )
            .toList(),
        sections: parseFormSections(data['sections']),
        archived: data['archived'] as bool,
        deleted: data['deleted'] as bool? ?? false,
        deleting: data['deleting'] as bool? ?? false,
        createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
        updatedAt: (data['updatedAt'] as Timestamp?)?.toDate(),
      );
}

abstract class AssessmentDraftRepository {
  static AssessmentDraftRepository instance =
      FirestoreAssessmentDraftRepository();

  Stream<List<AssessmentDraft>> watch();
  Future<void> save(AssessmentDraft draft, {required String authorEmail});
  Future<void> setArchived(String id, bool archived);
}

class FirestoreAssessmentDraftRepository implements AssessmentDraftRepository {
  CollectionReference<Map<String, dynamic>> get _drafts =>
      FirebaseFirestore.instance.collection('assessmentDrafts');

  @override
  Stream<List<AssessmentDraft>> watch() => _drafts.snapshots().map((snapshot) {
    final drafts = snapshot.docs
        .map((doc) => AssessmentDraft.fromMap(doc.id, doc.data()))
        .toList();
    drafts.sort(
      (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
    );
    return drafts;
  });

  @override
  Future<void> save(
    AssessmentDraft draft, {
    required String authorEmail,
  }) async {
    final data = {
      'title': draft.title.trim(),
      'description': draft.description.trim(),
      'instructions': draft.instructions.trim(),
      'categoryId': draft.categoryId,
      'questions': draft.questions.map((question) => question.toMap()).toList(),
      'sections': draft.sections.map((section) => section.toMap()).toList(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
    if (draft.id.isEmpty) {
      await _drafts.add({
        ...data,
        'archived': false,
        'createdBy': authorEmail,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } else {
      await _drafts.doc(draft.id).update(data);
    }
  }

  @override
  Future<void> setArchived(String id, bool archived) => _drafts.doc(id).update({
    'archived': archived,
    'updatedAt': FieldValue.serverTimestamp(),
  });
}
