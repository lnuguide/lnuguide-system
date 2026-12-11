import 'package:flutter/material.dart';

import '../../../core/live/assessment_draft_repository.dart';
import '../../../core/live/evaluation_draft_repository.dart';
import '../../../core/live/form_publication_repository.dart';
import '../../../core/live/published_form_repository.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/lnu_shell_scope.dart';
import 'assessment_evaluation_tabs.dart';
import 'guidance_page_banner.dart';

enum _Filter { all, published, drafts, archived, deleted }

class EvaluationManagementLayout extends StatefulWidget {
  const EvaluationManagementLayout({
    super.key,
    required this.initialEvaluation,
    required this.drafts,
    required this.onCreate,
    required this.onEdit,
    required this.onPreview,
    required this.onAction,
    required this.assessments,
    required this.onCreateAssessment,
    required this.onEditAssessment,
    required this.onAssessmentAction,
    required this.onPreviewAssessment,
    required this.onDuplicateAssessment,
    required this.onDuplicateEvaluation,
    required this.publications,
    required this.onPublishEvaluation,
    required this.onPublishAssessment,
    required this.onViewResults,
  });

  final bool initialEvaluation;
  final Stream<List<EvaluationDraft>> drafts;
  final VoidCallback onCreate;
  final ValueChanged<EvaluationDraft> onEdit;
  final ValueChanged<EvaluationDraft> onPreview;
  final void Function(EvaluationDraft, String, int) onAction;
  final Stream<List<AssessmentDraft>> assessments;
  final VoidCallback onCreateAssessment;
  final ValueChanged<AssessmentDraft> onEditAssessment;
  final void Function(AssessmentDraft, String, int) onAssessmentAction;
  final ValueChanged<AssessmentDraft> onPreviewAssessment;
  final ValueChanged<AssessmentDraft> onDuplicateAssessment;
  final ValueChanged<EvaluationDraft> onDuplicateEvaluation;
  final Stream<Map<String, FormPublication>> publications;
  final void Function(EvaluationDraft, int) onPublishEvaluation;
  final void Function(AssessmentDraft, int) onPublishAssessment;
  final void Function(String, PublishedFormKind) onViewResults;

  @override
  State<EvaluationManagementLayout> createState() =>
      _EvaluationManagementLayoutState();
}

class _FormRow {
  const _FormRow({
    required this.id,
    required this.title,
    required this.createdAt,
    required this.updatedAt,
    required this.archived,
    required this.deleted,
    required this.deleting,
    required this.publication,
    required this.edit,
    required this.preview,
    required this.duplicate,
    required this.publish,
    required this.changeState,
    required this.view,
  });
  final String id;
  final String title;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final bool archived;
  final bool deleted;
  final bool deleting;
  final FormPublication? publication;
  final VoidCallback edit;
  final VoidCallback preview;
  final VoidCallback duplicate;
  final VoidCallback publish;
  final ValueChanged<String> changeState;
  final VoidCallback view;

  String get status => deleted
      ? deleting
            ? 'Deletion in progress'
            : 'In Trash'
      : publication?.published == true
      ? archived
            ? 'Published (archived draft)'
            : 'Published'
      : archived
      ? 'Archived'
      : publication?.status == 'unpublished'
      ? 'Unpublished'
      : 'Draft';
}

class _EvaluationManagementLayoutState
    extends State<EvaluationManagementLayout> {
  late bool _showEvaluations = widget.initialEvaluation;
  _Filter _filter = _Filter.all;

  bool _include(_FormRow row) => switch (_filter) {
    _Filter.all => !row.deleted,
    _Filter.published => !row.deleted && row.publication?.published == true,
    _Filter.drafts =>
      !row.deleted && !row.archived && row.publication?.published != true,
    _Filter.archived =>
      !row.deleted && row.archived && row.publication?.published != true,
    _Filter.deleted => row.deleted,
  };

  @override
  Widget build(
    BuildContext context,
  ) => StreamBuilder<Map<String, FormPublication>>(
    stream: widget.publications,
    builder: (context, publications) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (LnuShellScope.hidesAppBar(context)) ...[
            const GuidancePageBanner(
              title: 'Manage Assessments and Evaluations',
              icon: Icons.assignment_outlined,
            ),
            const SizedBox(height: 20),
          ],
          AssessmentEvaluationTabs(
            showEvaluations: _showEvaluations,
            onChanged: (value) => setState(() => _showEvaluations = value),
          ),
          const SizedBox(height: 16),
          _toolbar(),
          const SizedBox(height: 16),
          if (publications.hasError)
            const Text(
              'Could not load publication status. Reopen this page to retry.',
            )
          else if (!publications.hasData)
            const Center(child: CircularProgressIndicator())
          else
            IndexedStack(
              index: _showEvaluations ? 1 : 0,
              children: [
                StreamBuilder<List<AssessmentDraft>>(
                  stream: widget.assessments,
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return const Text('Could not load assessment drafts.');
                    }
                    if (!snapshot.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final rows = [
                      for (final draft in snapshot.requireData)
                        _assessmentRow(
                          draft,
                          publications.requireData['a_${draft.id}'],
                        ),
                    ].where(_include).toList();
                    return _list(rows);
                  },
                ),
                StreamBuilder<List<EvaluationDraft>>(
                  stream: widget.drafts,
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return const Text('Could not load evaluation drafts.');
                    }
                    if (!snapshot.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final rows = [
                      for (final draft in snapshot.requireData)
                        _evaluationRow(
                          draft,
                          publications.requireData['e_${draft.id}'],
                        ),
                    ].where(_include).toList();
                    return _list(rows);
                  },
                ),
              ],
            ),
          const SizedBox(height: 12),
          Text(
            'Submission totals include all published versions. Trash retains responses until Delete Forever.',
            style: TextStyle(color: context.palette.muted),
          ),
        ],
      );
    },
  );

  Widget _toolbar() => LayoutBuilder(
    builder: (context, constraints) {
      final filters = Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final filter in _Filter.values)
            ChoiceChip(
              label: Text(switch (filter) {
                _Filter.all => 'All',
                _Filter.published => 'Published',
                _Filter.drafts => 'Drafts',
                _Filter.archived => 'Archived',
                _Filter.deleted => 'Trash',
              }),
              selected: _filter == filter,
              visualDensity: VisualDensity.compact,
              onSelected: (_) => setState(() => _filter = filter),
            ),
        ],
      );
      final create = FilledButton.icon(
        onPressed: _showEvaluations
            ? widget.onCreate
            : widget.onCreateAssessment,
        icon: const Icon(Icons.add),
        label: Text(
          _showEvaluations ? 'Create Evaluation' : 'Create Assessment',
        ),
      );
      if (constraints.maxWidth >= 800) {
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
    },
  );

  _FormRow _evaluationRow(EvaluationDraft draft, FormPublication? publication) {
    final version = publication?.version ?? 0;
    return _FormRow(
      id: 'e_${draft.id}',
      title: draft.title,
      createdAt: draft.createdAt,
      updatedAt: _latest(draft.updatedAt, publication?.updatedAt),
      archived: draft.archived,
      deleted: draft.deleted,
      deleting: draft.deleting,
      publication: publication,
      edit: () => widget.onEdit(draft),
      preview: () => widget.onPreview(draft),
      duplicate: () => widget.onDuplicateEvaluation(draft),
      publish: () => widget.onPublishEvaluation(draft, version),
      changeState: (action) => widget.onAction(draft, action, version),
      view: () =>
          widget.onViewResults('e_${draft.id}', PublishedFormKind.evaluation),
    );
  }

  _FormRow _assessmentRow(AssessmentDraft draft, FormPublication? publication) {
    final version = publication?.version ?? 0;
    return _FormRow(
      id: 'a_${draft.id}',
      title: draft.title,
      createdAt: draft.createdAt,
      updatedAt: _latest(draft.updatedAt, publication?.updatedAt),
      archived: draft.archived,
      deleted: draft.deleted,
      deleting: draft.deleting,
      publication: publication,
      edit: () => widget.onEditAssessment(draft),
      preview: () => widget.onPreviewAssessment(draft),
      duplicate: () => widget.onDuplicateAssessment(draft),
      publish: () => widget.onPublishAssessment(draft, version),
      changeState: (action) =>
          widget.onAssessmentAction(draft, action, version),
      view: () =>
          widget.onViewResults('a_${draft.id}', PublishedFormKind.assessment),
    );
  }

  DateTime? _latest(DateTime? first, DateTime? second) {
    if (first == null) return second;
    if (second == null || first.isAfter(second)) return first;
    return second;
  }

  Widget _list(List<_FormRow> rows) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final type = _showEvaluations ? 'evaluation' : 'assessment';
        final empty = Padding(
          padding: const EdgeInsets.symmetric(vertical: 24),
          child: Text(
            _filter == _Filter.all
                ? 'No $type drafts yet.'
                : 'No $type forms in this filter.',
            style: TextStyle(color: context.palette.muted),
          ),
        );
        if (constraints.maxWidth < 850) {
          return rows.isEmpty
              ? empty
              : Column(children: [for (final row in rows) _mobileRow(row)]);
        }
        return Container(
          decoration: BoxDecoration(
            color: context.palette.surface,
            border: Border.all(color: context.palette.border),
            borderRadius: BorderRadius.circular(14),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              ColoredBox(
                color: context.palette.primary.withValues(alpha: .055),
                child: _tableRow(const [
                  'Form Title',
                  'Date Created',
                  'Last Updated',
                  'Status',
                  'Submissions',
                  'Actions',
                ], header: true),
              ),
              if (rows.isEmpty) empty,
              for (final row in rows)
                Container(
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(color: context.palette.border),
                    ),
                  ),
                  child: _tableRowWidgets([
                    Text(
                      row.title,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    Text(_date(row.createdAt)),
                    Text(_date(row.updatedAt)),
                    _statusBadge(row),
                    _SubmissionCount(key: ValueKey(row.id), row: row),
                    _actions(row),
                  ]),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _tableRow(List<String> labels, {bool header = false}) =>
      _tableRowWidgets([
        for (final label in labels)
          Text(
            label,
            style: TextStyle(
              color: context.palette.muted,
              fontWeight: header ? FontWeight.w600 : FontWeight.normal,
            ),
          ),
      ]);
  Widget _tableRowWidgets(List<Widget> cells) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    child: Row(
      children: [
        Expanded(flex: 4, child: cells[0]),
        for (var i = 1; i < 5; i++) Expanded(flex: 2, child: cells[i]),
        SizedBox(width: 64, child: cells[5]),
      ],
    ),
  );

  Widget _statusBadge(_FormRow row) {
    final published = row.publication?.published == true && !row.deleted;
    final color = published ? AppColors.success : context.palette.muted;
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: color.withValues(alpha: .1),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          row.status,
          style: TextStyle(color: color, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }

  Widget _mobileRow(_FormRow row) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  row.title,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              _actions(row),
            ],
          ),
          const SizedBox(height: 8),
          Text('Status: ${row.status}'),
          Text('Date created: ${_date(row.createdAt)}'),
          Text('Last updated: ${_date(row.updatedAt)}'),
          Row(
            children: [
              const Text('Submissions: '),
              _SubmissionCount(key: ValueKey(row.id), row: row),
            ],
          ),
        ],
      ),
    ),
  );

  String _date(DateTime? value) => value == null
      ? 'Unavailable'
      : '${value.year}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';

  Widget _actions(_FormRow row) => PopupMenuButton<String>(
    tooltip: _showEvaluations ? 'Actions' : 'Assessment actions',
    onSelected: (action) {
      switch (action) {
        case 'responses':
          row.view();
        case 'edit':
          row.edit();
        case 'preview':
          row.preview();
        case 'duplicate':
          row.duplicate();
        case 'publish':
          row.publish();
        case 'deadline':
          row.changeState('deadline');
        default:
          row.changeState(action);
      }
    },
    itemBuilder: (_) => [
      PopupMenuItem(
        value: 'responses',
        enabled: row.publication != null,
        child: const Text('View Responses'),
      ),
      PopupMenuItem(
        value: 'edit',
        enabled: !row.archived && !row.deleted,
        child: const Text('Edit'),
      ),
      const PopupMenuItem(value: 'preview', child: Text('Preview as Student')),
      const PopupMenuItem(value: 'duplicate', child: Text('Duplicate')),
      PopupMenuItem(
        value: 'publish',
        enabled: !row.archived && !row.deleted,
        child: Text(
          row.publication?.published == true
              ? 'Publish new version'
              : 'Publish',
        ),
      ),
      PopupMenuItem(
        value: 'deadline',
        enabled: !row.deleted && row.publication?.published == true,
        child: const Text('Extend or reopen deadline'),
      ),
      PopupMenuItem(
        value: 'unpublish',
        enabled: !row.deleted && row.publication?.published == true,
        child: const Text('Unpublish'),
      ),
      PopupMenuItem(
        value: 'archive',
        enabled:
            !row.deleted &&
            (!row.archived || row.publication?.published == true),
        child: const Text('Archive'),
      ),
      if (row.deleted)
        PopupMenuItem(
          value: 'restore',
          enabled: !row.deleting,
          child: const Text('Restore'),
        ),
      if (row.deleted)
        const PopupMenuItem(value: 'destroy', child: Text('Delete Forever')),
      PopupMenuItem(
        value: 'draft',
        enabled:
            !row.deleted &&
            (row.archived ||
                row.publication?.published == true ||
                row.publication?.status == 'unpublished'),
        child: const Text('Move to Draft'),
      ),
      PopupMenuItem(
        value: 'delete',
        enabled: !row.deleted,
        child: const Text('Move to Trash'),
      ),
    ],
  );
}

class _SubmissionCount extends StatefulWidget {
  const _SubmissionCount({super.key, required this.row});
  final _FormRow row;
  @override
  State<_SubmissionCount> createState() => _SubmissionCountState();
}

class _SubmissionCountState extends State<_SubmissionCount> {
  Stream<int>? _count;
  @override
  void initState() {
    super.initState();
    _updateStream();
  }

  @override
  void didUpdateWidget(covariant _SubmissionCount oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.row.id != widget.row.id ||
        (oldWidget.row.publication == null) !=
            (widget.row.publication == null)) {
      _updateStream();
    }
  }

  void _updateStream() {
    _count = widget.row.publication == null
        ? null
        : FormPublicationRepository.instance.watchSubmissionCount(
            widget.row.id,
          );
  }

  @override
  Widget build(BuildContext context) {
    if (_count == null) return const Text('0');
    return StreamBuilder<int>(
      stream: _count,
      builder: (context, snapshot) {
        if (snapshot.hasError) return const Text('Unavailable');
        if (!snapshot.hasData) return const Text('Loading…');
        return Text('${snapshot.requireData}');
      },
    );
  }
}
