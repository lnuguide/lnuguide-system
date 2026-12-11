import 'package:flutter/material.dart';

import 'enrollment_verification_data.dart';
import 'guidance_dashboard_data.dart';
import 'student_assessment_data.dart';

enum FormQuestionType {
  multipleChoice('Multiple choice'),
  checkboxes('Checkboxes'),
  dropdown('Dropdown'),
  linearScale('Linear scale'),
  shortAnswer('Short answer'),
  paragraph('Paragraph');

  const FormQuestionType(this.label);
  final String label;

  bool get hasChoices =>
      this == multipleChoice || this == checkboxes || this == dropdown;
  bool get isText => this == shortAnswer || this == paragraph;
}

class FormChoice {
  const FormChoice({
    required this.id,
    required this.label,
    this.isCorrect = false,
  });

  final String id;
  final String label;
  final bool isCorrect;
}

/// One question of one published version. Immutable so that historical
/// submissions always resolve to the wording and choices originally shown.
class FormQuestion {
  const FormQuestion({
    required this.id,
    required this.type,
    required this.prompt,
    this.required = false,
    this.choices = const [],
    this.scaleMin = 1,
    this.scaleMax = 5,
    this.scaleMinLabel = '',
    this.scaleMaxLabel = '',
    this.points = 0,
  });

  final String id;
  final FormQuestionType type;
  final String prompt;
  final bool required;
  final List<FormChoice> choices;
  final int scaleMin;
  final int scaleMax;
  final String scaleMinLabel;
  final String scaleMaxLabel;
  final int points;

  Set<String> get correctChoiceIds => {
    for (final choice in choices)
      if (choice.isCorrect) choice.id,
  };

  /// A question can be scored when it has choices, a correct answer and points.
  bool get isScorable =>
      type.hasChoices && points > 0 && correctChoiceIds.isNotEmpty;
}

enum FormKind {
  assessment('Student Assessments'),
  evaluation('Teacher Evaluations');

  const FormKind(this.label);
  final String label;
}

enum EvaluationAvailability {
  upcoming('Upcoming'),
  open('Open'),
  closed('Closed');

  const EvaluationAvailability(this.label);
  final String label;
}

/// Formats a UTC instant in Philippine Standard Time (UTC+8).
String formatPst(DateTime? value) {
  if (value == null) return 'Not set';
  final t = value.toUtc().add(const Duration(hours: 8));
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
  final m = t.minute.toString().padLeft(2, '0');
  final ampm = t.hour < 12 ? 'AM' : 'PM';
  return '${months[t.month - 1]} ${t.day}, ${t.year} · $h:$m $ampm PST';
}

/// Instructor and respondent settings of a Teacher Evaluation version.
/// Versioned with the form, so old responses keep the instructor, subject and
/// period they were answered against.
class EvaluationDetails {
  const EvaluationDetails({
    this.lastName = '',
    this.givenName = '',
    this.idNumber = '',
    this.subjectCode = '',
    this.subjectTitle = '',
    this.department = '',
    this.period = '',
    this.eligibleYears = const [],
    this.anonymous = false,
    this.startAt,
    this.deadlineAt,
    this.timeZone = 'Asia/Manila',
  });

  final String lastName;
  final String givenName;
  final String idNumber;
  final String subjectCode;
  final String subjectTitle;
  final String department;
  final String period;

  /// Year levels that may respond. Empty means every year level.
  final List<String> eligibleYears;

  /// Anonymous evaluations never link answers to a student.
  final bool anonymous;

  /// Submission window as UTC instants. Shown in Philippine Standard Time.
  final DateTime? startAt;
  final DateTime? deadlineAt;
  final String timeZone;

  EvaluationAvailability availabilityAt(DateTime now) {
    final start = startAt;
    final end = deadlineAt;
    if (start != null && now.isBefore(start)) {
      return EvaluationAvailability.upcoming;
    }
    if (end != null && now.isAfter(end)) return EvaluationAvailability.closed;
    return EvaluationAvailability.open;
  }

  String get instructorName =>
      [lastName, givenName].where((p) => p.trim().isNotEmpty).join(', ');

  String get subjectLabel =>
      [subjectCode, subjectTitle].where((p) => p.trim().isNotEmpty).join(' · ');

  bool allows(String yearLevel) =>
      eligibleYears.isEmpty || eligibleYears.contains(yearLevel);
}

class AssessmentVersion {
  AssessmentVersion({
    required this.number,
    required this.title,
    required this.description,
    required this.instructions,
    required List<FormQuestion> questions,
    this.scoringEnabled = false,
    this.resultNote = 'Responses are recorded for Guidance review. No interpretation or diagnosis is generated.',
    this.publishedAt,
    this.evaluation,
  }) : questions = List.unmodifiable(questions);

  final EvaluationDetails? evaluation;
  final int number;
  final String title;
  final String description;
  final String instructions;
  final List<FormQuestion> questions;
  final bool scoringEnabled;
  final String resultNote;
  final DateTime? publishedAt;

  int get maxScore => scoringEnabled
      ? questions.where((q) => q.isScorable).fold(0, (sum, q) => sum + q.points)
      : 0;

  FormQuestion? questionById(String id) {
    for (final question in questions) {
      if (question.id == id) return question;
    }
    return null;
  }

  AssessmentVersion copyWith({
    int? number,
    String? title,
    String? description,
    String? instructions,
    List<FormQuestion>? questions,
    bool? scoringEnabled,
    String? resultNote,
    DateTime? publishedAt,
    EvaluationDetails? evaluation,
  }) => AssessmentVersion(
    evaluation: evaluation ?? this.evaluation,
    number: number ?? this.number,
    title: title ?? this.title,
    description: description ?? this.description,
    instructions: instructions ?? this.instructions,
    questions: questions ?? this.questions,
    scoringEnabled: scoringEnabled ?? this.scoringEnabled,
    resultNote: resultNote ?? this.resultNote,
    publishedAt: publishedAt ?? this.publishedAt,
  );
}

enum AssessmentFormStatus {
  draft('Draft'),
  published('Published'),
  archived('Archived');

  const AssessmentFormStatus(this.label);
  final String label;
}

class AssessmentForm {
  AssessmentForm({
    required this.id,
    required this.icon,
    List<AssessmentVersion>? versions,
    this.draft,
    this.visible = true,
    this.archived = false,
    this.kind = FormKind.assessment,
  }) : versions = versions ?? [];

  final String id;
  final FormKind kind;
  final IconData icon;

  /// Published versions, oldest first. Never edited after publishing.
  final List<AssessmentVersion> versions;

  /// Unpublished working copy, if any.
  AssessmentVersion? draft;

  /// Whether students can currently see the latest published version.
  bool visible;

  /// Archived forms leave active lists and student availability but keep every
  /// version and submission.
  bool archived;

  /// Whether students may currently see the latest published version.
  bool get isStudentVisible => !archived && visible && current != null;

  AssessmentVersion? get current => versions.isEmpty ? null : versions.last;

  AssessmentVersion get latest => draft ?? current!;

  String get title => (current ?? draft)!.title;

  bool get hasUnpublishedChanges => draft != null && versions.isNotEmpty;

  AssessmentFormStatus get status {
    if (archived) return AssessmentFormStatus.archived;
    if (versions.isEmpty || !visible) return AssessmentFormStatus.draft;
    return AssessmentFormStatus.published;
  }

  AssessmentVersion? versionByNumber(int number) {
    for (final version in versions) {
      if (version.number == number) return version;
    }
    return null;
  }
}

class FormAnswer {
  const FormAnswer({
    this.choiceIds = const [],
    this.text,
    this.scaleValue,
    this.recordedLabel,
  });

  final List<String> choiceIds;

  /// Written answer for short answer and paragraph questions.
  final String? text;
  final int? scaleValue;

  /// Answer text that does not match a stored choice, such as the web
  /// seven-point agreement scale. Shown as recorded.
  final String? recordedLabel;

  bool get isEmpty =>
      choiceIds.isEmpty &&
      (text == null || text!.trim().isEmpty) &&
      scaleValue == null &&
      (recordedLabel == null || recordedLabel!.isEmpty);
}

/// A submitted response set. Stores the version it was answered against, so
/// later edits to the assessment can never change what was answered.
class AssessmentSubmission {
  AssessmentSubmission({
    required this.id,
    required this.studentId,
    required this.assessmentId,
    required this.versionNumber,
    required this.submittedAt,
    required Map<String, FormAnswer> answers,
  }) : answers = Map.unmodifiable(answers);

  final String id;
  final String studentId;
  final String assessmentId;
  final int versionNumber;
  final DateTime submittedAt;
  final Map<String, FormAnswer> answers;
}

/// One assigned Teacher Evaluation in a student's details. [submission] is
/// null for anonymous evaluations, which are never linked to a student.
class EvaluationRecordRow {
  const EvaluationRecordRow({
    required this.formId,
    required this.title,
    required this.subtitle,
    required this.completed,
    required this.anonymous,
    required this.submission,
  });

  final String formId;
  final String title;
  final String subtitle;
  final bool completed;
  final bool anonymous;
  final AssessmentSubmission? submission;
}

class AssessmentRecordRow {
  const AssessmentRecordRow({
    required this.formId,
    required this.title,
    required this.status,
    required this.submission,
    required this.result,
  });

  final String formId;
  final String title;
  final String status;
  final AssessmentSubmission? submission;
  final String result;
}

abstract final class AssessmentFormsStore {
  static const demoStudentId = EnrollmentVerificationDemoData.demoStudentId;

  static const _legacyRecordIds = {
    'Student Interest': 'interest',
    'Personality Reflection': 'personality',
    'Aptitude': 'aptitude',
    'Achievement': 'achievement',
  };

  static const anonymousRespondent = 'anonymous';

  // Local, in-memory only. Nothing is written to a backend or device storage.
  /// Clock used for evaluation windows. Tests replace it.
  static DateTime Function() clock = DateTime.now;

  static final revision = ValueNotifier<int>(0);

  static int _idCounter = 0;
  static List<AssessmentForm> _forms = _seedForms();
  static List<AssessmentSubmission> _submissions = _seedSubmissions(_forms);

  // "studentId|formId" markers for finished evaluations. Kept apart from the
  // answers so anonymous evaluations can show who finished, never who said what.
  static Set<String> _completions = _seedCompletions(_submissions);

  static List<AssessmentForm> get forms => List.unmodifiable(_forms);
  static List<AssessmentSubmission> get submissions =>
      List.unmodifiable(_submissions);

  static List<AssessmentForm> formsOf(FormKind kind) => [
    for (final form in _forms)
      if (form.kind == kind) form,
  ];

  static String nextId(String prefix) => '$prefix-${++_idCounter}';

  static void _changed() => revision.value++;

  static void reset() {
    _idCounter = 0;
    clock = DateTime.now;
    _forms = _seedForms();
    _submissions = _seedSubmissions(_forms);
    _completions = _seedCompletions(_submissions);
    _changed();
  }

  static AssessmentForm? formById(String id) {
    for (final form in _forms) {
      if (form.id == id) return form;
    }
    return null;
  }

  /// Student Assessments students can open right now.
  static List<AssessmentForm> get studentVisibleForms => [
    for (final form in _forms)
      if (form.kind == FormKind.assessment && form.isStudentVisible) form,
  ];

  /// Year level of the demo student, as recorded in the Student Directory.
  static String get demoStudentYearLevel {
    for (final s in GuidanceDashboardDemoData.students) {
      if (s.studentId == demoStudentId) return s.yearLevel;
    }
    return '';
  }

  /// Published evaluations assigned to a year level. Unpublished ones are
  /// never returned.
  static List<AssessmentForm> evaluationsFor(String yearLevel) => [
    for (final form in _forms)
      if (form.kind == FormKind.evaluation &&
          form.isStudentVisible &&
          (form.current!.evaluation?.allows(yearLevel) ?? true))
        form,
  ];

  static bool hasCompleted(String studentId, String formId) =>
      _completions.contains('$studentId|$formId');

  // ---- Builder actions -------------------------------------------------

  static AssessmentForm createForm({FormKind kind = FormKind.assessment}) {
    final isEvaluation = kind == FormKind.evaluation;
    final form = AssessmentForm(
      id: nextId(isEvaluation ? 'eval' : 'form'),
      kind: kind,
      icon: isEvaluation
          ? Icons.rate_review_outlined
          : Icons.assignment_outlined,
      draft: AssessmentVersion(
        number: 1,
        title: isEvaluation ? 'Untitled evaluation' : 'Untitled assessment',
        description: '',
        instructions: '',
        resultNote: isEvaluation
            ? 'Thank you. Your evaluation is recorded in this demo session only.'
            : 'Responses are recorded for Guidance review. No interpretation or diagnosis is generated.',
        evaluation: isEvaluation ? const EvaluationDetails() : null,
        questions: [
          FormQuestion(
            id: nextId('q'),
            type: isEvaluation
                ? FormQuestionType.linearScale
                : FormQuestionType.multipleChoice,
            prompt: '',
            scaleMin: 1,
            scaleMax: 5,
            scaleMinLabel: isEvaluation ? 'Poor' : '',
            scaleMaxLabel: isEvaluation ? 'Excellent' : '',
            choices: isEvaluation
                ? const []
                : [
                    FormChoice(id: nextId('c'), label: 'Option 1'),
                    FormChoice(id: nextId('c'), label: 'Option 2'),
                  ],
          ),
        ],
      ),
    );
    _forms = [..._forms, form];
    _changed();
    return form;
  }

  /// Copies the latest content into a new, unpublished draft. Submissions stay
  /// with the original form.
  static AssessmentForm? duplicateForm(String formId) {
    final source = formById(formId);
    if (source == null) return null;
    final latest = source.latest;
    final copy = AssessmentForm(
      id: nextId(source.kind == FormKind.evaluation ? 'eval' : 'form'),
      kind: source.kind,
      icon: source.icon,
      draft: AssessmentVersion(
        number: 1,
        title: '${latest.title} (Copy)',
        description: latest.description,
        instructions: latest.instructions,
        questions: latest.questions,
        scoringEnabled: latest.scoringEnabled,
        resultNote: latest.resultNote,
        evaluation: latest.evaluation,
      ),
    );
    _forms = [..._forms, copy];
    _changed();
    return copy;
  }

  static void saveDraft(String formId, AssessmentVersion draft) {
    final form = formById(formId);
    if (form == null) return;
    form.draft = draft;
    _changed();
  }

  static void discardDraft(String formId) {
    final form = formById(formId);
    if (form == null || form.versions.isEmpty) return;
    form.draft = null;
    _changed();
  }

  /// Problems that block publishing. Empty means the version can be published.
  static List<String> validate(AssessmentVersion version) {
    final problems = <String>[];
    if (version.title.trim().isEmpty) {
      problems.add('Add an assessment title.');
    }
    if (version.questions.isEmpty) {
      problems.add('Add at least one question.');
    }
    final eval = version.evaluation;
    if (eval != null) {
      final missing = <String>[
        if (eval.lastName.trim().isEmpty) 'last name',
        if (eval.givenName.trim().isEmpty) 'given name',
        if (eval.idNumber.trim().isEmpty) 'ID number',
        if (eval.subjectCode.trim().isEmpty) 'subject code',
        if (eval.subjectTitle.trim().isEmpty) 'subject title',
        if (eval.department.trim().isEmpty) 'college/department',
        if (eval.period.trim().isEmpty) 'evaluation period',
      ];
      if (missing.isNotEmpty) {
        problems.add(
          'Instructor information is missing: ${missing.join(', ')}.',
        );
      }
      final start = eval.startAt;
      final end = eval.deadlineAt;
      if (start == null || end == null) {
        problems.add('Set the start and deadline date and time.');
      } else if (!end.isAfter(start)) {
        problems.add('The deadline must be later than the start.');
      }
    }
    for (var i = 0; i < version.questions.length; i++) {
      final q = version.questions[i];
      final n = i + 1;
      if (q.prompt.trim().isEmpty) problems.add('Question $n needs text.');
      if (q.type.hasChoices) {
        final labels = q.choices.map((c) => c.label.trim()).toList();
        if (labels.length < 2 || labels.any((l) => l.isEmpty)) {
          problems.add('Question $n needs at least two filled-in choices.');
        } else if (labels.toSet().length != labels.length) {
          problems.add('Question $n has duplicate choices.');
        }
        if (version.scoringEnabled &&
            q.points > 0 &&
            q.correctChoiceIds.isEmpty) {
          problems.add('Question $n has points but no correct answer.');
        }
      }
      if (q.type == FormQuestionType.linearScale && q.scaleMin >= q.scaleMax) {
        problems.add('Question $n needs a scale with a higher maximum.');
      }
    }
    return problems;
  }

  /// Publishes the draft as a new immutable version. Earlier versions and
  /// every submission made against them are left untouched.
  static AssessmentVersion? publish(String formId, AssessmentVersion draft) {
    final form = formById(formId);
    if (form == null || validate(draft).isNotEmpty) return null;
    final version = draft.copyWith(
      number: (form.current?.number ?? 0) + 1,
      publishedAt: DateTime.now(),
    );
    form.versions.add(version);
    form.draft = null;
    form.visible = true;
    _changed();
    return version;
  }

  static void setVisible(String formId, bool visible) {
    final form = formById(formId);
    if (form == null || form.versions.isEmpty) return;
    form.visible = visible;
    _changed();
  }

  /// Forms with submissions are kept for the record; unpublish them instead.
  static bool canDelete(String formId) {
    final form = formById(formId);
    if (form == null || form.status == AssessmentFormStatus.published) {
      return false;
    }
    return !_submissions.any((s) => s.assessmentId == formId) &&
        !_completions.any((c) => c.endsWith('|$formId'));
  }

  /// Removes the form from active lists and student availability. Versions
  /// and submissions are kept.
  static void archiveForm(String formId) {
    final form = formById(formId);
    if (form == null) return;
    form.archived = true;
    _changed();
  }

  /// Restores an archived form as a Draft. It must be published again before
  /// students can see it.
  static void restoreForm(String formId) {
    final form = formById(formId);
    if (form == null || !form.archived) return;
    form.archived = false;
    form.visible = false;
    _changed();
  }

  static bool deleteForm(String formId) {
    final form = formById(formId);
    if (form == null || !canDelete(formId)) return false;
    _forms = [
      for (final f in _forms)
        if (f.id != formId) f,
    ];
    _changed();
    return true;
  }

  // ---- Submissions -----------------------------------------------------

  static List<AssessmentSubmission> submissionsFor(String assessmentId) => [
    for (final s in _submissions)
      if (s.assessmentId == assessmentId) s,
  ];

  /// A student's own submission. Always null for anonymous evaluations, whose
  /// answers are not linked to anyone.
  static AssessmentSubmission? submissionFor(
    String studentId,
    String assessmentId,
  ) {
    for (final s in _submissions.reversed) {
      if (s.studentId == studentId && s.assessmentId == assessmentId) return s;
    }
    return null;
  }

  static AssessmentSubmission? submissionById(String id) {
    for (final s in _submissions) {
      if (s.id == id) return s;
    }
    return null;
  }

  /// Records a student's submission. A student has one submission per
  /// assessment, so a second attempt is refused instead of overwriting.
  static AssessmentSubmission? submit({
    required String studentId,
    required String assessmentId,
    required int versionNumber,
    required Map<String, FormAnswer> answers,
  }) {
    final form = formById(assessmentId);
    final version = form?.versionByNumber(versionNumber);
    if (form == null || version == null) return null;
    final window = version.evaluation?.availabilityAt(clock());
    if (window != null && window != EvaluationAvailability.open) return null;
    if (hasCompleted(studentId, assessmentId)) return null;
    if (submissionFor(studentId, assessmentId) != null) return null;
    final anonymous = version.evaluation?.anonymous ?? false;
    final now = clock();
    final submission = AssessmentSubmission(
      id: nextId('sub'),
      studentId: anonymous ? anonymousRespondent : studentId,
      assessmentId: assessmentId,
      versionNumber: versionNumber,
      // Anonymous answers keep the date only, so timing cannot identify anyone.
      submittedAt: anonymous ? DateTime(now.year, now.month, now.day) : now,
      answers: answers,
    );
    _submissions = [..._submissions, submission];
    _completions = {..._completions, '$studentId|$assessmentId'};
    _changed();
    return submission;
  }

  /// Score earned for scored questions, or null when scoring is not applicable.
  static int? scoreOf(AssessmentSubmission submission) {
    final version = formById(submission.assessmentId)
        ?.versionByNumber(submission.versionNumber);
    if (version == null || !version.scoringEnabled || version.maxScore == 0) {
      return null;
    }
    var score = 0;
    for (final q in version.questions.where((q) => q.isScorable)) {
      final chosen = submission.answers[q.id]?.choiceIds.toSet() ?? {};
      final correct = q.correctChoiceIds;
      if (chosen.length == correct.length && chosen.containsAll(correct)) {
        score += q.points;
      }
    }
    return score;
  }

  static String resultOf(AssessmentSubmission submission) {
    final version = formById(submission.assessmentId)
        ?.versionByNumber(submission.versionNumber);
    final score = scoreOf(submission);
    if (score != null) return 'Score $score of ${version!.maxScore}';
    if (version?.evaluation != null) return 'Evaluation · not scored';
    return 'Not scored · no interpretation';
  }

  // ---- Student directory records --------------------------------------

  /// Teacher Evaluations assigned to a student, kept apart from the
  /// assessment records. Anonymous evaluations show completion only.
  static List<EvaluationRecordRow> evaluationRecordsFor(
    DemoManagedStudent student,
  ) {
    final rows = <EvaluationRecordRow>[];
    for (final form in _forms) {
      final version = form.current;
      if (form.kind != FormKind.evaluation || version == null) continue;
      final details = version.evaluation;
      final completed = hasCompleted(student.studentId, form.id);
      final assigned =
          form.isStudentVisible && (details?.allows(student.yearLevel) ?? true);
      if (!assigned && !completed) continue;
      rows.add(
        EvaluationRecordRow(
          formId: form.id,
          title: form.title,
          subtitle: [
            if (details != null) details.instructorName,
            if (details != null) details.subjectLabel,
          ].where((p) => p.isNotEmpty).join(' · '),
          completed: completed,
          anonymous: details?.anonymous ?? false,
          submission: submissionFor(student.studentId, form.id),
        ),
      );
    }
    return rows;
  }

  /// Rows for Student Directory → Assessment Records. Titles always come from
  /// the current form, so renames show up here, and completion comes from the
  /// same submissions the response viewer reads.
  static List<AssessmentRecordRow> recordsFor(DemoManagedStudent student) {
    final legacy = {
      for (final record in student.assessments)
        if (_legacyRecordIds[record.title] != null)
          _legacyRecordIds[record.title]!: record.status,
    };
    final rows = <AssessmentRecordRow>[];
    for (final form in _forms) {
      if (form.kind != FormKind.assessment) continue;
      final submission = submissionFor(student.studentId, form.id);
      if (form.versions.isEmpty) continue;
      if (!form.isStudentVisible && submission == null) continue;
      rows.add(
        AssessmentRecordRow(
          formId: form.id,
          title: form.title,
          status: submission != null
              ? 'Completed'
              : (legacy[form.id] == 'In progress'
                    ? 'In progress'
                    : 'Not started'),
          submission: submission,
          result: submission == null ? '—' : resultOf(submission),
        ),
      );
    }
    return rows;
  }

  // ---- Seed data -------------------------------------------------------

  static List<AssessmentForm> _seedForms() {
    return [
      for (final def in StudentAssessmentDemoData.seedAssessments)
        AssessmentForm(
          id: def.id,
          icon: def.icon,
          versions: [
            AssessmentVersion(
              number: 1,
              title: def.title,
              description: def.overview,
              instructions: def.instructions,
              resultNote: def.sampleResult,
              publishedAt: DateTime(2026, 8, 3, 9),
              questions: [
                for (var i = 0; i < def.questions.length; i++)
                  FormQuestion(
                    id: 'q${i + 1}',
                    type: FormQuestionType.multipleChoice,
                    prompt: def.questions[i].prompt,
                    required: false,
                    choices: [
                      for (var c = 0; c < def.questions[i].options.length; c++)
                        FormChoice(
                          id: 'q${i + 1}-c${c + 1}',
                          label: def.questions[i].options[c],
                        ),
                    ],
                  ),
              ],
            ),
          ],
        ),
      ..._seedEvaluations(),
    ];
  }

  static List<AssessmentForm> _seedEvaluations() {
    FormQuestion scale(String id, String prompt) => FormQuestion(
      id: id,
      type: FormQuestionType.linearScale,
      prompt: prompt,
      required: true,
      scaleMin: 1,
      scaleMax: 5,
      scaleMinLabel: 'Strongly disagree',
      scaleMaxLabel: 'Strongly agree',
    );
    List<FormQuestion> questions(String p) => [
      scale('$p-e1', 'The instructor explains lessons clearly.'),
      scale('$p-e2', 'The instructor is prepared for class.'),
      FormQuestion(
        id: '$p-e3',
        type: FormQuestionType.multipleChoice,
        prompt: 'Class sessions start on time.',
        choices: [
          for (final (i, label) in [
            'Always',
            'Usually',
            'Sometimes',
            'Rarely',
          ].indexed)
            FormChoice(id: '$p-e3-c${i + 1}', label: label),
        ],
      ),
      FormQuestion(
        id: '$p-e4',
        type: FormQuestionType.paragraph,
        prompt: 'Comments or suggestions for the instructor.',
      ),
    ];
    const note =
        'Thank you. Your evaluation is recorded in this demo session only.';
    return [
      AssessmentForm(
        id: 'eval-intro-prog',
        kind: FormKind.evaluation,
        icon: Icons.rate_review_outlined,
        versions: [
          AssessmentVersion(
            number: 1,
            title: 'Teacher Evaluation: Introduction to Programming',
            description:
                'Share your experience in this class. Fictional demo form.',
            instructions: 'Rate each statement honestly. Your instructor details are shown for reference and cannot be changed.',
            resultNote: note,
            publishedAt: DateTime(2026, 9, 1, 9),
            questions: questions('ip'),
            evaluation: EvaluationDetails(
              startAt: clock().subtract(const Duration(days: 30)),
              deadlineAt: clock().add(const Duration(days: 60)),
              lastName: 'Dela Cruz',
              givenName: 'Maria',
              idNumber: 'DEMO-INS-101',
              subjectCode: 'CS101',
              subjectTitle: 'Introduction to Programming',
              department: 'College of Computer Studies',
              period: '1st Semester, A.Y. 2026–2027',
            ),
          ),
        ],
      ),
      AssessmentForm(
        id: 'eval-statistics',
        kind: FormKind.evaluation,
        icon: Icons.rate_review_outlined,
        versions: [
          AssessmentVersion(
            number: 1,
            title: 'Anonymous Teacher Evaluation: Statistics',
            description: 'Anonymous feedback. Your answers are not linked to your profile. Fictional demo form.',
            instructions: 'Rate each statement honestly. Guidance Personnel see only combined results.',
            resultNote: note,
            publishedAt: DateTime(2026, 9, 1, 10),
            questions: questions('st'),
            evaluation: EvaluationDetails(
              startAt: clock().subtract(const Duration(days: 14)),
              deadlineAt: clock().add(const Duration(days: 45)),
              lastName: 'Reyes',
              givenName: 'Paolo',
              idNumber: 'DEMO-INS-102',
              subjectCode: 'MATH201',
              subjectTitle: 'Statistics',
              department: 'College of Arts and Sciences',
              period: '2nd Semester, A.Y. 2026–2027',
              anonymous: true,
            ),
          ),
        ],
      ),
    ];
  }

  static Set<String> _seedCompletions(List<AssessmentSubmission> subs) => {
    for (final s in subs)
      if (s.studentId != anonymousRespondent)
        '${s.studentId}|${s.assessmentId}',
    'DEMO-2026-002|eval-statistics',
    'DEMO-2026-003|eval-statistics',
  };

  static List<AssessmentSubmission> _seedEvaluationSubmissions() {
    Map<String, FormAnswer> answers(String p, int a, int b, int c, String t) =>
        {
          '$p-e1': FormAnswer(scaleValue: a),
          '$p-e2': FormAnswer(scaleValue: b),
          '$p-e3': FormAnswer(choiceIds: ['$p-e3-c$c']),
          '$p-e4': FormAnswer(text: t),
        };
    return [
      AssessmentSubmission(
        id: 'seed-DEMO-2026-002-eval-intro-prog',
        studentId: 'DEMO-2026-002',
        assessmentId: 'eval-intro-prog',
        versionNumber: 1,
        submittedAt: DateTime(2026, 10, 12, 14, 5),
        answers: answers('ip', 5, 4, 1, 'Clear examples. (fictional)'),
      ),
      AssessmentSubmission(
        id: 'seed-DEMO-2026-003-eval-intro-prog',
        studentId: 'DEMO-2026-003',
        assessmentId: 'eval-intro-prog',
        versionNumber: 1,
        submittedAt: DateTime(2026, 10, 13, 10, 40),
        answers: answers(
          'ip',
          4,
          4,
          2,
          'More practice sets would help. (fictional)',
        ),
      ),
      AssessmentSubmission(
        id: 'seed-anon-1',
        studentId: anonymousRespondent,
        assessmentId: 'eval-statistics',
        versionNumber: 1,
        submittedAt: DateTime(2026, 10, 14),
        answers: answers('st', 3, 4, 2, 'Slow down on formulas. (fictional)'),
      ),
      AssessmentSubmission(
        id: 'seed-anon-2',
        studentId: anonymousRespondent,
        assessmentId: 'eval-statistics',
        versionNumber: 1,
        submittedAt: DateTime(2026, 10, 14),
        answers: answers('st', 5, 5, 1, 'Helpful consultations. (fictional)'),
      ),
    ];
  }

  // Fictional answers so the demo has submissions to review. They are
  // generated from the original demo records: a student with a Completed
  // record has a submission, everyone else has none.
  static List<AssessmentSubmission> _seedSubmissions(
    List<AssessmentForm> forms,
  ) {
    const knownIndexes = {
      'DEMO-2026-001': [2, 1, 3],
      'DEMO-2026-002': [1, 2, 2],
      'DEMO-2026-003': [3, 3, 1],
    };
    final result = <AssessmentSubmission>[];
    var studentNumber = 0;
    for (final student in GuidanceDashboardDemoData.students) {
      studentNumber++;
      var formNumber = 0;
      for (final form in forms) {
        formNumber++;
        final done = student.assessments.any(
          (r) =>
              _legacyRecordIds[r.title] == form.id && r.status == 'Completed',
        );
        if (!done) continue;
        final version = form.versions.first;
        final known = knownIndexes[student.studentId];
        final answers = <String, FormAnswer>{};
        for (var i = 0; i < version.questions.length; i++) {
          final q = version.questions[i];
          final index = (known != null && i < known.length)
              ? known[i]
              : (studentNumber * 3 + i * 2 + formNumber) % q.choices.length;
          answers[q.id] = FormAnswer(choiceIds: [q.choices[index].id]);
        }
        result.add(
          AssessmentSubmission(
            id: 'seed-${student.studentId}-${form.id}',
            studentId: student.studentId,
            assessmentId: form.id,
            versionNumber: 1,
            submittedAt: DateTime(
              2026,
              10,
              5 + studentNumber + formNumber,
              9 + formNumber,
              15 + studentNumber * 7,
            ),
            answers: answers,
          ),
        );
      }
    }
    return [...result, ..._seedEvaluationSubmissions()];
  }
}
