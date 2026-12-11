import 'package:flutter/material.dart';

import '../../../core/live/evaluation_draft_repository.dart';
import '../../../core/live/assessment_draft_repository.dart';
import '../../../core/live/form_publication_repository.dart';
import '../../../core/live/philippine_time.dart';
import '../../../core/live/live_session.dart';
import '../../../core/live/teacher_directory_repository.dart';
import '../../../shared/widgets/lnu_page_layout.dart';
import '../../../shared/widgets/lnu_shell_scope.dart';
import 'evaluation_management_layout.dart';
import 'assessment_draft_editor_page.dart';
import 'form_sections_editor.dart';
import 'live_form_results_page.dart';
import 'student_form_preview_page.dart';
import 'deadline_picker.dart';

class EvaluationDraftsPage extends StatefulWidget {
  const EvaluationDraftsPage({super.key, this.initialEvaluation = true});

  final bool initialEvaluation;

  @override
  State<EvaluationDraftsPage> createState() => _EvaluationDraftsPageState();
}

class _EvaluationDraftsPageState extends State<EvaluationDraftsPage> {
  late final Stream<List<EvaluationDraft>> _drafts = EvaluationDraftRepository
      .instance
      .watch();
  late final Stream<List<AssessmentDraft>> _assessments =
      AssessmentDraftRepository.instance.watch();
  late final Stream<Map<String, FormPublication>> _publications =
      FormPublicationRepository.instance.watch();

  Future<void> _publish(
    String kind,
    String id,
    List<int> initialYears,
    int version, {
    String assignedDepartment = '',
  }) async {
    final years = initialYears.toSet();
    var deadline = _defaultDeadline(const Duration(days: 30));
    final approved = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          title: Text('Publish $kind'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  kind == 'evaluation'
                      ? 'Assigned department: ${assignedDepartment.isEmpty ? "Not selected" : assignedDepartment}. Assigned years are set in the draft. Publishing creates a new version.'
                      : 'Select the student year levels. Publishing creates a new version.',
                ),
                Wrap(
                  children: [
                    for (var year = 1; year <= 5; year++)
                      FilterChip(
                        label: Text('Year $year'),
                        selected: years.contains(year),
                        onSelected: kind == 'evaluation'
                            ? null
                            : (selected) => update(() {
                                if (selected) {
                                  years.add(year);
                                } else {
                                  years.remove(year);
                                }
                              }),
                      ),
                  ],
                ),
                DeadlinePicker(
                  deadline: deadline,
                  onChanged: (value) => update(() => deadline = value),
                ),
                if (years.isEmpty)
                  const Text(
                    'Select at least one year level in the draft or here.',
                  ),
                if (kind == 'evaluation' && assignedDepartment.isEmpty)
                  const Text(
                    'Select an assigned department in the draft before publishing.',
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed:
                  years.isEmpty ||
                      (kind == 'evaluation' && assignedDepartment.isEmpty) ||
                      !deadline.isAfter(DateTime.now())
                  ? null
                  : () => Navigator.pop(context, true),
              child: const Text('Publish'),
            ),
          ],
        ),
      ),
    );
    if (approved != true) return;
    try {
      await FormPublicationRepository.instance.publish(
        kind: kind,
        draftId: id,
        expectedVersion: version,
        eligibleYears: years.toList()..sort(),
        deadline: deadline,
      );
      _message('$kind published to the assigned year levels.');
    } catch (error) {
      debugPrint('Form publication failed: $error');
      _message('Could not publish: $error');
    }
  }

  Future<void> _changeDeadline(String kind, String id, int version) async {
    var deadline = _defaultDeadline(const Duration(days: 1));
    final approved = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          title: const Text('Extend or reopen deadline'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Set a future deadline in Philippine Standard Time. Existing drafts and submissions are retained.',
                ),
                DeadlinePicker(
                  deadline: deadline,
                  onChanged: (value) => update(() => deadline = value),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: deadline.isAfter(DateTime.now())
                  ? () => Navigator.pop(context, true)
                  : null,
              child: const Text('Save deadline'),
            ),
          ],
        ),
      ),
    );
    if (approved != true) return;
    try {
      await FormPublicationRepository.instance.updateDeadline(
        kind: kind,
        draftId: id,
        expectedVersion: version,
        deadline: deadline,
      );
      _message('Deadline updated without changing responses.');
    } catch (error) {
      debugPrint('Could not update deadline: $error');
      _message('Could not update deadline: $error');
    }
  }

  DateTime _defaultDeadline(Duration offset) {
    final wall = manilaWallTime(DateTime.now().add(offset));
    return manilaInstant(
      wall.year,
      wall.month,
      wall.day,
      wall.hour,
      wall.minute,
    );
  }

  Future<void> _editAssessment([AssessmentDraft? draft]) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => AssessmentDraftEditorPage(draft: draft),
      ),
    );
    if (saved == true) _message('Assessment draft saved.');
  }

  void _message(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _edit([EvaluationDraft? draft]) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => EvaluationDraftEditorPage(draft: draft),
      ),
    );
    if (saved == true) _message('Evaluation draft saved.');
  }

  void _preview(EvaluationDraft draft) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => StudentFormPreviewPage.evaluation(draft),
      ),
    );
  }

  Future<void> _stateAction(
    String kind,
    String id,
    String title,
    int version,
    String action,
  ) async {
    if (action == 'deadline') {
      await _changeDeadline(kind, id, version);
      return;
    }
    if (action == 'delete' ||
        action == 'archive' ||
        action == 'unpublish' ||
        action == 'destroy') {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(
            action == 'destroy'
                ? 'Permanently delete form?'
                : action == 'delete'
                ? 'Move to Trash?'
                : '${action[0].toUpperCase()}${action.substring(1)} form?',
          ),
          content: Text(switch (action) {
            'delete' =>
              'Move "$title" to Trash? It will be hidden from students and can be restored with its previous status and responses.',
            'destroy' =>
              'Permanently delete "$title", all versions, and all student answers? This cannot be undone. Only proceed if deletion complies with your data retention policy.',
            'archive' =>
              'Archive "$title"? It will be hidden from students. All versions and responses are retained.',
            _ =>
              'Unpublish "$title"? Students will no longer see or submit it. All versions and responses are retained.',
          }),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(
                action == 'destroy'
                    ? 'Delete Forever'
                    : action == 'delete'
                    ? 'Move to Trash'
                    : '${action[0].toUpperCase()}${action.substring(1)}',
              ),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
    }
    try {
      await FormPublicationRepository.instance.changeState(
        kind: kind,
        draftId: id,
        expectedVersion: version,
        action: action,
      );
      _message(switch (action) {
        'delete' => 'Form moved to Trash.',
        'restore' => 'Form restored to its previous status.',
        'destroy' => 'Form and responses permanently deleted.',
        'archive' => 'Form archived.',
        'unpublish' => 'Form unpublished.',
        _ => 'Form moved to Draft.',
      });
    } catch (error) {
      debugPrint('Form action failed: $error');
      _message(
        action == 'destroy'
            ? 'Permanent deletion did not finish. Retry Delete Forever from Trash: $error'
            : 'Could not update the form: $error',
      );
    }
  }

  String _copyTitle(String title) {
    const suffix = ' (Copy)';
    final trimmed = title.trim();
    return '${trimmed.length > 150 - suffix.length ? trimmed.substring(0, 150 - suffix.length) : trimmed}$suffix';
  }

  Future<void> _duplicateAssessment(AssessmentDraft draft) async {
    final user = LiveSession.user;
    if (user == null || !user.isGuidance) {
      _message('Your Guidance session has ended. Sign in again.');
      return;
    }
    try {
      await AssessmentDraftRepository.instance.save(
        AssessmentDraft(
          id: '',
          title: _copyTitle(draft.title),
          description: draft.description,
          instructions: draft.instructions,
          categoryId: draft.categoryId,
          questions: draft.questions,
          sections: draft.sections,
          archived: false,
        ),
        authorEmail: user.email,
      );
      _message('Assessment duplicated as a draft.');
    } catch (error) {
      debugPrint('Could not duplicate assessment: $error');
      _message('Could not duplicate the assessment. Check your connection.');
    }
  }

  Future<void> _duplicateEvaluation(EvaluationDraft draft) async {
    final user = LiveSession.user;
    if (user == null || !user.isGuidance) {
      _message('Your Guidance session has ended. Sign in again.');
      return;
    }
    try {
      await EvaluationDraftRepository.instance.save(
        EvaluationDraft(
          id: '',
          title: _copyTitle(draft.title),
          instructor: draft.instructor,
          subject: draft.subject,
          questions: draft.questions,
          teacherCode: draft.teacherCode,
          subjectCode: draft.subjectCode,
          department: draft.department,
          assignedDepartment: draft.assignedDepartment,
          eligibleYears: draft.eligibleYears,
          structuredQuestions: draft.structuredQuestions,
          sections: draft.sections,
          archived: false,
        ),
        authorEmail: user.email,
      );
      _message('Evaluation duplicated as a draft.');
    } catch (error) {
      debugPrint('Could not duplicate evaluation: $error');
      _message('Could not duplicate the evaluation. Check your connection.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: LnuShellScope.hidesAppBar(context)
          ? null
          : AppBar(
              toolbarHeight:
                  96 * (MediaQuery.textScalerOf(context).scale(16) / 16),
              title: const Text(
                'Manage Assessments and Evaluations',
                style: TextStyle(fontSize: 16),
                softWrap: true,
                overflow: TextOverflow.visible,
              ),
            ),
      body: LnuPageLayout(
        maxWidth: 1400,
        child: EvaluationManagementLayout(
          initialEvaluation: widget.initialEvaluation,
          drafts: _drafts,
          onCreate: () => _edit(),
          onEdit: _edit,
          onPreview: _preview,
          onAction: (draft, action, version) => _stateAction(
            'evaluation',
            draft.id,
            draft.title,
            version,
            action,
          ),
          assessments: _assessments,
          onCreateAssessment: () => _editAssessment(),
          onEditAssessment: _editAssessment,
          onAssessmentAction: (draft, action, version) => _stateAction(
            'assessment',
            draft.id,
            draft.title,
            version,
            action,
          ),
          onDuplicateAssessment: _duplicateAssessment,
          onDuplicateEvaluation: _duplicateEvaluation,
          onPreviewAssessment: (draft) => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => StudentFormPreviewPage.assessment(draft),
            ),
          ),
          publications: _publications,
          onPublishEvaluation: (draft, version) => _publish(
            'evaluation',
            draft.id,
            draft.eligibleYears,
            version,
            assignedDepartment: draft.assignedDepartment,
          ),
          onPublishAssessment: (draft, version) =>
              _publish('assessment', draft.id, [1, 2, 3, 4, 5], version),
          onViewResults: (id, kind) => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => LiveFormResultsPage(formId: id, kind: kind),
            ),
          ),
        ),
      ),
    );
  }
}

class EvaluationDraftEditorPage extends StatefulWidget {
  const EvaluationDraftEditorPage({super.key, this.draft});

  final EvaluationDraft? draft;

  @override
  State<EvaluationDraftEditorPage> createState() =>
      _EvaluationDraftEditorPageState();
}

class _EvaluationDraftEditorPageState extends State<EvaluationDraftEditorPage> {
  final _form = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.draft?.title ?? '');
  late final _instructor = TextEditingController(
    text: widget.draft?.instructor ?? '',
  );
  late final _subject = TextEditingController(
    text: widget.draft?.subject ?? '',
  );
  late final _teacherCode = TextEditingController(
    text: widget.draft?.teacherCode ?? '',
  );
  late final _subjectCode = TextEditingController(
    text: widget.draft?.subjectCode ?? '',
  );
  late final _department = TextEditingController(
    text: widget.draft?.department ?? '',
  );
  late final _sections = FormSectionsController(
    questions: widget.draft?.questionDrafts ?? const [],
    sections: widget.draft?.sections ?? const [],
  );
  late final _years = <int>{...?widget.draft?.eligibleYears};
  late String _assignedDepartment = widget.draft?.assignedDepartment ?? '';
  bool _saving = false;
  String? _error;

  Future<void> _selectTeacher() async {
    final chosen =
        await showDialog<
          ({DirectoryTeacher teacher, String code, String subject})
        >(
          context: context,
          builder: (context) => const _TeacherSelectionDialog(),
        );
    if (chosen == null || !mounted) return;
    setState(() {
      _instructor.text = chosen.teacher.name;
      _teacherCode.text = chosen.teacher.code;
      _subject.text = chosen.subject;
      _subjectCode.text = chosen.code;
      _department.text = chosen.teacher.department;
    });
  }

  @override
  void dispose() {
    _title.dispose();
    _instructor.dispose();
    _subject.dispose();
    _teacherCode.dispose();
    _subjectCode.dispose();
    _department.dispose();
    _sections.dispose();
    super.dispose();
  }

  EvaluationDraft _draft() => EvaluationDraft(
    id: widget.draft?.id ?? '',
    title: _title.text,
    instructor: _instructor.text,
    subject: _subject.text,
    questions: widget.draft?.questions ?? '',
    teacherCode: _teacherCode.text,
    subjectCode: _subjectCode.text,
    department: _department.text,
    assignedDepartment: _assignedDepartment,
    eligibleYears: (_years.toList()..sort()),
    structuredQuestions: _sections.toQuestions(),
    sections: _sections.toSections(),
    archived: widget.draft?.archived ?? false,
  );

  Future<void> _save() async {
    if (_saving || !_form.currentState!.validate()) return;
    final problem = _sections.validate();
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    final user = LiveSession.user;
    if (user == null || !user.isGuidance) {
      setState(
        () => _error = 'Your Guidance session has ended. Sign in again.',
      );
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await EvaluationDraftRepository.instance.save(
        _draft(),
        authorEmail: user.email,
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      debugPrint('Could not save evaluation draft: $error');
      if (mounted) {
        setState(
          () => _error =
              'Could not save the draft. Check your connection and try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.draft == null ? 'Create evaluation draft' : 'Edit evaluation',
        ),
      ),
      body: LnuPageLayout(
        maxWidth: 720,
        child: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('This is a private draft. Students cannot access it.'),
              const SizedBox(height: 16),
              TextFormField(
                controller: _title,
                decoration: const InputDecoration(
                  labelText: 'Evaluation title',
                ),
                maxLength: 150,
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Enter a title.'
                    : null,
              ),
              OutlinedButton.icon(
                onPressed: _selectTeacher,
                icon: const Icon(Icons.person_search),
                label: const Text('Select from Teacher Directory'),
              ),
              const Text(
                'Published evaluations cannot be reassigned to a different teacher or subject. Create a new evaluation instead.',
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _instructor,
                decoration: const InputDecoration(labelText: 'Teacher name'),
                maxLength: 150,
              ),
              TextFormField(
                controller: _teacherCode,
                decoration: const InputDecoration(labelText: 'Teacher code/ID'),
                maxLength: 150,
              ),
              TextFormField(
                controller: _subject,
                decoration: const InputDecoration(labelText: 'Subject'),
                maxLength: 150,
              ),
              TextFormField(
                controller: _subjectCode,
                decoration: const InputDecoration(labelText: 'Subject code'),
                maxLength: 150,
              ),
              TextFormField(
                controller: _department,
                decoration: const InputDecoration(
                  labelText: "Teacher's department",
                ),
                maxLength: 150,
              ),
              ValueListenableBuilder(
                valueListenable: LiveSession.roster,
                builder: (context, roster, _) {
                  final departments = {
                    for (final student in roster)
                      if (student.college.trim().isNotEmpty &&
                          student.college == student.college.trim())
                        student.college,
                    if (_assignedDepartment.isNotEmpty) _assignedDepartment,
                  }.toList()..sort();
                  return DropdownButtonFormField<String>(
                    initialValue: _assignedDepartment.isEmpty
                        ? null
                        : _assignedDepartment,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: 'Assign to Department',
                      helperText: departments.isEmpty
                          ? 'No student college values are available.'
                          : 'Matches the student College field exactly.',
                    ),
                    items: [
                      for (final department in departments)
                        DropdownMenuItem(
                          value: department,
                          child: Text(
                            department,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: departments.isEmpty
                        ? null
                        : (value) => setState(() {
                            _assignedDepartment = value ?? '';
                          }),
                  );
                },
              ),
              const SizedBox(height: 12),
              const Text('Assign to year levels'),
              Wrap(
                spacing: 8,
                children: [
                  for (var year = 1; year <= 5; year++)
                    FilterChip(
                      label: Text('Year $year'),
                      selected: _years.contains(year),
                      onSelected: (selected) => setState(() {
                        if (selected) {
                          _years.add(year);
                        } else {
                          _years.remove(year);
                        }
                      }),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              FormSectionsEditor(controller: _sections),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: _saving
                    ? null
                    : () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              StudentFormPreviewPage.evaluation(_draft()),
                        ),
                      ),
                icon: const Icon(Icons.visibility_outlined),
                label: const Text('Preview as Student'),
              ),
              const SizedBox(height: 8),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: Text(_saving ? 'Saving...' : 'Save draft'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class EvaluationDraftPreviewPage extends StatefulWidget {
  const EvaluationDraftPreviewPage({super.key, required this.draft});

  final EvaluationDraft draft;

  @override
  State<EvaluationDraftPreviewPage> createState() =>
      _EvaluationDraftPreviewPageState();
}

class _EvaluationDraftPreviewPageState
    extends State<EvaluationDraftPreviewPage> {
  final Map<int, int> _answers = {};

  @override
  Widget build(BuildContext context) {
    final questions = widget.draft.questionDrafts;
    return Scaffold(
      appBar: AppBar(title: const Text('Preview as student')),
      body: LnuPageLayout(
        maxWidth: 720,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.draft.title,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            if (widget.draft.instructor.isNotEmpty)
              Text('Teacher: ${widget.draft.instructor}'),
            if (widget.draft.teacherCode.isNotEmpty)
              Text('Teacher code/ID: ${widget.draft.teacherCode}'),
            if (widget.draft.subject.isNotEmpty)
              Text('Subject: ${widget.draft.subject}'),
            if (widget.draft.subjectCode.isNotEmpty)
              Text('Subject code: ${widget.draft.subjectCode}'),
            if (widget.draft.department.isNotEmpty)
              Text('Department: ${widget.draft.department}'),
            const SizedBox(height: 8),
            const Text('Preview only. Answers are not saved or submitted.'),
            const SizedBox(height: 16),
            if (questions.isEmpty)
              const Text('No questions have been added to this draft.'),
            for (var index = 0; index < questions.length; index++)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${index + 1}. ${questions[index].prompt}${questions[index].required ? ' *' : ''}',
                      ),
                      const SizedBox(height: 8),
                      if (questions[index].type ==
                          AssessmentQuestionType.linearScale)
                        Wrap(
                          spacing: 8,
                          children: [
                            for (var value = 1; value <= 5; value++)
                              ChoiceChip(
                                label: Text('$value'),
                                selected: _answers[index] == value,
                                onSelected: (_) =>
                                    setState(() => _answers[index] = value),
                              ),
                          ],
                        ),
                      if (questions[index].type ==
                              AssessmentQuestionType.multipleChoice ||
                          questions[index].type ==
                              AssessmentQuestionType.checkboxes ||
                          questions[index].type ==
                              AssessmentQuestionType.dropdown)
                        for (final choice in questions[index].choices.split(
                          '\n',
                        ))
                          if (choice.trim().isNotEmpty)
                            Text('• ${choice.trim()}'),
                      if (questions[index].type ==
                              AssessmentQuestionType.shortAnswer ||
                          questions[index].type ==
                              AssessmentQuestionType.paragraph)
                        const Text('Written response'),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _TeacherSelectionDialog extends StatefulWidget {
  const _TeacherSelectionDialog();

  @override
  State<_TeacherSelectionDialog> createState() =>
      _TeacherSelectionDialogState();
}

class _TeacherSelectionDialogState extends State<_TeacherSelectionDialog> {
  final _search = TextEditingController();
  late final _teachers = TeacherDirectoryRepository.instance.watch();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Select teacher and subject'),
    content: SizedBox(
      width: 540,
      height: (MediaQuery.sizeOf(context).height * .55).clamp(160.0, 480.0),
      child: Column(
        children: [
          TextField(
            controller: _search,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: 'Search teachers or subjects',
              hintText: 'Name or code',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _search.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear teacher search',
                      onPressed: () => setState(_search.clear),
                      icon: const Icon(Icons.clear),
                    ),
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: StreamBuilder<List<DirectoryTeacher>>(
              stream: _teachers,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const Text(
                    'Could not load teachers. Close and try again.',
                  );
                }
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final query = _search.text.trim().toLowerCase();
                final rows = [
                  for (final teacher in snapshot.requireData)
                    for (final subject in teacher.subjects.entries)
                      if ([
                        teacher.name,
                        teacher.code,
                        subject.key,
                        subject.value,
                      ].any((text) => text.toLowerCase().contains(query)))
                        (
                          teacher: teacher,
                          code: subject.key,
                          subject: subject.value,
                        ),
                ];
                if (rows.isEmpty) {
                  return Center(
                    child: Text(
                      query.isEmpty
                          ? 'No teachers in the directory yet.'
                          : 'No teachers or subjects match your search.',
                    ),
                  );
                }
                return ListView.builder(
                  itemCount: rows.length,
                  itemBuilder: (context, index) {
                    final item = rows[index];
                    return Card(
                      child: ListTile(
                        leading: const CircleAvatar(
                          child: Icon(Icons.person_outline),
                        ),
                        title: Text(item.teacher.name),
                        subtitle: Text(
                          '${item.teacher.code} · ${item.teacher.department}\n${item.code} · ${item.subject}',
                        ),
                        isThreeLine: true,
                        onTap: () => Navigator.pop(context, item),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
    ],
  );
}
