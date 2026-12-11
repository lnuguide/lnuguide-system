import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/theme/app_colors.dart';
import '../../../demo/assessment_forms_data.dart';
import '../../../demo/guidance_dashboard_data.dart';
import '../../../demo/student_assessment_data.dart';
import '../../../shared/widgets/lnu_card.dart';
import '../../../shared/widgets/lnu_page_layout.dart';
import '../../../shared/widgets/lnu_shell_scope.dart';
import '../../student/presentation/assessment_preview_page.dart';
import 'assessment_editor_page.dart';
import 'assessment_evaluation_tabs.dart';
import 'assessment_responses_pages.dart';
import 'evaluation_responses_page.dart';
import 'guidance_page_banner.dart';

enum _StatusFilter {
  all('All'),
  published('Published'),
  drafts('Drafts'),
  archived('Archived');

  const _StatusFilter(this.label);
  final String label;

  bool matches(AssessmentForm form) => switch (this) {
    _StatusFilter.all => !form.archived,
    _StatusFilter.published => form.status == AssessmentFormStatus.published,
    _StatusFilter.drafts => form.status == AssessmentFormStatus.draft,
    _StatusFilter.archived => form.archived,
  };
}

/// Manage Assessments and Evaluations: compact lists of Student Assessments and
/// Teacher Evaluations with status, submissions and actions. Editing happens
/// in [AssessmentEditorPage]. The selected tab and filter live in this page's
/// state, so they survive visits to Edit, Preview and View Responses.
class AssessmentManagementPreviewPage extends StatefulWidget {
  const AssessmentManagementPreviewPage({super.key});

  @override
  State<AssessmentManagementPreviewPage> createState() =>
      _AssessmentManagementPreviewPageState();
}

class _AssessmentManagementPreviewPageState
    extends State<AssessmentManagementPreviewPage> {
  FormKind _kind = FormKind.assessment;
  _StatusFilter _filter = _StatusFilter.all;

  bool get _isEval => _kind == FormKind.evaluation;
  String get _noun => _isEval ? 'evaluation' : 'assessment';

  void _toast(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _edit(BuildContext context, String formId) async {
    final message = await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(
        builder: (context) => AssessmentEditorPage(formId: formId),
      ),
    );
    if (message != null && mounted) _toast(message);
  }

  Future<void> _create(BuildContext context) async {
    final form = AssessmentFormsStore.createForm(kind: _kind);
    await _edit(context, form.id);
  }

  void _preview(BuildContext context, AssessmentForm form) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => AssessmentPreviewPage(
          assessment: StudentAssessmentDemoData.fromDraft(form),
          recordSubmission: false,
        ),
      ),
    );
  }

  void _responses(BuildContext context, AssessmentForm form) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => form.kind == FormKind.evaluation
            ? EvaluationResponsesPage(formId: form.id)
            : AssessmentSubmissionsPage(assessmentId: form.id),
      ),
    );
  }

  Future<void> _menu(
    BuildContext context,
    AssessmentForm form,
    String action,
  ) async {
    final label = form.kind == FormKind.evaluation
        ? 'Evaluation'
        : 'Assessment';
    switch (action) {
      case 'unpublish':
        AssessmentFormsStore.setVisible(form.id, false);
        _toast('$label moved to Drafts. Students can no longer see it.');
      case 'republish':
        AssessmentFormsStore.setVisible(form.id, true);
        _toast('$label published again.');
      case 'discard':
        AssessmentFormsStore.discardDraft(form.id);
        _toast('Unpublished edits discarded.');
      case 'duplicate':
        final copy = AssessmentFormsStore.duplicateForm(form.id);
        if (copy != null) _toast('Copy created as a Draft: ${copy.title}.');
      case 'archive':
        AssessmentFormsStore.archiveForm(form.id);
        _toast('$label archived. Responses and versions are kept.');
      case 'restore':
        AssessmentFormsStore.restoreForm(form.id);
        _toast('$label restored as a Draft. Publish it again for students.');
      case 'delete':
        await _delete(context, form);
    }
  }

  Future<void> _delete(BuildContext context, AssessmentForm form) async {
    final title = _title(form);
    if (!AssessmentFormsStore.canDelete(form.id)) {
      final archive = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Cannot delete'),
          content: Text(
            '"$title" is published or has submissions, so it cannot be permanently deleted. Archive it instead to keep the records.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Archive instead'),
            ),
          ],
        ),
      );
      if (archive == true) {
        AssessmentFormsStore.archiveForm(form.id);
        _toast('"$title" archived.');
      }
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Delete "$title"?'),
        content: const Text(
          'This unused draft has no submissions. Deleting it is permanent.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok == true && AssessmentFormsStore.deleteForm(form.id)) {
      _toast('"$title" deleted.');
    }
  }

  Widget _toolbar(BuildContext context, bool wide) {
    final filters = Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final f in _StatusFilter.values)
          ChoiceChip(
            label: Text(f.label),
            selected: _filter == f,
            visualDensity: VisualDensity.compact,
            onSelected: (_) => setState(() => _filter = f),
          ),
      ],
    );
    final create = FilledButton.icon(
      onPressed: () => _create(context),
      icon: const Icon(Symbols.add_rounded, size: 18),
      label: Text(_isEval ? 'Create Evaluation' : 'Create Assessment'),
    );
    if (wide) {
      return Row(
        children: [
          Expanded(child: filters),
          const SizedBox(width: 12),
          create,
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Align(alignment: Alignment.centerRight, child: create),
        const SizedBox(height: 10),
        filters,
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final web = LnuShellScope.hidesAppBar(context);
    return Scaffold(
      appBar: web
          ? null
          : AppBar(
              toolbarHeight:
                  96 * (MediaQuery.textScalerOf(context).scale(16) / 16),
              leading: IconButton(
                tooltip: 'Back to dashboard',
                onPressed: () => Navigator.of(context).maybePop(),
                icon: const Icon(Icons.arrow_back),
              ),
              title: const Text(
                'Manage Assessments and Evaluations',
                style: TextStyle(fontSize: 16),
                softWrap: true,
                overflow: TextOverflow.visible,
              ),
            ),
      body: LnuPageLayout(
        maxWidth: 1120,
        child: ListenableBuilder(
          listenable: AssessmentFormsStore.revision,
          builder: (context, _) {
            final forms = [
              for (final f in AssessmentFormsStore.formsOf(_kind))
                if (_filter.matches(f)) f,
            ];
            final wide = MediaQuery.sizeOf(context).width >= 1100;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (web) ...[
                  const GuidancePageBanner(
                    title: 'Manage Assessments and Evaluations',
                    icon: Icons.assignment_outlined,
                  ),
                  const SizedBox(height: 20),
                ],
                AssessmentEvaluationTabs(
                  showEvaluations: _isEval,
                  onChanged: (value) => setState(
                    () => _kind = value
                        ? FormKind.evaluation
                        : FormKind.assessment,
                  ),
                ),
                const SizedBox(height: 14),
                _toolbar(context, wide),
                const SizedBox(height: 14),
                if (forms.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Text(
                      _filter == _StatusFilter.all
                          ? 'No ${_noun}s yet. Use Create ${_isEval ? 'Evaluation' : 'Assessment'} to add one.'
                          : 'No ${_filter.label.toLowerCase()} ${_noun}s.',
                      style: TextStyle(color: context.palette.muted),
                    ),
                  )
                else if (wide)
                  _Table(
                    forms: forms,
                    kind: _kind,
                    onEdit: (f) => _edit(context, f.id),
                    onPreview: (f) => _preview(context, f),
                    onResponses: (f) => _responses(context, f),
                    onMenu: (f, a) => _menu(context, f, a),
                  )
                else
                  for (final form in forms) ...[
                    _FormCard(
                      form: form,
                      onEdit: () => _edit(context, form.id),
                      onPreview: () => _preview(context, form),
                      onResponses: () => _responses(context, form),
                      onMenu: (a) => _menu(context, form, a),
                    ),
                    const SizedBox(height: 10),
                  ],
                const SizedBox(height: 12),
                Text(
                  'Demo Mode: forms and records are demo data kept in this session only. Results are not validated psychological interpretations. Teacher evaluations are never mixed with assessment scores.',
                  style: TextStyle(color: context.palette.muted),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

String _title(AssessmentForm form) {
  final title = form.latest.title;
  if (title.isNotEmpty) return title;
  return form.kind == FormKind.evaluation
      ? 'Untitled evaluation'
      : 'Untitled assessment';
}

String _submissionSummary(AssessmentForm form) {
  final total = GuidanceDashboardDemoData.students.length;
  final done = AssessmentFormsStore.submissionsFor(form.id).length;
  return '$done of $total students';
}

String _detail(AssessmentForm form) {
  final v = form.current ?? form.draft!;
  final count = v.questions.length;
  final versionText = form.current == null ? 'Not published' : 'v${v.number}';
  final base = '$count ${count == 1 ? 'question' : 'questions'} · $versionText';
  final e = v.evaluation;
  if (e == null || e.lastName.isEmpty) return base;
  return '$base · ${e.instructorName} · ${e.subjectLabel}';
}

/// Deadline text for the table. Submission availability (Upcoming, Open,
/// Closed) is separate from the publication status.
String _deadline(AssessmentForm form) {
  final e = form.latest.evaluation;
  return formatPst(e?.deadlineAt);
}

String? _availability(AssessmentForm form) {
  final e = form.latest.evaluation;
  if (e == null || form.status != AssessmentFormStatus.published) return null;
  return e.availabilityAt(AssessmentFormsStore.clock()).label;
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.form});

  final AssessmentForm form;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final amber = dark ? const Color(0xFFE0A93B) : const Color(0xFF8A5A00);
    final (Color color, String label) = switch (form.status) {
      AssessmentFormStatus.published => (AppColors.success, 'Published'),
      AssessmentFormStatus.draft => (amber, 'Draft'),
      AssessmentFormStatus.archived => (context.palette.muted, 'Archived'),
    };
    return Wrap(
      spacing: 6,
      runSpacing: 4,
      children: [
        _Pill(label: label, color: color),
        if (form.hasUnpublishedChanges && !form.archived)
          _Pill(label: 'Unpublished edits', color: amber),
      ],
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _RowMenu extends StatelessWidget {
  const _RowMenu({required this.form, required this.onSelected});

  final AssessmentForm form;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final status = form.status;
    final items = <PopupMenuEntry<String>>[
      if (status == AssessmentFormStatus.published)
        const PopupMenuItem(value: 'unpublish', child: Text('Unpublish')),
      if (status == AssessmentFormStatus.draft && form.versions.isNotEmpty)
        const PopupMenuItem(value: 'republish', child: Text('Publish again')),
      if (form.hasUnpublishedChanges && !form.archived)
        const PopupMenuItem(
          value: 'discard',
          child: Text('Discard unpublished edits'),
        ),
      const PopupMenuItem(value: 'duplicate', child: Text('Duplicate')),
      if (form.archived)
        const PopupMenuItem(value: 'restore', child: Text('Restore'))
      else
        const PopupMenuItem(value: 'archive', child: Text('Archive')),
      const PopupMenuItem(value: 'delete', child: Text('Delete')),
    ];
    return PopupMenuButton<String>(
      tooltip: 'More actions',
      icon: const Icon(Symbols.more_vert_rounded),
      onSelected: onSelected,
      itemBuilder: (context) => items,
    );
  }
}

class _Table extends StatelessWidget {
  const _Table({
    required this.forms,
    required this.kind,
    required this.onEdit,
    required this.onPreview,
    required this.onResponses,
    required this.onMenu,
  });

  final List<AssessmentForm> forms;
  final FormKind kind;
  final ValueChanged<AssessmentForm> onEdit;
  final ValueChanged<AssessmentForm> onPreview;
  final ValueChanged<AssessmentForm> onResponses;
  final void Function(AssessmentForm, String) onMenu;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final theme = Theme.of(context);
    final isEval = kind == FormKind.evaluation;
    final noun = isEval ? 'evaluation' : 'assessment';
    final head = theme.textTheme.labelMedium?.copyWith(
      color: palette.muted,
      fontWeight: FontWeight.w700,
    );

    // The title column takes the free width; the others have fixed widths so
    // every row lines up with its header.
    final widths = isEval
        ? const [160.0, 170.0, 230.0, 352.0]
        : const [140.0, 150.0, 372.0];
    final titleMin = isEval ? 340.0 : 260.0;
    final minWidth =
        48 +
        titleMin +
        widths.fold<double>(0, (a, b) => a + b) +
        24.0 * widths.length;

    Widget row(List<Widget> cells, {Color? color, bool header = false}) {
      return Container(
        constraints: BoxConstraints(minHeight: header ? 48 : 76),
        padding: EdgeInsets.symmetric(
          horizontal: 24,
          vertical: header ? 12 : 14,
        ),
        decoration: BoxDecoration(
          color: color,
          border: Border(bottom: BorderSide(color: palette.border)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(child: cells.first),
            for (var i = 1; i < cells.length; i++) ...[
              const SizedBox(width: 24),
              SizedBox(
                width: widths[i - 1],
                child: i == cells.length - 1
                    ? Align(alignment: Alignment.centerRight, child: cells[i])
                    : Align(alignment: Alignment.centerLeft, child: cells[i]),
              ),
            ],
          ],
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final children = <Widget>[
          row(
            [
              Text(isEval ? 'Evaluation' : 'Assessment', style: head),
              Text('Status', style: head),
              Text('Submissions', style: head),
              if (isEval) Text('Deadline', style: head),
              Text('Actions', style: head),
            ],
            color: palette.background,
            header: true,
          ),
          for (final form in forms)
            row([
              Row(
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: palette.primary.withValues(alpha: 0.1),
                    child: Icon(form.icon, size: 20, color: palette.primary),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _title(form),
                          maxLines: isEval ? 2 : 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _detail(form),
                          maxLines: isEval ? 2 : 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: palette.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              _StatusChip(form: form),
              Text(
                _submissionSummary(form),
                maxLines: isEval ? 2 : 1,
                overflow: TextOverflow.ellipsis,
              ),
              if (isEval)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _deadline(form),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall,
                    ),
                    if (_availability(form) != null)
                      Text(
                        _availability(form)!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: palette.muted,
                        ),
                      ),
                  ],
                ),
              FittedBox(
                fit: isEval ? BoxFit.none : BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextButton.icon(
                      onPressed: () => onResponses(form),
                      icon: const Icon(Symbols.visibility_rounded, size: 18),
                      label: const Text('View Responses'),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      tooltip: 'Edit $noun',
                      onPressed: () => onEdit(form),
                      icon: const Icon(Symbols.edit_rounded),
                    ),
                    const SizedBox(width: 4),
                    IconButton(
                      tooltip: 'Preview as student',
                      onPressed: () => onPreview(form),
                      icon: const Icon(Symbols.preview_rounded),
                    ),
                    const SizedBox(width: 4),
                    _RowMenu(form: form, onSelected: (a) => onMenu(form, a)),
                  ],
                ),
              ),
            ]),
        ];
        final available = constraints.maxWidth;
        final width = available < minWidth ? minWidth : available;
        final table = Column(children: children);
        return DecoratedBox(
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: palette.border),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: available < minWidth
                ? SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: SizedBox(width: width, child: table),
                  )
                : table,
          ),
        );
      },
    );
  }
}

class _FormCard extends StatelessWidget {
  const _FormCard({
    required this.form,
    required this.onEdit,
    required this.onPreview,
    required this.onResponses,
    required this.onMenu,
  });

  final AssessmentForm form;
  final VoidCallback onEdit;
  final VoidCallback onPreview;
  final VoidCallback onResponses;
  final ValueChanged<String> onMenu;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isEval = form.kind == FormKind.evaluation;
    final noun = isEval ? 'evaluation' : 'assessment';
    return LnuCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                backgroundColor: palette.primary.withValues(alpha: 0.1),
                child: Icon(form.icon, color: palette.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _title(form),
                      style: Theme.of(context).textTheme.titleSmall
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      '${_detail(form)} · ${_submissionSummary(form)}',
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(color: palette.muted),
                    ),
                    if (isEval)
                      Text(
                        [
                          'Deadline: ${_deadline(form)}',
                          ?_availability(form),
                        ].join(' · '),
                        style: Theme.of(context).textTheme.bodySmall
                            ?.copyWith(color: palette.muted),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _StatusChip(form: form),
          const SizedBox(height: 6),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              TextButton.icon(
                onPressed: onResponses,
                icon: const Icon(Symbols.visibility_rounded, size: 18),
                label: const Text('View Responses'),
              ),
              IconButton(
                tooltip: 'Edit $noun',
                onPressed: onEdit,
                icon: const Icon(Symbols.edit_rounded),
              ),
              IconButton(
                tooltip: 'Preview as student',
                onPressed: onPreview,
                icon: const Icon(Symbols.preview_rounded),
              ),
              _RowMenu(form: form, onSelected: onMenu),
            ],
          ),
        ],
      ),
    );
  }
}
