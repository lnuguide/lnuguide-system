import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/theme/app_colors.dart';
import '../../../demo/assessment_forms_data.dart';
import '../../../demo/student_assessment_data.dart';
import '../../../demo/student_dashboard_data.dart';
import '../../../shared/widgets/lnu_card.dart';
import '../../../shared/widgets/lnu_page_layout.dart';
import '../../student/presentation/assessment_preview_page.dart';

class _ChoiceState {
  _ChoiceState({required this.id, String label = '', this.correct = false})
    : label = TextEditingController(text: label);

  final String id;
  final TextEditingController label;
  bool correct;
}

class _QuestionState {
  _QuestionState({
    required this.id,
    required this.type,
    String prompt = '',
    this.required = false,
    List<_ChoiceState>? choices,
    this.scaleMin = 1,
    this.scaleMax = 5,
    String minLabel = '',
    String maxLabel = '',
    int points = 0,
  }) : prompt = TextEditingController(text: prompt),
       choices = choices ?? [],
       minLabel = TextEditingController(text: minLabel),
       maxLabel = TextEditingController(text: maxLabel),
       points = TextEditingController(text: points == 0 ? '' : '$points');

  final String id;
  FormQuestionType type;
  final TextEditingController prompt;
  bool required;
  final List<_ChoiceState> choices;
  int scaleMin;
  int scaleMax;
  final TextEditingController minLabel;
  final TextEditingController maxLabel;
  final TextEditingController points;

  void dispose() {
    prompt.dispose();
    minLabel.dispose();
    maxLabel.dispose();
    points.dispose();
    for (final choice in choices) {
      choice.label.dispose();
    }
  }
}

/// Google Forms–style editor. Edits a working draft; nothing reaches students
/// until Publish, and publishing always creates a new version.
class AssessmentEditorPage extends StatefulWidget {
  const AssessmentEditorPage({super.key, required this.formId});

  final String formId;

  @override
  State<AssessmentEditorPage> createState() => _AssessmentEditorPageState();
}

class _AssessmentEditorPageState extends State<AssessmentEditorPage> {
  late final AssessmentForm _form;
  late final TextEditingController _title;
  late final TextEditingController _description;
  late final TextEditingController _instructions;
  late final TextEditingController _resultNote;
  final List<_QuestionState> _questions = [];
  final List<_QuestionState> _removed = [];
  bool _scoring = false;
  bool _dirty = false;

  bool get _isEval => _form.kind == FormKind.evaluation;
  late final TextEditingController _lastName;
  late final TextEditingController _givenName;
  late final TextEditingController _idNumber;
  late final TextEditingController _subjectCode;
  late final TextEditingController _subjectTitle;
  late final TextEditingController _department;
  late final TextEditingController _period;
  final Set<String> _eligibleYears = {};
  bool _anonymous = false;

  // Schedule fields hold Philippine Standard Time wall-clock values. They are
  // converted to UTC instants when the version is built.
  DateTime? _startPst;
  DateTime? _deadlinePst;

  static const _pstOffset = Duration(hours: 8);

  static DateTime? _toPst(DateTime? utc) => utc?.toUtc().add(_pstOffset);

  static DateTime? _fromPst(DateTime? pst) => pst == null
      ? null
      : DateTime.utc(
          pst.year,
          pst.month,
          pst.day,
          pst.hour,
          pst.minute,
        ).subtract(_pstOffset);
  int get _versionNumber => (_form.current?.number ?? 0) + 1;

  @override
  void initState() {
    super.initState();
    _form = AssessmentFormsStore.formById(widget.formId)!;
    final source = _form.latest;
    final eval = source.evaluation ?? const EvaluationDetails();
    _lastName = TextEditingController(text: eval.lastName);
    _givenName = TextEditingController(text: eval.givenName);
    _idNumber = TextEditingController(text: eval.idNumber);
    _subjectCode = TextEditingController(text: eval.subjectCode);
    _subjectTitle = TextEditingController(text: eval.subjectTitle);
    _department = TextEditingController(text: eval.department);
    _period = TextEditingController(text: eval.period);
    _eligibleYears.addAll(eval.eligibleYears);
    _anonymous = eval.anonymous;
    _startPst = _toPst(eval.startAt);
    _deadlinePst = _toPst(eval.deadlineAt);
    if (_isEval && _startPst == null && _deadlinePst == null) {
      final now = _toPst(AssessmentFormsStore.clock())!;
      _startPst = DateTime.utc(now.year, now.month, now.day, 8);
      _deadlinePst = _startPst!.add(const Duration(days: 30, hours: 9));
    }
    _title = TextEditingController(text: source.title);
    _description = TextEditingController(text: source.description);
    _instructions = TextEditingController(text: source.instructions);
    _resultNote = TextEditingController(text: source.resultNote);
    _scoring = source.scoringEnabled;
    for (final q in source.questions) {
      _questions.add(
        _QuestionState(
          id: q.id,
          type: q.type,
          prompt: q.prompt,
          required: q.required,
          scaleMin: q.scaleMin,
          scaleMax: q.scaleMax,
          minLabel: q.scaleMinLabel,
          maxLabel: q.scaleMaxLabel,
          points: q.points,
          choices: [
            for (final c in q.choices)
              _ChoiceState(id: c.id, label: c.label, correct: c.isCorrect),
          ],
        ),
      );
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _instructions.dispose();
    _resultNote.dispose();
    for (final c in [
      _lastName,
      _givenName,
      _idNumber,
      _subjectCode,
      _subjectTitle,
      _department,
      _period,
    ]) {
      c.dispose();
    }
    for (final q in [..._questions, ..._removed]) {
      q.dispose();
    }
    super.dispose();
  }

  void _touch(VoidCallback change) => setState(() {
    change();
    _dirty = true;
  });

  AssessmentVersion _build() {
    return AssessmentVersion(
      number: _versionNumber,
      title: _title.text.trim(),
      description: _description.text.trim(),
      instructions: _instructions.text.trim(),
      resultNote: _resultNote.text.trim().isEmpty
          ? 'Responses are recorded for Guidance review. No interpretation or diagnosis is generated.'
          : _resultNote.text.trim(),
      scoringEnabled: _scoring && !_isEval,
      evaluation: _isEval
          ? EvaluationDetails(
              lastName: _lastName.text.trim(),
              givenName: _givenName.text.trim(),
              idNumber: _idNumber.text.trim(),
              subjectCode: _subjectCode.text.trim(),
              subjectTitle: _subjectTitle.text.trim(),
              department: _department.text.trim(),
              period: _period.text.trim(),
              eligibleYears: [
                for (final y in DemoStudentProfile.yearLevels)
                  if (_eligibleYears.contains(y)) y,
              ],
              anonymous: _anonymous,
              startAt: _fromPst(_startPst),
              deadlineAt: _fromPst(_deadlinePst),
            )
          : null,
      questions: [
        for (final q in _questions)
          FormQuestion(
            id: q.id,
            type: q.type,
            prompt: q.prompt.text.trim(),
            required: q.required,
            scaleMin: q.scaleMin,
            scaleMax: q.scaleMax,
            scaleMinLabel: q.minLabel.text.trim(),
            scaleMaxLabel: q.maxLabel.text.trim(),
            points: _scoring && q.type.hasChoices
                ? (int.tryParse(q.points.text.trim()) ?? 0)
                : 0,
            choices: q.type.hasChoices
                ? [
                    for (final c in q.choices)
                      FormChoice(
                        id: c.id,
                        label: c.label.text.trim(),
                        isCorrect: _scoring && c.correct,
                      ),
                  ]
                : const [],
          ),
      ],
    );
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _saveDraft() {
    AssessmentFormsStore.saveDraft(_form.id, _build());
    setState(() => _dirty = false);
    _snack('Draft saved. Students do not see draft changes.');
  }

  void _preview() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => AssessmentPreviewPage(
          assessment: StudentAssessmentDemoData.fromVersion(
            _form.id,
            _form.icon,
            _build(),
          ),
          recordSubmission: false,
        ),
      ),
    );
  }

  Future<void> _publish() async {
    final version = _build();
    final problems = AssessmentFormsStore.validate(version);
    if (problems.isNotEmpty) {
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Fix these before publishing'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [for (final p in problems) Text('• $p')],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Back to editing'),
            ),
          ],
        ),
      );
      return;
    }
    final existing = AssessmentFormsStore.submissionsFor(_form.id).length;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Publish version $_versionNumber?'),
        content: Text(
          _form.current == null
              ? 'Students will see "${version.title}" in their assessment list. This is demo data in this session only.'
              : 'Students will see the new version. $existing existing ${existing == 1 ? 'submission stays' : 'submissions stay'} linked to the version originally answered and will not change.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Publish'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    AssessmentFormsStore.publish(_form.id, version);
    setState(() => _dirty = false);
    Navigator.of(context)
        .pop('Published "${version.title}" as version $_versionNumber.');
  }

  Future<void> _confirmLeave() async {
    final choice = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Leave without saving?'),
        content: const Text('You have changes that are not saved as a draft.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop('stay'),
            child: const Text('Keep editing'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop('discard'),
            child: const Text('Discard changes'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop('save'),
            child: const Text('Save draft'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (choice == 'save') {
      AssessmentFormsStore.saveDraft(_form.id, _build());
      setState(() => _dirty = false);
      Navigator.of(context).pop();
    } else if (choice == 'discard') {
      setState(() => _dirty = false);
      Navigator.of(context).pop();
    }
  }

  void _addQuestion() {
    _touch(() {
      _questions.add(
        _QuestionState(
          id: AssessmentFormsStore.nextId('q'),
          type: FormQuestionType.multipleChoice,
          choices: _defaultChoices(),
        ),
      );
    });
  }

  List<_ChoiceState> _defaultChoices() => [
    _ChoiceState(id: AssessmentFormsStore.nextId('c'), label: 'Option 1'),
    _ChoiceState(id: AssessmentFormsStore.nextId('c'), label: 'Option 2'),
  ];

  void _duplicate(int index) {
    final src = _questions[index];
    _touch(() {
      _questions.insert(
        index + 1,
        _QuestionState(
          id: AssessmentFormsStore.nextId('q'),
          type: src.type,
          prompt: src.prompt.text,
          required: src.required,
          scaleMin: src.scaleMin,
          scaleMax: src.scaleMax,
          minLabel: src.minLabel.text,
          maxLabel: src.maxLabel.text,
          points: int.tryParse(src.points.text) ?? 0,
          choices: [
            for (final c in src.choices)
              _ChoiceState(
                id: AssessmentFormsStore.nextId('c'),
                label: c.label.text,
                correct: c.correct,
              ),
          ],
        ),
      );
    });
  }

  void _remove(int index) {
    _touch(() => _removed.add(_questions.removeAt(index)));
  }

  void _move(int index, int delta) {
    final target = index + delta;
    if (target < 0 || target >= _questions.length) return;
    _touch(() {
      final item = _questions.removeAt(index);
      _questions.insert(target, item);
    });
  }

  void _changeType(_QuestionState q, FormQuestionType type) {
    _touch(() {
      q.type = type;
      if (type.hasChoices && q.choices.isEmpty) {
        q.choices.addAll(_defaultChoices());
      }
      if (type != FormQuestionType.checkboxes) {
        var seen = false;
        for (final c in q.choices) {
          if (c.correct && seen) c.correct = false;
          seen = seen || c.correct;
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isNew = _form.current == null;
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: 'Back to assessments',
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const Icon(Symbols.arrow_back_rounded),
          ),
          title: Text(
            isNew
                ? (_isEval ? 'New evaluation' : 'New assessment')
                : (_isEval ? 'Edit evaluation' : 'Edit assessment'),
          ),
        ),
        bottomNavigationBar: Material(
          color: palette.surface,
          elevation: 8,
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Wrap(
                alignment: WrapAlignment.end,
                spacing: 10,
                runSpacing: 8,
                children: [
                  TextButton.icon(
                    onPressed: _preview,
                    icon: const Icon(Symbols.visibility_rounded, size: 18),
                    label: const Text('Preview'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _saveDraft,
                    icon: const Icon(Symbols.save_rounded, size: 18),
                    label: const Text('Save draft'),
                  ),
                  FilledButton.icon(
                    onPressed: _publish,
                    icon: const Icon(Symbols.publish_rounded, size: 18),
                    label: Text('Publish v$_versionNumber'),
                  ),
                ],
              ),
            ),
          ),
        ),
        body: LnuPageLayout(
          maxWidth: 820,
          child: Form(
            onChanged: () => _dirty = true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _versionBanner(context, isNew),
                const SizedBox(height: 14),
                LnuCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextFormField(
                        controller: _title,
                        style: Theme.of(context).textTheme.titleLarge,
                        decoration: InputDecoration(
                          labelText: _isEval
                              ? 'Evaluation title'
                              : 'Assessment title',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _description,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'Description',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _instructions,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          labelText: 'Instructions for students',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _resultNote,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'Result message',
                          helperText: 'Shown with each submission. Avoid diagnoses or unsupported interpretations.',
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (!_isEval)
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Scoring'),
                          subtitle: const Text(
                            'Give points to choice questions that have a correct answer.',
                          ),
                          value: _scoring,
                          onChanged: (value) => _touch(() => _scoring = value),
                        ),
                    ],
                  ),
                ),
                if (_isEval) ...[
                  const SizedBox(height: 14),
                  _instructorCard(context),
                ],
                const SizedBox(height: 14),
                for (var i = 0; i < _questions.length; i++) ...[
                  _questionCard(context, i),
                  const SizedBox(height: 12),
                ],
                Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton.icon(
                    onPressed: _addQuestion,
                    icon: const Icon(Symbols.add_rounded, size: 18),
                    label: const Text('Add question'),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Demo Mode: assessments are stored in this session only.',
                  style: TextStyle(color: palette.muted),
                ),
                const SizedBox(height: 12),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _instructorCard(BuildContext context) {
    final palette = context.palette;
    Widget field(TextEditingController c, String label) => SizedBox(
      width: 250,
      child: TextFormField(
        controller: c,
        decoration: InputDecoration(labelText: label),
      ),
    );
    return LnuCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Instructor information',
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            'Students see these details before the questions, and cannot edit them.',
            style: TextStyle(color: palette.muted),
          ),
          const SizedBox(height: 14),
          Text(
            'Name of instructor',
            style: Theme.of(context).textTheme.labelLarge,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              field(_lastName, 'Last name'),
              field(_givenName, 'Given name'),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            'Additional information',
            style: Theme.of(context).textTheme.labelLarge,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              field(_idNumber, "Instructor's ID number"),
              field(_subjectCode, 'Subject code'),
              field(_subjectTitle, 'Subject title'),
              field(_department, "Instructor's college/dept."),
            ],
          ),
          const Divider(height: 32),
          Text(
            'Evaluation period and respondents',
            style: Theme.of(context).textTheme.labelLarge,
          ),
          const SizedBox(height: 8),
          field(_period, 'Evaluation period'),
          const SizedBox(height: 12),
          Text(
            'Submission schedule',
            style: Theme.of(context).textTheme.labelLarge,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              _dateField(context, 'Start date', _startPst, (d) {
                _startPst = _withDate(_startPst, d);
              }),
              _timeField(context, 'Start time', _startPst, (t) {
                _startPst = _withTime(_startPst, t);
              }),
              _dateField(context, 'Deadline date', _deadlinePst, (d) {
                _deadlinePst = _withDate(_deadlinePst, d);
              }),
              _timeField(context, 'Deadline time', _deadlinePst, (t) {
                _deadlinePst = _withTime(_deadlinePst, t);
              }),
              SizedBox(
                width: 260,
                child: InputDecorator(
                  decoration: const InputDecoration(labelText: 'Time zone'),
                  child: const Text('Asia/Manila (PST, UTC+8)'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Submissions are refused outside this window. Demo only: a real system must enforce it on the server.',
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: palette.muted),
          ),
          const SizedBox(height: 12),
          Text(
            'Eligible year levels (none selected means all)',
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: palette.muted),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final year in DemoStudentProfile.yearLevels)
                FilterChip(
                  label: Text(year),
                  selected: _eligibleYears.contains(year),
                  onSelected: (on) => _touch(() {
                    on ? _eligibleYears.add(year) : _eligibleYears.remove(year);
                  }),
                ),
            ],
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Anonymous responses'),
            subtitle: const Text(
              'Answers are never linked to a student. Guidance sees combined results only.',
            ),
            value: _anonymous,
            onChanged: (value) => _touch(() => _anonymous = value),
          ),
        ],
      ),
    );
  }

  DateTime _withDate(DateTime? base, DateTime d) =>
      DateTime.utc(d.year, d.month, d.day, base?.hour ?? 8, base?.minute ?? 0);

  DateTime _withTime(DateTime? base, TimeOfDay t) {
    final b = base ?? _toPst(AssessmentFormsStore.clock())!;
    return DateTime.utc(b.year, b.month, b.day, t.hour, t.minute);
  }

  Widget _dateField(
    BuildContext context,
    String label,
    DateTime? value,
    void Function(DateTime) onPicked,
  ) {
    final now = _toPst(AssessmentFormsStore.clock())!;
    return SizedBox(
      width: 260,
      child: InkWell(
        onTap: () async {
          final picked = await showDatePicker(
            context: context,
            initialDate: value ?? now,
            firstDate: DateTime(now.year - 1),
            lastDate: DateTime(now.year + 3),
          );
          if (picked != null) _touch(() => onPicked(picked));
        },
        child: InputDecorator(
          decoration: InputDecoration(
            labelText: label,
            suffixIcon: const Icon(Symbols.calendar_today_rounded, size: 18),
          ),
          child: Text(
            value == null
                ? 'Select date'
                : MaterialLocalizations.of(context).formatMediumDate(value),
          ),
        ),
      ),
    );
  }

  Widget _timeField(
    BuildContext context,
    String label,
    DateTime? value,
    void Function(TimeOfDay) onPicked,
  ) {
    return SizedBox(
      width: 260,
      child: InkWell(
        onTap: () async {
          final picked = await showTimePicker(
            context: context,
            initialTime: TimeOfDay(
              hour: value?.hour ?? 8,
              minute: value?.minute ?? 0,
            ),
          );
          if (picked != null) _touch(() => onPicked(picked));
        },
        child: InputDecorator(
          decoration: InputDecoration(
            labelText: label,
            suffixIcon: const Icon(Symbols.schedule_rounded, size: 18),
          ),
          child: Text(
            value == null
                ? 'Select time'
                : MaterialLocalizations.of(context).formatTimeOfDay(
                    TimeOfDay(hour: value.hour, minute: value.minute),
                  ),
          ),
        ),
      ),
    );
  }

  Widget _versionBanner(BuildContext context, bool isNew) {
    final palette = context.palette;
    final submissions = AssessmentFormsStore.submissionsFor(_form.id).length;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.primary.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: palette.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Symbols.info_rounded, color: palette.primary, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              isNew
                  ? 'This is a draft. Students see it only after you publish.'
                  : 'Version ${_form.current!.number} is live. Publishing saves these edits as version $_versionNumber. $submissions existing ${submissions == 1 ? 'submission stays' : 'submissions stay'} linked to the version originally answered.',
            ),
          ),
        ],
      ),
    );
  }

  Widget _questionCard(BuildContext context, int index) {
    final q = _questions[index];
    final palette = context.palette;
    return LnuCard(
      key: ValueKey(q.id),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Question ${index + 1}',
            style: Theme.of(context).textTheme.labelLarge
                ?.copyWith(color: palette.primary, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: q.prompt,
            maxLines: null,
            decoration: const InputDecoration(labelText: 'Question text'),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<FormQuestionType>(
            key: ValueKey('${q.id}-${q.type.name}'),
            initialValue: q.type,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Question type'),
            items: [
              for (final type in FormQuestionType.values)
                DropdownMenuItem(value: type, child: Text(type.label)),
            ],
            onChanged: (type) {
              if (type != null) _changeType(q, type);
            },
          ),
          const SizedBox(height: 12),
          if (q.type.hasChoices) ..._choiceEditors(q),
          if (q.type == FormQuestionType.linearScale) _scaleEditor(q),
          if (q.type.isText)
            Text(
              q.type == FormQuestionType.shortAnswer
                  ? 'Students type a short answer.'
                  : 'Students type a longer answer.',
              style: TextStyle(color: palette.muted),
            ),
          const Divider(height: 24),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              if (_scoring && q.type.hasChoices)
                SizedBox(
                  width: 96,
                  child: TextFormField(
                    controller: q.points,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Points'),
                  ),
                ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Required'),
                  Switch(
                    value: q.required,
                    onChanged: (v) => _touch(() => q.required = v),
                  ),
                ],
              ),
              IconButton(
                tooltip: 'Move question up',
                onPressed: index == 0 ? null : () => _move(index, -1),
                icon: const Icon(Symbols.arrow_upward_rounded),
              ),
              IconButton(
                tooltip: 'Move question down',
                onPressed: index == _questions.length - 1
                    ? null
                    : () => _move(index, 1),
                icon: const Icon(Symbols.arrow_downward_rounded),
              ),
              IconButton(
                tooltip: 'Duplicate question',
                onPressed: () => _duplicate(index),
                icon: const Icon(Symbols.content_copy_rounded),
              ),
              IconButton(
                tooltip: 'Delete question',
                onPressed: _questions.length == 1 ? null : () => _remove(index),
                icon: const Icon(Symbols.delete_rounded),
              ),
            ],
          ),
        ],
      ),
    );
  }

  List<Widget> _choiceEditors(_QuestionState q) {
    final palette = context.palette;
    final multi = q.type == FormQuestionType.checkboxes;
    return [
      for (var i = 0; i < q.choices.length; i++)
        Padding(
          key: ValueKey(q.choices[i].id),
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            children: [
              Icon(
                q.type == FormQuestionType.dropdown
                    ? Symbols.arrow_drop_down_circle_rounded
                    : (multi
                          ? Symbols.check_box_outline_blank_rounded
                          : Symbols.radio_button_unchecked_rounded),
                color: palette.muted,
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextFormField(
                  controller: q.choices[i].label,
                  decoration: InputDecoration(
                    labelText: 'Option ${i + 1}',
                    isDense: true,
                  ),
                ),
              ),
              if (_scoring)
                IconButton(
                  tooltip: q.choices[i].correct
                      ? 'Unmark correct answer'
                      : 'Mark as correct answer',
                  onPressed: () => _touch(() {
                    final now = !q.choices[i].correct;
                    if (!multi) {
                      for (final c in q.choices) {
                        c.correct = false;
                      }
                    }
                    q.choices[i].correct = now;
                  }),
                  icon: Icon(
                    q.choices[i].correct
                        ? Symbols.check_circle_rounded
                        : Symbols.check_circle_outline_rounded,
                    color: q.choices[i].correct ? AppColors.success : null,
                  ),
                ),
              IconButton(
                tooltip: 'Remove option',
                onPressed: q.choices.length <= 2
                    ? null
                    : () => _touch(() => q.choices.removeAt(i)),
                icon: const Icon(Symbols.close_rounded),
              ),
            ],
          ),
        ),
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: () => _touch(
            () => q.choices.add(
              _ChoiceState(
                id: AssessmentFormsStore.nextId('c'),
                label: 'Option ${q.choices.length + 1}',
              ),
            ),
          ),
          icon: const Icon(Symbols.add_rounded, size: 18),
          label: const Text('Add option'),
        ),
      ),
    ];
  }

  Widget _scaleEditor(_QuestionState q) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
              width: 120,
              child: DropdownButtonFormField<int>(
                key: ValueKey('${q.id}-min-${q.scaleMin}'),
                initialValue: q.scaleMin,
                decoration: const InputDecoration(labelText: 'From'),
                items: const [
                  DropdownMenuItem(value: 0, child: Text('0')),
                  DropdownMenuItem(value: 1, child: Text('1')),
                ],
                onChanged: (v) => _touch(() => q.scaleMin = v ?? 1),
              ),
            ),
            SizedBox(
              width: 120,
              child: DropdownButtonFormField<int>(
                key: ValueKey('${q.id}-max-${q.scaleMax}'),
                initialValue: q.scaleMax,
                decoration: const InputDecoration(labelText: 'To'),
                items: [
                  for (var v = 2; v <= 10; v++)
                    DropdownMenuItem(value: v, child: Text('$v')),
                ],
                onChanged: (v) => _touch(() => q.scaleMax = v ?? 5),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: q.minLabel,
          decoration: InputDecoration(
            labelText: 'Label for ${q.scaleMin} (optional)',
          ),
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: q.maxLabel,
          decoration: InputDecoration(
            labelText: 'Label for ${q.scaleMax} (optional)',
          ),
        ),
      ],
    );
  }
}
