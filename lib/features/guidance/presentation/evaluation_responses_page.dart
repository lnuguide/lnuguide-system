import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/theme/app_colors.dart';

import '../../../demo/assessment_forms_data.dart';
import '../../../demo/enrollment_verification_data.dart';
import '../../../demo/guidance_dashboard_data.dart';
import '../../../shared/widgets/lnu_card.dart';
import '../../../shared/widgets/lnu_page_layout.dart';
import '../../../shared/widgets/lnu_section_header.dart';
import 'assessment_responses_pages.dart';

class _Group {
  _Group(this.form, this.version);

  final AssessmentForm form;
  final AssessmentVersion version;
  final List<AssessmentSubmission> submissions = [];
}

/// Teacher Evaluation responses. Filters by evaluation, instructor, subject
/// and period, shows combined summaries, and lists individual answers only for
/// evaluations that are not anonymous. Evaluation results are never mixed
/// with student assessment scores.
class EvaluationResponsesPage extends StatefulWidget {
  const EvaluationResponsesPage({super.key, this.formId});

  /// Preselects one evaluation. Null starts with every evaluation.
  final String? formId;

  @override
  State<EvaluationResponsesPage> createState() =>
      _EvaluationResponsesPageState();
}

class _EvaluationResponsesPageState extends State<EvaluationResponsesPage> {
  String? _formId;
  String? _instructor;
  String? _subject;
  String? _period;

  @override
  void initState() {
    super.initState();
    _formId = widget.formId;
  }

  List<_Group> _groups() {
    final groups = <String, _Group>{};
    for (final form in AssessmentFormsStore.formsOf(FormKind.evaluation)) {
      if (_formId != null && form.id != _formId) continue;
      for (final version in form.versions) {
        final d = version.evaluation;
        if (d == null) continue;
        if (_instructor != null && d.instructorName != _instructor) continue;
        if (_subject != null && d.subjectLabel != _subject) continue;
        if (_period != null && d.period != _period) continue;
        groups['${form.id}|${version.number}'] = _Group(form, version);
      }
    }
    for (final form in AssessmentFormsStore.formsOf(FormKind.evaluation)) {
      for (final s in AssessmentFormsStore.submissionsFor(form.id)) {
        groups['${form.id}|${s.versionNumber}']?.submissions.add(s);
      }
    }
    return [
      for (final g in groups.values)
        if (g.submissions.isNotEmpty) g,
    ];
  }

  List<String> _options(String Function(EvaluationDetails) pick) {
    final values = <String>{};
    for (final form in AssessmentFormsStore.formsOf(FormKind.evaluation)) {
      for (final v in form.versions) {
        final d = v.evaluation;
        if (d != null && pick(d).isNotEmpty) values.add(pick(d));
      }
    }
    return values.toList()..sort();
  }

  Widget _filter(
    String label,
    String? value,
    List<String> options,
    ValueChanged<String?> onChanged, {
    Map<String, String> labels = const {},
  }) {
    return SizedBox(
      width: 230,
      child: DropdownButtonFormField<String?>(
        initialValue: value,
        isExpanded: true,
        decoration: InputDecoration(labelText: label),
        items: [
          const DropdownMenuItem<String?>(value: null, child: Text('All')),
          for (final o in options)
            DropdownMenuItem<String?>(
              value: o,
              child: Text(labels[o] ?? o, overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: onChanged,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AssessmentFormsStore.revision,
      builder: (context, _) {
        final palette = context.palette;
        final forms = AssessmentFormsStore.formsOf(FormKind.evaluation);
        final groups = _groups();
        final total = groups.fold<int>(
          0,
          (sum, g) => sum + g.submissions.length,
        );
        return Scaffold(
          appBar: AppBar(
            leading: IconButton(
              tooltip: 'Back to evaluations',
              onPressed: () => Navigator.of(context).maybePop(),
              icon: const Icon(Symbols.arrow_back_rounded),
            ),
            title: const Text('Evaluation responses'),
          ),
          body: LnuPageLayout(
            maxWidth: 1000,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                LnuSectionHeader(
                  title: 'Teacher evaluation responses',
                  description:
                      '$total ${total == 1 ? 'response' : 'responses'} match the filters.',
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    _filter(
                      'Evaluation',
                      _formId,
                      [for (final f in forms) f.id],
                      (v) => setState(() => _formId = v),
                      labels: {for (final f in forms) f.id: f.title},
                    ),
                    _filter(
                      'Instructor',
                      _instructor,
                      _options((d) => d.instructorName),
                      (v) => setState(() => _instructor = v),
                    ),
                    _filter(
                      'Subject',
                      _subject,
                      _options((d) => d.subjectLabel),
                      (v) => setState(() => _subject = v),
                    ),
                    _filter(
                      'Evaluation period',
                      _period,
                      _options((d) => d.period),
                      (v) => setState(() => _period = v),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                if (groups.isEmpty)
                  const LnuCard(
                    child: Text('No evaluation responses match these filters.'),
                  )
                else
                  for (final group in groups) ...[
                    _GroupCard(group: group),
                    const SizedBox(height: 14),
                  ],
                Text(
                  'Demo Mode: fictional evaluation responses. Evaluation results are kept separate from student assessment records and are never scored as assessments.',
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

class _GroupCard extends StatelessWidget {
  const _GroupCard({required this.group});

  final _Group group;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final d = group.version.evaluation!;
    final theme = Theme.of(context);
    return LnuCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  group.version.title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Chip(
                avatar: Icon(
                  d.anonymous
                      ? Symbols.visibility_off_rounded
                      : Symbols.person_rounded,
                  size: 16,
                ),
                label: Text(d.anonymous ? 'Anonymous' : 'Named responses'),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          Text(
            '${d.instructorName} · ${d.subjectLabel} · ${d.period} · Version ${group.version.number}',
            style: TextStyle(color: palette.muted),
          ),
          const SizedBox(height: 4),
          Text(
            '${group.submissions.length} ${group.submissions.length == 1 ? 'response' : 'responses'}',
            style: theme.textTheme.labelLarge,
          ),
          const Divider(height: 24),
          Text('Summary', style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          for (final q in group.version.questions) ...[
            _QuestionSummary(question: q, submissions: group.submissions),
            const SizedBox(height: 12),
          ],
          const Divider(height: 24),
          if (d.anonymous)
            Row(
              children: [
                Icon(Symbols.lock_rounded, size: 18, color: palette.muted),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Individual answers are hidden because this evaluation is anonymous. Dates show the day only.',
                    style: TextStyle(color: palette.muted),
                  ),
                ),
              ],
            )
          else ...[
            Text('Individual responses', style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            for (final s in group.submissions) _NamedRow(submission: s),
          ],
        ],
      ),
    );
  }
}

class _NamedRow extends StatelessWidget {
  const _NamedRow({required this.submission});

  final AssessmentSubmission submission;

  @override
  Widget build(BuildContext context) {
    DemoManagedStudent? student;
    for (final s in GuidanceDashboardDemoData.students) {
      if (s.studentId == submission.studentId) student = s;
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 16,
        runSpacing: 6,
        children: [
          SizedBox(
            width: 200,
            child: Text(
              '${student?.fullName ?? submission.studentId} · ${submission.studentId}',
            ),
          ),
          Text(
            EnrollmentVerificationDemoData.formatDateTime(
              submission.submittedAt,
            ),
          ),
          TextButton.icon(
            onPressed: () => openStudentResponses(context, submission),
            icon: const Icon(Symbols.visibility_rounded, size: 18),
            label: const Text('View Responses'),
          ),
        ],
      ),
    );
  }
}

class _QuestionSummary extends StatelessWidget {
  const _QuestionSummary({required this.question, required this.submissions});

  final FormQuestion question;
  final List<AssessmentSubmission> submissions;

  Widget _bar(BuildContext context, String label, int count, int total) {
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        children: [
          SizedBox(
            width: 130,
            child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: total == 0 ? 0 : count / total,
                minHeight: 8,
                backgroundColor: palette.border,
                color: palette.primary,
              ),
            ),
          ),
          SizedBox(width: 36, child: Text('$count', textAlign: TextAlign.end)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final answers = [
      for (final s in submissions)
        if (s.answers[question.id] case final a? when !a.isEmpty) a,
    ];
    final theme = Theme.of(context);
    final children = <Widget>[];
    switch (question.type) {
      case FormQuestionType.linearScale:
        final values = [
          for (final a in answers)
            if (a.scaleValue != null) a.scaleValue!,
        ];
        final avg = values.isEmpty
            ? null
            : values.reduce((a, b) => a + b) / values.length;
        children.add(
          Text(
            avg == null
                ? 'No answers'
                : 'Average ${avg.toStringAsFixed(2)} of ${question.scaleMax}',
            style: TextStyle(color: context.palette.muted),
          ),
        );
        for (var v = question.scaleMin; v <= question.scaleMax; v++) {
          children.add(
            _bar(
              context,
              '$v',
              values.where((x) => x == v).length,
              values.length,
            ),
          );
        }
      case FormQuestionType.shortAnswer || FormQuestionType.paragraph:
        children.add(
          Text(
            answers.isEmpty
                ? 'No written answers'
                : '${answers.length} written ${answers.length == 1 ? 'answer' : 'answers'}',
            style: TextStyle(color: context.palette.muted),
          ),
        );
        for (final a in answers) {
          children.add(
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text('• ${a.text}'),
            ),
          );
        }
      default:
        for (final c in question.choices) {
          children.add(
            _bar(
              context,
              c.label,
              answers.where((a) => a.choiceIds.contains(c.id)).length,
              answers.length,
            ),
          );
        }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          question.prompt,
          style: theme.textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        ...children,
      ],
    );
  }
}
