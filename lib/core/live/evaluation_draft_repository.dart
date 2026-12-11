import 'package:cloud_firestore/cloud_firestore.dart';

import 'assessment_draft_repository.dart';

class EvaluationDraft {
  const EvaluationDraft({
    required this.id,
    required this.title,
    required this.instructor,
    required this.subject,
    required this.questions,
    required this.archived,
    this.teacherCode = '',
    this.subjectCode = '',
    this.department = '',
    this.assignedDepartment = '',
    this.structuredQuestions,
    this.sections = const [],
    this.eligibleYears = const [],
    this.deleted = false,
    this.deleting = false,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String title;
  final String instructor;
  final String subject;
  final String questions;
  final bool archived;
  final String teacherCode;
  final String subjectCode;
  final String department;
  final String assignedDepartment;
  final List<AssessmentQuestionDraft>? structuredQuestions;
  final List<FormSectionDraft> sections;
  final List<int> eligibleYears;
  final bool deleted;
  final bool deleting;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  List<String> get questionList => questionDrafts.map((q) => q.prompt).toList();

  List<AssessmentQuestionDraft> get questionDrafts =>
      structuredQuestions ??
      questions
          .split('\n')
          .map((question) => question.trim())
          .where((question) => question.isNotEmpty)
          .map(
            (question) => AssessmentQuestionDraft(
              prompt: question,
              type: AssessmentQuestionType.linearScale,
              required: false,
              choices: '',
            ),
          )
          .toList();

  factory EvaluationDraft.fromDocument(
    DocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data()!;
    return EvaluationDraft(
      id: document.id,
      title: data['title'] as String,
      instructor: data['instructor'] as String,
      subject: data['subject'] as String,
      questions: data['questions'] as String,
      archived: data['archived'] as bool,
      deleted: data['deleted'] as bool? ?? false,
      deleting: data['deleting'] as bool? ?? false,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
      updatedAt: (data['updatedAt'] as Timestamp?)?.toDate(),
      teacherCode: data['teacherCode'] as String? ?? '',
      subjectCode: data['subjectCode'] as String? ?? '',
      department: data['department'] as String? ?? '',
      assignedDepartment: data['assignedDepartment'] as String? ?? '',
      eligibleYears: (data['eligibleYears'] as List? ?? const []).cast<int>(),
      sections: parseFormSections(data['sections']),
      structuredQuestions: data.containsKey('structuredQuestions')
          ? (data['structuredQuestions'] as List)
                .map(
                  (item) => AssessmentQuestionDraft.fromMap(
                    Map<String, dynamic>.from(item as Map),
                  ),
                )
                .toList()
          : null,
    );
  }
}

abstract class EvaluationDraftRepository {
  static EvaluationDraftRepository instance =
      FirestoreEvaluationDraftRepository();

  Stream<List<EvaluationDraft>> watch();
  Future<void> save(EvaluationDraft draft, {required String authorEmail});
  Future<void> setArchived(String id, bool archived);
  Future<void> delete(String id);
}

class FirestoreEvaluationDraftRepository implements EvaluationDraftRepository {
  CollectionReference<Map<String, dynamic>> get _drafts =>
      FirebaseFirestore.instance.collection('evaluationDrafts');

  @override
  Stream<List<EvaluationDraft>> watch() => _drafts.snapshots().map((snapshot) {
    final drafts = snapshot.docs.map(EvaluationDraft.fromDocument).toList();
    drafts.sort(
      (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
    );
    return drafts;
  });

  @override
  Future<void> save(
    EvaluationDraft draft, {
    required String authorEmail,
  }) async {
    final data = {
      'title': draft.title.trim(),
      'instructor': draft.instructor.trim(),
      'subject': draft.subject.trim(),
      'questions': draft.questions.trim(),
      'teacherCode': draft.teacherCode.trim(),
      'subjectCode': draft.subjectCode.trim(),
      'department': draft.department.trim(),
      'assignedDepartment': draft.assignedDepartment,
      'eligibleYears': draft.eligibleYears,
      if (draft.structuredQuestions != null)
        'structuredQuestions': draft.structuredQuestions!
            .map((q) => q.toMap())
            .toList(),
      'sections': draft.sections.map((s) => s.toMap()).toList(),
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

  @override
  Future<void> delete(String id) => _drafts.doc(id).delete();
}
