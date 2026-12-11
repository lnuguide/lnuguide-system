import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/theme/app_colors.dart';
import '../../../demo/assessment_forms_data.dart';
import '../../../demo/student_assessment_data.dart';
import '../../../shared/widgets/lnu_button.dart';
import '../../../shared/widgets/lnu_card.dart';
import '../../../shared/widgets/lnu_likert_scale.dart';
import '../../../shared/widgets/lnu_page_layout.dart';
import '../../../shared/widgets/lnu_section_header.dart';
import '../../../shared/widgets/lnu_shell_scope.dart';

enum _AssessmentStage { overview, questions, review, result }

class AssessmentPreviewPage extends StatefulWidget {
  const AssessmentPreviewPage({
    super.key,
    required this.assessment,
    this.recordSubmission = true,
  });

  final DemoAssessmentDefinition assessment;

  /// Guidance previews of drafts pass false so nothing reaches the shared
  /// submission records.
  final bool recordSubmission;

  @override
  State<AssessmentPreviewPage> createState() => _AssessmentPreviewPageState();
}

const _multiSeparator = '\u001F';

List<String> _selectedValues(String? value) =>
    value == null || value.isEmpty ? const [] : value.split(_multiSeparator);

String? _displayAnswer(String? value) =>
    value == null || value.isEmpty ? null : _selectedValues(value).join(', ');

class _AssessmentPreviewPageState extends State<AssessmentPreviewPage> {
  final Map<int, String> _answers = {};
  final Map<int, TextEditingController> _textControllers = {};
  _AssessmentStage _stage = _AssessmentStage.overview;
  int _currentQuestion = 0;
  bool _recorded = false;

  DemoAssessmentDefinition get _assessment => widget.assessment;
  int get _questionCount => _assessment.questions.length;

  /// Phones use tighter cards and one type step smaller headings so the form
  /// fits at its normal size instead of looking zoomed in.
  bool get _compact => MediaQuery.sizeOf(context).width < 700;

  @override
  void dispose() {
    for (final controller in _textControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  List<int> get _missingRequired => [
    for (var i = 0; i < _questionCount; i++)
      if (_assessment.questions[i].required && _answers[i] == null) i,
  ];

  String _hint(DemoAssessmentQuestion question) => switch (question.type) {
    FormQuestionType.checkboxes => 'Select all that apply',
    FormQuestionType.shortAnswer => 'Short answer',
    FormQuestionType.paragraph => 'Write your answer',
    FormQuestionType.linearScale => 'Choose one value on the scale',
    FormQuestionType.dropdown => 'Choose one response',
    FormQuestionType.multipleChoice => 'Select one response',
  };

  void _setAnswer(int index, String? value) {
    setState(() {
      if (value == null || value.trim().isEmpty) {
        _answers.remove(index);
      } else {
        _answers[index] = value;
      }
    });
  }

  Widget _buildInput(DemoAssessmentQuestion question, String? selected) {
    final index = _currentQuestion;
    switch (question.type) {
      case FormQuestionType.multipleChoice:
        return Column(
          children: [
            for (final option in question.options)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _AnswerOption(
                  label: option,
                  selected: selected == option,
                  onTap: () => _setAnswer(index, option),
                ),
              ),
          ],
        );
      case FormQuestionType.checkboxes:
        final chosen = _selectedValues(selected);
        return Column(
          children: [
            for (final option in question.options)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _AnswerOption(
                  label: option,
                  multi: true,
                  selected: chosen.contains(option),
                  onTap: () {
                    final next = chosen.contains(option)
                        ? chosen.where((o) => o != option)
                        : question.options.where(
                            (o) => o == option || chosen.contains(o),
                          );
                    _setAnswer(index, next.join(_multiSeparator));
                  },
                ),
              ),
          ],
        );
      case FormQuestionType.dropdown:
        return DropdownButtonFormField<String>(
          key: ValueKey('dropdown-${question.id}-$index'),
          initialValue: question.options.contains(selected) ? selected : null,
          isExpanded: true,
          hint: const Text('Choose'),
          decoration: const InputDecoration(labelText: 'Your answer'),
          items: [
            for (final option in question.options)
              DropdownMenuItem(value: option, child: Text(option)),
          ],
          onChanged: (value) => _setAnswer(index, value),
        );
      case FormQuestionType.linearScale:
        return _ScaleInput(
          question: question,
          selected: int.tryParse(selected ?? ''),
          onChanged: (value) => _setAnswer(index, '$value'),
        );
      case FormQuestionType.shortAnswer:
      case FormQuestionType.paragraph:
        final controller = _textControllers.putIfAbsent(
          index,
          () => TextEditingController(text: selected ?? ''),
        );
        return TextField(
          controller: controller,
          maxLines: question.type == FormQuestionType.paragraph ? 5 : 1,
          decoration: InputDecoration(
            labelText: 'Your answer',
            alignLabelWithHint: question.type == FormQuestionType.paragraph,
          ),
          onChanged: (value) => _setAnswer(index, value),
        );
    }
  }

  /// Converts the on-screen answers into stored answers keyed by question id.
  Map<String, FormAnswer> _toFormAnswers() {
    final result = <String, FormAnswer>{};
    for (var i = 0; i < _questionCount; i++) {
      final raw = _answers[i];
      if (raw == null) continue;
      final question = _assessment.questions[i];
      switch (question.type) {
        case FormQuestionType.shortAnswer:
        case FormQuestionType.paragraph:
          result[question.id] = FormAnswer(text: raw);
        case FormQuestionType.linearScale:
          result[question.id] = FormAnswer(scaleValue: int.tryParse(raw));
        case FormQuestionType.multipleChoice:
        case FormQuestionType.dropdown:
        case FormQuestionType.checkboxes:
          final form = AssessmentFormsStore.formById(_assessment.id);
          final stored = form
              ?.versionByNumber(_assessment.versionNumber)
              ?.questionById(question.id);
          final labels = _selectedValues(raw);
          final ids = <String>[];
          final unmatched = <String>[];
          for (final label in labels) {
            final match = stored?.choices.where((c) => c.label == label);
            if (match != null && match.isNotEmpty) {
              ids.add(match.first.id);
            } else {
              unmatched.add(label);
            }
          }
          result[question.id] = FormAnswer(
            choiceIds: ids,
            recordedLabel: unmatched.isEmpty ? null : unmatched.join(', '),
          );
      }
    }
    return result;
  }

  Future<void> _confirmSubmit() async {
    final missing = _missingRequired;
    if (missing.isNotEmpty) {
      final first = missing.first;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              '${missing.length} required ${missing.length == 1 ? 'question needs' : 'questions need'} an answer. Question ${first + 1} is unanswered.',
            ),
          ),
        );
      _showQuestion(first);
      return;
    }
    final unanswered = _questionCount - _answers.length;
    final shouldSubmit = await showDialog<bool>(
      context: context,
      barrierDismissible: MediaQuery.sizeOf(context).width < 1000,
      builder: (context) => AlertDialog(
        title: const Text('Finish sample assessment?'),
        content: Text(
          unanswered == 0
              ? 'Your answers stay in this demo session only. Nothing is sent to a server.'
              : 'You have $unanswered unanswered ${unanswered == 1 ? 'question' : 'questions'}. You may still finish this sample preview. Nothing is sent to a server.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Keep reviewing'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Finish preview'),
          ),
        ],
      ),
    );

    if (shouldSubmit == true && mounted) {
      if (widget.recordSubmission && _blockedMessage != null) {
        // The window closed while the student was answering.
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(_blockedMessage!)));
        setState(() => _stage = _AssessmentStage.overview);
        return;
      }
      if (widget.recordSubmission) {
        // Refused (null) when this student already has a submission, so a
        // repeat run never overwrites the original answers.
        _recorded =
            AssessmentFormsStore.submit(
              studentId: AssessmentFormsStore.demoStudentId,
              assessmentId: _assessment.id,
              versionNumber: _assessment.versionNumber,
              answers: _toFormAnswers(),
            ) !=
            null;
      }
      setState(() => _stage = _AssessmentStage.result);
    }
  }

  /// Why a student cannot start right now. Null when allowed, and always null
  /// in Guidance previews.
  String? get _blockedMessage {
    final details = _assessment.evaluation;
    if (details == null || !widget.recordSubmission) return null;
    if (AssessmentFormsStore.hasCompleted(
      AssessmentFormsStore.demoStudentId,
      _assessment.id,
    )) {
      return 'You have already submitted this evaluation.';
    }
    return switch (details.availabilityAt(AssessmentFormsStore.clock())) {
      EvaluationAvailability.upcoming =>
        'This evaluation opens on ${formatPst(details.startAt)}.',
      EvaluationAvailability.closed =>
        'This evaluation closed on ${formatPst(details.deadlineAt)}. New submissions are not accepted.',
      EvaluationAvailability.open => null,
    };
  }

  void _startAssessment() {
    setState(() {
      _stage = _AssessmentStage.questions;
      _currentQuestion = 0;
    });
  }

  void _showQuestion(int index) {
    setState(() {
      _currentQuestion = index;
      _stage = _AssessmentStage.questions;
    });
  }

  void _openReview() {
    setState(() => _stage = _AssessmentStage.review);
  }

  @override
  Widget build(BuildContext context) {
    final isEval = _assessment.evaluation != null;
    final preview = !widget.recordSubmission;
    final atOverview = _stage == _AssessmentStage.overview;
    // Inside the phone shell the single shell bar already shows the page title
    // and back action, so this page must not stack a second bar on top of it.
    final inShell = LnuShellScope.hidesAppBar(context);
    return Scaffold(
      appBar: inShell
          ? null
          : AppBar(
              leading: IconButton(
                tooltip: preview && atOverview
                    ? (isEval
                          ? 'Back to Teacher Evaluations'
                          : 'Back to Student Assessments')
                    : 'Back to assessments',
                onPressed: _handleBack,
                icon: const Icon(Symbols.arrow_back_rounded),
              ),
              title: Text(
                atOverview
                    ? (preview
                          ? (isEval
                                ? 'Evaluation Preview'
                                : 'Assessment Preview')
                          : 'Assessment overview')
                    : _assessment.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              actions: const [
                Padding(
                  padding: EdgeInsets.only(right: 16),
                  child: Center(child: _DemoBadge()),
                ),
              ],
            ),
      body: LnuPageLayout(
        maxWidth: 820,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 180),
          child: switch (_stage) {
            _AssessmentStage.overview => _buildOverview(context),
            _AssessmentStage.questions => _buildQuestion(context),
            _AssessmentStage.review => _buildReview(context),
            _AssessmentStage.result => _buildResult(context),
          },
        ),
      ),
    );
  }

  void _handleBack() {
    if (_stage == _AssessmentStage.questions) {
      if (_currentQuestion > 0) {
        setState(() => _currentQuestion--);
      } else {
        setState(() => _stage = _AssessmentStage.overview);
      }
      return;
    }
    if (_stage == _AssessmentStage.review) {
      setState(() => _stage = _AssessmentStage.questions);
      return;
    }
    Navigator.of(context).maybePop();
  }

  Widget _buildOverview(BuildContext context) {
    // The shell bar already carries the assessment title, so mobile pages add
    // only the stage label instead of repeating the page title.
    final inShell = LnuShellScope.hidesAppBar(context);
    return Column(
      key: const ValueKey('assessment-overview'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (inShell) ...[
          const LnuSectionHeader(title: 'Assessment overview'),
          const SizedBox(height: 16),
        ],
        _AssessmentHero(assessment: _assessment),
        const SizedBox(height: 20),
        if (_assessment.evaluation != null) ...[
          _InstructorCard(details: _assessment.evaluation!),
          const SizedBox(height: 16),
        ],
        LnuCard(
          padding: EdgeInsets.all(_compact ? 16 : 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const LnuSectionHeader(
                title: 'Instructions',
                description: 'Before you begin',
              ),
              const SizedBox(height: 12),
              Text(_assessment.instructions),
              const SizedBox(height: 18),
              const _DemoNotice(),
              if (_blockedMessage != null) ...[
                const SizedBox(height: 12),
                Text(
                  _blockedMessage!,
                  style: TextStyle(
                    color: context.palette.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              LnuButton(
                label: _assessment.evaluation == null
                    ? 'Start assessment preview'
                    : 'Start evaluation',
                icon: Symbols.play_arrow_rounded,
                expand: true,
                onPressed: _blockedMessage == null ? _startAssessment : null,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildQuestion(BuildContext context) {
    final question = _assessment.questions[_currentQuestion];
    final selectedAnswer = _answers[_currentQuestion];
    final isLastQuestion = _currentQuestion == _questionCount - 1;
    final progress = (_currentQuestion + 1) / _questionCount;
    final compactButtons = MediaQuery.sizeOf(context).width < 360;
    // Web only. The personality prompts are first-person statements, so an
    // agreement scale fits. The other modules keep their existing options.
    final useLikert =
        MediaQuery.sizeOf(context).width >= 1000 &&
        _assessment.id == 'personality' &&
        question.type == FormQuestionType.multipleChoice;

    return Column(
      key: const ValueKey('assessment-question'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Question ${_currentQuestion + 1} of $_questionCount',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            Text(
              '${(progress * 100).round()}%',
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: context.palette.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        LinearProgressIndicator(
          value: progress,
          minHeight: 8,
          borderRadius: BorderRadius.circular(8),
        ),
        const SizedBox(height: 20),
        LnuCard(
          padding: EdgeInsets.all(_compact ? 16 : 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!_compact) ...[
                Text(
                  _assessment.title,
                  style: Theme.of(context).textTheme.labelLarge
                      ?.copyWith(color: context.palette.primary),
                ),
                const SizedBox(height: 14),
              ],
              Text(
                question.prompt,
                style:
                    (_compact
                            ? Theme.of(context).textTheme.titleMedium
                            : Theme.of(context).textTheme.titleLarge)
                        ?.copyWith(height: 1.35),
              ),
              const SizedBox(height: 8),
              Text(
                '${question.required ? 'Required' : 'Sample question'} · ${_hint(question)}',
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: context.palette.muted),
              ),
              const SizedBox(height: 18),
              if (useLikert)
                LnuLikertScale(
                  selected: selectedAnswer,
                  onChanged: (value) =>
                      setState(() => _answers[_currentQuestion] = value),
                )
              else
                _buildInput(question, selectedAnswer),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 10,
          children: [
            OutlinedButton.icon(
              onPressed: _currentQuestion == 0
                  ? null
                  : () => setState(() => _currentQuestion--),
              icon: const Icon(Symbols.arrow_back_rounded, size: 18),
              label: const Text('Previous'),
              style: compactButtons
                  ? OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                    )
                  : null,
            ),
            if (isLastQuestion)
              FilledButton.icon(
                onPressed: _openReview,
                icon: const Icon(Symbols.fact_check_rounded, size: 18),
                label: const Text('Review answers'),
                style: compactButtons
                    ? FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                      )
                    : null,
              )
            else
              FilledButton.icon(
                onPressed: () => setState(() => _currentQuestion++),
                icon: const Icon(Symbols.arrow_forward_rounded, size: 18),
                label: const Text('Next'),
                style: compactButtons
                    ? FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                      )
                    : null,
              ),
          ],
        ),
        const SizedBox(height: 16),
        const _DemoNotice(),
      ],
    );
  }

  Widget _buildReview(BuildContext context) {
    final unanswered = _questionCount - _answers.length;

    return Column(
      key: const ValueKey('assessment-review'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Review your answers',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 6),
        Text(
          'Check your sample responses before finishing. Tap a question to edit it.',
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(color: context.palette.muted),
        ),
        const SizedBox(height: 16),
        if (unanswered > 0) ...[
          _ReviewNotice(
            message:
                '$unanswered ${unanswered == 1 ? 'question is' : 'questions are'} unanswered. You can still finish the preview.',
          ),
          const SizedBox(height: 12),
        ],
        for (var index = 0; index < _questionCount; index++) ...[
          _ReviewQuestionCard(
            number: index + 1,
            prompt: _assessment.questions[index].prompt,
            answer: _displayAnswer(_answers[index]),
            onTap: () => _showQuestion(index),
          ),
          const SizedBox(height: 10),
        ],
        const SizedBox(height: 8),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 10,
          children: [
            OutlinedButton.icon(
              onPressed: () => setState(() {
                _stage = _AssessmentStage.questions;
                _currentQuestion = _questionCount - 1;
              }),
              icon: const Icon(Symbols.arrow_back_rounded, size: 18),
              label: const Text('Back to questions'),
            ),
            FilledButton.icon(
              onPressed: _confirmSubmit,
              icon: const Icon(Symbols.check_rounded, size: 18),
              label: const Text('Finish preview'),
            ),
          ],
        ),
        const SizedBox(height: 16),
        const _DemoNotice(),
      ],
    );
  }

  Widget _buildResult(BuildContext context) {
    return Column(
      key: const ValueKey('assessment-result'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LnuCard(
          padding: EdgeInsets.all(_compact ? 16 : 20),
          child: Column(
            children: [
              Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  color: AppColors.success.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Symbols.check_circle_rounded,
                  size: 38,
                  color: AppColors.success,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                _assessment.evaluation == null
                    ? 'Sample assessment complete'
                    : 'Evaluation complete',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              if (!_compact) ...[
                const SizedBox(height: 8),
                Text(
                  _assessment.title,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(color: context.palette.primary),
                ),
              ],
              const SizedBox(height: 20),
              _ResultRow(
                label: 'Questions answered',
                value: '${_answers.length} of $_questionCount',
              ),
              const Divider(height: 24),
              _ResultRow(
                label: 'Completion status',
                value: _answers.length == _questionCount
                    ? 'Complete'
                    : 'Preview finished',
              ),
              const SizedBox(height: 18),
              if (widget.recordSubmission) ...[
                Text(
                  _recorded
                      ? (_assessment.evaluation?.anonymous ?? false
                            ? 'Your answers were added to this demo session without your name.'
                            : 'Your answers were added to this demo session so Guidance can review them.')
                      : 'You already have a submission for this assessment, so your original answers were kept.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: context.palette.muted),
                ),
                const SizedBox(height: 12),
              ],
              Text(
                _assessment.sampleResult,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: context.palette.muted),
              ),
              const SizedBox(height: 20),
              const _DemoNotice(),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: () => Navigator.of(context).maybePop(),
                icon: const Icon(Symbols.arrow_back_rounded),
                label: const Text('Return to assessments'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _InstructorCard extends StatelessWidget {
  const _InstructorCard({required this.details});

  final EvaluationDetails details;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    Widget fact(String label, String value, double width) => SizedBox(
      width: width,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: palette.muted),
          ),
          const SizedBox(height: 2),
          Text(
            value.isEmpty ? '—' : value,
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );

    return LnuCard(
      padding: EdgeInsets.all(MediaQuery.sizeOf(context).width < 700 ? 16 : 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const LnuSectionHeader(
            title: 'Instructor information',
            description: 'Read-only. Set by Guidance.',
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              const gap = 24.0;
              final columns = constraints.maxWidth >= 560 ? 3 : 2;
              final cell =
                  (constraints.maxWidth - gap * (columns - 1)) / columns;
              final full = constraints.maxWidth;
              return Wrap(
                spacing: gap,
                runSpacing: 14,
                children: [
                  fact('Last name', details.lastName, cell),
                  fact('Given name', details.givenName, cell),
                  fact("Instructor's ID number", details.idNumber, cell),
                  fact('Subject code', details.subjectCode, cell),
                  fact('Subject title', details.subjectTitle, full),
                  fact("Instructor's college/dept.", details.department, full),
                  fact('Evaluation period', details.period, full),
                  fact('Opens', formatPst(details.startAt), cell),
                  fact('Deadline', formatPst(details.deadlineAt), cell),
                ],
              );
            },
          ),
          if (details.anonymous) ...[
            const SizedBox(height: 12),
            Text(
              'This evaluation is anonymous. Your answers are not linked to your profile.',
              style: TextStyle(color: palette.muted),
            ),
          ],
        ],
      ),
    );
  }
}

class _AssessmentHero extends StatelessWidget {
  const _AssessmentHero({required this.assessment});

  final DemoAssessmentDefinition assessment;

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 700;
    return LnuCard(
      padding: EdgeInsets.all(compact ? 16 : 20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: context.palette.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              assessment.icon,
              color: context.palette.primary,
              size: 27,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!compact) ...[
                  Text(
                    assessment.title,
                    style: Theme.of(context).textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                ],
                Text(
                  assessment.overview,
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(color: context.palette.muted),
                ),
                const SizedBox(height: 14),
                const Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _MetadataChip(
                      icon: Symbols.list_alt_rounded,
                      label: '10 sample questions',
                    ),
                    _MetadataChip(
                      icon: Symbols.timer_rounded,
                      label: 'About 5 minutes',
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MetadataChip extends StatelessWidget {
  const _MetadataChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Chip(
      avatar: Icon(icon, size: 16, color: context.palette.primary),
      label: Text(label),
      visualDensity: VisualDensity.compact,
      side: BorderSide.none,
      backgroundColor: context.palette.background,
    );
  }
}

class _AnswerOption extends StatelessWidget {
  const _AnswerOption({
    required this.label,
    required this.selected,
    required this.onTap,
    this.multi = false,
  });

  final String label;
  final bool selected;
  final bool multi;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected
            ? context.palette.primary.withValues(alpha: 0.06)
            : context.palette.surface,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: selected
                    ? context.palette.primary
                    : context.palette.border,
                width: selected ? 1.5 : 1,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  multi
                      ? (selected
                            ? Symbols.check_box_rounded
                            : Symbols.check_box_outline_blank_rounded)
                      : (selected
                            ? Symbols.radio_button_checked_rounded
                            : Symbols.radio_button_unchecked_rounded),
                  color: selected
                      ? context.palette.primary
                      : colorScheme.onSurfaceVariant,
                  size: 20,
                ),
                const SizedBox(width: 12),
                Expanded(child: Text(label)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ScaleInput extends StatelessWidget {
  const _ScaleInput({
    required this.question,
    required this.selected,
    required this.onChanged,
  });

  final DemoAssessmentQuestion question;
  final int? selected;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final values = [
      for (var v = question.scaleMin; v <= question.scaleMax; v++) v,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final value in values)
              Semantics(
                button: true,
                selected: selected == value,
                label: 'Scale value $value',
                child: InkWell(
                  borderRadius: BorderRadius.circular(24),
                  onTap: () => onChanged(value),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    width: 44,
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: selected == value
                          ? palette.primary
                          : palette.surface,
                      border: Border.all(
                        color: selected == value
                            ? palette.primary
                            : palette.border,
                        width: 1.5,
                      ),
                    ),
                    child: Text(
                      '$value',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: selected == value ? Colors.white : null,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        if (question.scaleMinLabel.isNotEmpty ||
            question.scaleMaxLabel.isNotEmpty) ...[
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text(
                  question.scaleMinLabel,
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: palette.muted),
                ),
              ),
              Expanded(
                child: Text(
                  question.scaleMaxLabel,
                  textAlign: TextAlign.end,
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: palette.muted),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _ReviewQuestionCard extends StatelessWidget {
  const _ReviewQuestionCard({
    required this.number,
    required this.prompt,
    required this.answer,
    required this.onTap,
  });

  final int number;
  final String prompt;
  final String? answer;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return LnuCard(
      padding: EdgeInsets.zero,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              radius: 16,
              backgroundColor: answer == null
                  ? context.palette.border
                  : AppColors.success.withValues(alpha: 0.1),
              child: Text(
                '$number',
                style: TextStyle(
                  color: answer == null
                      ? context.palette.muted
                      : AppColors.success,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(prompt, style: Theme.of(context).textTheme.bodyMedium),
                  const SizedBox(height: 5),
                  Text(
                    answer ?? 'Not answered',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: answer == null
                          ? context.palette.muted
                          : context.palette.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Symbols.edit_rounded, size: 18),
          ],
        ),
      ),
    );
  }
}

class _ResultRow extends StatelessWidget {
  const _ResultRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(color: context.palette.muted),
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: Theme.of(context).textTheme.titleSmall
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}

class _ReviewNotice extends StatelessWidget {
  const _ReviewNotice({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF7E6),
        border: Border.all(color: const Color(0xFFE9D5A1)),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(message, style: const TextStyle(color: AppColors.darkText)),
    );
  }
}

class _DemoNotice extends StatelessWidget {
  const _DemoNotice();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF7E6),
        border: Border.all(color: const Color(0xFFE9D5A1)),
        borderRadius: BorderRadius.circular(10),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Symbols.info_rounded, color: AppColors.darkMaroon, size: 19),
          SizedBox(width: 9),
          Expanded(
            child: Text(
              'Demo Mode: questions, responses, and sample results are for UI demonstration only, are not validated psychological interpretations, and are not submitted or saved.',
              style: TextStyle(color: AppColors.darkText),
            ),
          ),
        ],
      ),
    );
  }
}

class _DemoBadge extends StatelessWidget {
  const _DemoBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF3D6),
        borderRadius: BorderRadius.circular(20),
      ),
      child: const Text(
        'DEMO',
        style: TextStyle(
          color: AppColors.darkMaroon,
          fontWeight: FontWeight.w700,
          fontSize: 11,
        ),
      ),
    );
  }
}
