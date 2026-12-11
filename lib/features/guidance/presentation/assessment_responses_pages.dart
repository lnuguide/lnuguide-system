import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/theme/app_colors.dart';
import '../../../demo/assessment_forms_data.dart';
import '../../../demo/enrollment_verification_data.dart';
import '../../../demo/guidance_dashboard_data.dart';
import '../../../shared/widgets/lnu_card.dart';
import '../../../shared/widgets/lnu_page_layout.dart';
import '../../../shared/widgets/lnu_section_header.dart';

DemoManagedStudent? _studentById(String id) {
  for (final student in GuidanceDashboardDemoData.students) {
    if (student.studentId == id) return student;
  }
  return null;
}

String _formatDate(DateTime? value) =>
    EnrollmentVerificationDemoData.formatDateTime(value);

void openStudentResponses(BuildContext context, AssessmentSubmission sub) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (context) => StudentResponsesPage(submissionId: sub.id),
    ),
  );
}

/// Read-only viewer for one submitted response set. It renders the version
/// the student answered, so later edits to the assessment never change it.
class StudentResponsesPage extends StatelessWidget {
  const StudentResponsesPage({super.key, required this.submissionId});

  final String submissionId;

  @override
  Widget build(BuildContext context) {
    final submission = AssessmentFormsStore.submissionById(submissionId);
    final form = submission == null
        ? null
        : AssessmentFormsStore.formById(submission.assessmentId);
    final version = submission == null
        ? null
        : form?.versionByNumber(submission.versionNumber);
    final student = submission == null
        ? null
        : _studentById(submission.studentId);

    final isEval = version?.evaluation != null;
    final blocked = version?.evaluation?.anonymous ?? false;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back',
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Symbols.arrow_back_rounded),
        ),
        title: Text(isEval ? 'Evaluation response' : 'Student responses'),
      ),
      body: LnuPageLayout(
        maxWidth: 860,
        child: blocked
            ? const LnuCard(
                child: Text(
                  'This evaluation is anonymous. Individual answers are not available; use the combined summary instead.',
                ),
              )
            : submission == null || version == null || student == null
            ? const LnuCard(
                child: Text('This response set could not be found.'),
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _ResponseHeader(
                    student: student,
                    version: version,
                    title: form!.title,
                    submission: submission,
                  ),
                  const SizedBox(height: 16),
                  for (var i = 0; i < version.questions.length; i++) ...[
                    _QuestionResponse(
                      number: i + 1,
                      question: version.questions[i],
                      answer: submission.answers[version.questions[i].id],
                      showScoring: version.scoringEnabled,
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (!isEval) ...[
                    _ResultCard(submission: submission, version: version),
                    const SizedBox(height: 12),
                  ],
                  _ConfidentialNotice(evaluation: isEval),
                ],
              ),
      ),
    );
  }
}

class _ResponseHeader extends StatelessWidget {
  const _ResponseHeader({
    required this.student,
    required this.version,
    required this.title,
    required this.submission,
  });

  final DemoManagedStudent student;
  final AssessmentVersion version;
  final String title;
  final AssessmentSubmission submission;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final renamed = version.title != title;
    Widget fact(String label, String value) => Padding(
      padding: const EdgeInsets.only(right: 28, top: 10),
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
            value,
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );

    return LnuCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              Chip(
                avatar: const Icon(Symbols.lock_rounded, size: 16),
                label: const Text('Read-only'),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          if (renamed)
            Text(
              'Titled "${version.title}" when this student answered.',
              style: TextStyle(color: palette.muted),
            ),
          Wrap(
            children: [
              fact('Student', student.fullName),
              fact('Student ID', student.studentId),
              fact('Assessment version', 'Version ${version.number}'),
              fact('Submitted', _formatDate(submission.submittedAt)),
              fact('Status', 'Completed'),
              if (version.evaluation != null) ...[
                fact('Instructor', version.evaluation!.instructorName),
                fact('Subject', version.evaluation!.subjectLabel),
                fact('Period', version.evaluation!.period),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _QuestionResponse extends StatelessWidget {
  const _QuestionResponse({
    required this.number,
    required this.question,
    required this.answer,
    required this.showScoring,
  });

  final int number;
  final FormQuestion question;
  final FormAnswer? answer;
  final bool showScoring;

  bool get _answered => answer != null && !answer!.isEmpty;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final theme = Theme.of(context);
    final scored = showScoring && question.isScorable;
    final correct =
        scored &&
        (answer?.choiceIds.toSet().length ==
            question.correctChoiceIds.length) &&
        (answer?.choiceIds.toSet().containsAll(question.correctChoiceIds) ??
            false);

    return Semantics(
      container: true,
      label: 'Question $number. ${question.prompt}',
      child: LnuCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    '$number. ${question.prompt}',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      height: 1.35,
                    ),
                  ),
                ),
                if (scored)
                  Padding(
                    padding: const EdgeInsets.only(left: 12),
                    child: Text(
                      '${correct ? question.points : 0} / ${question.points} pts',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: correct ? AppColors.success : palette.muted,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '${question.type.label}${question.required ? ' · Required' : ''}',
              style: theme.textTheme.bodySmall?.copyWith(color: palette.muted),
            ),
            const SizedBox(height: 12),
            if (question.type.hasChoices)
              ..._choiceRows(context)
            else if (question.type == FormQuestionType.linearScale)
              _scaleRow(context)
            else
              _textAnswer(context),
            if (!_answered && !question.type.isText) ...[
              const SizedBox(height: 8),
              Text(
                'Not answered',
                style: TextStyle(
                  color: palette.muted,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ],
            if (answer?.recordedLabel != null &&
                answer!.recordedLabel!.isNotEmpty) ...[
              const SizedBox(height: 8),
              _recorded(context, answer!.recordedLabel!),
            ],
          ],
        ),
      ),
    );
  }

  Widget _recorded(BuildContext context, String label) {
    final palette = context.palette;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: palette.primary.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: palette.primary),
      ),
      child: Text('Recorded answer: $label'),
    );
  }

  List<Widget> _choiceRows(BuildContext context) {
    final palette = context.palette;
    final chosen = answer?.choiceIds.toSet() ?? <String>{};
    final multi = question.type == FormQuestionType.checkboxes;
    return [
      for (final choice in question.choices)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Semantics(
            selected: chosen.contains(choice.id),
            label:
                '${choice.label}${chosen.contains(choice.id) ? ', selected answer' : ''}${showScoring && choice.isCorrect ? ', correct answer' : ''}',
            excludeSemantics: true,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              decoration: BoxDecoration(
                color: chosen.contains(choice.id)
                    ? palette.primary.withValues(alpha: 0.08)
                    : null,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: chosen.contains(choice.id)
                      ? palette.primary
                      : palette.border,
                  width: chosen.contains(choice.id) ? 1.5 : 1,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    chosen.contains(choice.id)
                        ? (multi
                              ? Symbols.check_box_rounded
                              : Symbols.radio_button_checked_rounded)
                        : (multi
                              ? Symbols.check_box_outline_blank_rounded
                              : Symbols.radio_button_unchecked_rounded),
                    size: 20,
                    color: chosen.contains(choice.id)
                        ? palette.primary
                        : palette.muted,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      choice.label,
                      style: TextStyle(
                        fontWeight: chosen.contains(choice.id)
                            ? FontWeight.w700
                            : FontWeight.w400,
                      ),
                    ),
                  ),
                  if (showScoring && choice.isCorrect)
                    const Padding(
                      padding: EdgeInsets.only(left: 8),
                      child: Text(
                        'Correct answer',
                        style: TextStyle(
                          color: AppColors.success,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
    ];
  }

  Widget _scaleRow(BuildContext context) {
    final palette = context.palette;
    final selected = answer?.scaleValue;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (var v = question.scaleMin; v <= question.scaleMax; v++)
              Semantics(
                selected: selected == v,
                label:
                    'Scale value $v${selected == v ? ', selected answer' : ''}',
                excludeSemantics: true,
                child: Container(
                  width: 40,
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: selected == v ? palette.primary : null,
                    border: Border.all(
                      color: selected == v ? palette.primary : palette.border,
                      width: 1.5,
                    ),
                  ),
                  child: Text(
                    '$v',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: selected == v ? Colors.white : null,
                    ),
                  ),
                ),
              ),
          ],
        ),
        if (question.scaleMinLabel.isNotEmpty ||
            question.scaleMaxLabel.isNotEmpty) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  question.scaleMinLabel,
                  style: TextStyle(color: palette.muted, fontSize: 12),
                ),
              ),
              Expanded(
                child: Text(
                  question.scaleMaxLabel,
                  textAlign: TextAlign.end,
                  style: TextStyle(color: palette.muted, fontSize: 12),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _textAnswer(BuildContext context) {
    final palette = context.palette;
    final text = answer?.text?.trim() ?? '';
    return Container(
      width: double.infinity,
      constraints: BoxConstraints(
        minHeight: question.type == FormQuestionType.paragraph ? 72 : 0,
      ),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: palette.border),
      ),
      child: text.isEmpty
          ? Text(
              'Not answered',
              style: TextStyle(
                color: palette.muted,
                fontStyle: FontStyle.italic,
              ),
            )
          : SelectableText(text),
    );
  }
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({required this.submission, required this.version});

  final AssessmentSubmission submission;
  final AssessmentVersion version;

  @override
  Widget build(BuildContext context) {
    final score = AssessmentFormsStore.scoreOf(submission);
    return LnuCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const LnuSectionHeader(title: 'Result'),
          const SizedBox(height: 8),
          Text(
            score == null
                ? 'No score for this assessment.'
                : 'Score: $score of ${version.maxScore}',
            style: Theme.of(context).textTheme.titleSmall
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(version.resultNote),
        ],
      ),
    );
  }
}

class _ConfidentialNotice extends StatelessWidget {
  const _ConfidentialNotice({this.evaluation = false});

  final bool evaluation;

  @override
  Widget build(BuildContext context) {
    return Text(
      evaluation
          ? 'Demo Mode: fictional evaluation responses, kept separate from assessment records and visible to Guidance Personnel only. Answers are read-only here.'
          : 'Demo Mode: fictional responses, visible to Guidance Personnel only. Answers are read-only here and are not validated psychological interpretations or diagnoses.',
      style: TextStyle(color: context.palette.muted),
    );
  }
}

/// Manage Assessments → View Responses. Lists everyone who submitted one
/// assessment and opens the same viewer used from the Students Directory.
class AssessmentSubmissionsPage extends StatelessWidget {
  const AssessmentSubmissionsPage({super.key, required this.assessmentId});

  final String assessmentId;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AssessmentFormsStore.revision,
      builder: (context, _) {
        final form = AssessmentFormsStore.formById(assessmentId);
        final subs = AssessmentFormsStore.submissionsFor(assessmentId);
        final palette = context.palette;
        return Scaffold(
          appBar: AppBar(
            leading: IconButton(
              tooltip: 'Back to assessments',
              onPressed: () => Navigator.of(context).maybePop(),
              icon: const Icon(Symbols.arrow_back_rounded),
            ),
            title: Text(
              form?.title ?? 'Responses',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          body: LnuPageLayout(
            maxWidth: 1000,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                LnuSectionHeader(
                  title: 'Student responses',
                  description:
                      '${subs.length} of ${GuidanceDashboardDemoData.students.length} students have submitted.',
                ),
                const SizedBox(height: 16),
                if (subs.isEmpty)
                  const LnuCard(child: Text('No students have submitted yet.'))
                else
                  for (final sub in subs) ...[
                    _SubmissionRow(submission: sub),
                    const SizedBox(height: 10),
                  ],
                const SizedBox(height: 8),
                Text(
                  'Demo Mode: fictional submissions. Opening a response is read-only.',
                  style: TextStyle(color: palette.muted),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SubmissionRow extends StatelessWidget {
  const _SubmissionRow({required this.submission});

  final AssessmentSubmission submission;

  @override
  Widget build(BuildContext context) {
    final student = _studentById(submission.studentId);
    final palette = context.palette;
    return LnuCard(
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 16,
        runSpacing: 10,
        children: [
          SizedBox(
            width: 220,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  student?.fullName ?? submission.studentId,
                  style: Theme.of(context).textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                Text(
                  submission.studentId,
                  style: TextStyle(color: palette.muted, fontSize: 12),
                ),
              ],
            ),
          ),
          SizedBox(
            width: 170,
            child: Text(
              '${_formatDate(submission.submittedAt)}\nVersion ${submission.versionNumber}',
            ),
          ),
          SizedBox(
            width: 170,
            child: Text(AssessmentFormsStore.resultOf(submission)),
          ),
          OutlinedButton.icon(
            onPressed: () => openStudentResponses(context, submission),
            icon: const Icon(Symbols.visibility_rounded, size: 18),
            label: const Text('View Responses'),
          ),
        ],
      ),
    );
  }
}
